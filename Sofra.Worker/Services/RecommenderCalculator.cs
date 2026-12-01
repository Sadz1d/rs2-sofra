using System.Diagnostics;
using System.Text.Json;
using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Sofra.Worker.Data;
using Sofra.Worker.Entities;
using Sofra.Worker.Options;

namespace Sofra.Worker.Services;

/// <summary>Rezultat jednog preračuna - ide u log i služi za provjeru.</summary>
public sealed record RecommenderRecalculationResult(int Items, int Pairs, int StalePairsRemoved, TimeSpan Duration);

/// <summary>
/// Preračun MenuItemStats i MenuItemPair iz stvarnih signala (narudžbe, interakcije, omiljena, recenzije). Sve se
/// agregira u bazi (SQL), a u memoriji ostaje samo po jedan red po jelu odnosno paru. Preračun je idempotentan: rezultat
/// zavisi samo od podataka (osim ComputedAt), pa se bezbjedno ponavlja nad istim podacima; upis je jedna transakcija
/// pod zaključavanjem, pa preklopljena pokretanja ne mogu ostaviti pola rezultata niti prekršiti unique ključeve.
/// Formule su opisane u docs/recommender-dokumentacija.md.
/// </summary>
public sealed class RecommenderCalculator(
    WorkerDbContext dbContext,
    IOptions<RecommenderOptions> options,
    ILogger<RecommenderCalculator> logger)
{
    /// <summary>Mora ostati usklađeno sa Sofra.API.Enums.OrderStatus.Cancelled.</summary>
    private const int CancelledOrderStatus = 6;

    /// <summary>Mora ostati usklađeno sa Sofra.API.Enums.InteractionType.View.</summary>
    private const int ViewInteractionType = 0;

    private const int RecentDays = 30;
    private const int WeekDays = 7;
    private const string LockResource = "sofra-recommender-recalculate";

    public async Task<RecommenderRecalculationResult> RecalculateAsync(CancellationToken cancellationToken)
    {
        var stopwatch = Stopwatch.StartNew();
        var now = DateTime.UtcNow;
        var since = now.AddDays(-RecentDays);
        var sinceWeek = now.AddDays(-WeekDays);
        var minPairCount = options.Value.MinPairCount;

        await using var transaction = await dbContext.Database.BeginTransactionAsync(cancellationToken);

        // Samo jedan preračun u isto vrijeme; drugi čeka (ili odustaje ako čeka predugo i baca izuzetak -> retry poruke).
        await dbContext.Database.ExecuteSqlInterpolatedAsync(
            $"EXEC sp_getapplock @Resource = {LockResource}, @LockMode = 'Exclusive', @LockOwner = 'Transaction', @LockTimeout = 120000",
            cancellationToken);

        var items = await dbContext.Database.SqlQuery<ItemRow>($"""
            SELECT Id, MenuCategoryId, Price, ServingPeriods FROM MenuItems WHERE IsDeleted = 0
            """).ToListAsync(cancellationToken);
        var itemIds = items.Select(x => x.Id).ToHashSet();

        var orders = (await dbContext.Database.SqlQuery<OrderCountRow>($"""
            SELECT x.MenuItemId AS MenuItemId, COUNT(*) AS Total,
                   COALESCE(SUM(CASE WHEN x.CreatedAt >= {since} THEN 1 ELSE 0 END), 0) AS Recent,
                   COALESCE(SUM(CASE WHEN x.CreatedAt >= {sinceWeek} THEN 1 ELSE 0 END), 0) AS Week
            FROM (
                SELECT DISTINCT oi.OrderId, oi.MenuItemId, o.CreatedAt
                FROM OrderItems oi
                INNER JOIN Orders o ON o.Id = oi.OrderId
                WHERE o.IsDeleted = 0 AND o.Status <> {CancelledOrderStatus}
            ) x
            GROUP BY x.MenuItemId
            """).ToListAsync(cancellationToken)).ToDictionary(x => x.MenuItemId);

        var views = (await dbContext.Database.SqlQuery<CountRow>($"""
            SELECT MenuItemId AS MenuItemId, COUNT(*) AS Value
            FROM UserInteractions
            WHERE Type = {ViewInteractionType} AND MenuItemId IS NOT NULL
            GROUP BY MenuItemId
            """).ToListAsync(cancellationToken)).ToDictionary(x => x.MenuItemId, x => x.Value);

        var favorites = (await dbContext.Database.SqlQuery<CountRow>($"""
            SELECT MenuItemId AS MenuItemId, COUNT(*) AS Value FROM Favorites GROUP BY MenuItemId
            """).ToListAsync(cancellationToken)).ToDictionary(x => x.MenuItemId, x => x.Value);

        var ratings = (await dbContext.Database.SqlQuery<RatingRow>($"""
            SELECT MenuItemId AS MenuItemId, AVG(CAST(Rating AS decimal(5, 2))) AS Average
            FROM Reviews
            WHERE MenuItemId IS NOT NULL
            GROUP BY MenuItemId
            """).ToListAsync(cancellationToken)).ToDictionary(x => x.MenuItemId, x => x.Average);

        var tags = await LoadLinksAsync("MenuItemDietaryTags", "DietaryTagId", cancellationToken);

        var pairRows = await dbContext.Database.SqlQuery<PairRow>($"""
            WITH oi AS (
                SELECT DISTINCT oi.OrderId, oi.MenuItemId
                FROM OrderItems oi
                INNER JOIN Orders o ON o.Id = oi.OrderId
                WHERE o.IsDeleted = 0 AND o.Status <> {CancelledOrderStatus}
            )
            SELECT a.MenuItemId AS ItemA, b.MenuItemId AS ItemB, COUNT(*) AS PairCount
            FROM oi a
            INNER JOIN oi b ON a.OrderId = b.OrderId AND a.MenuItemId < b.MenuItemId
            GROUP BY a.MenuItemId, b.MenuItemId
            HAVING COUNT(*) >= {minPairCount}
            """).ToListAsync(cancellationToken);

        // Statistika jela -------------------------------------------------------------------------------------------
        var recentCounts = items.Select(x => orders.TryGetValue(x.Id, out var o) ? o.Recent : 0).ToList();
        var minRecent = recentCounts.DefaultIfEmpty(0).Min();
        var maxRecent = recentCounts.DefaultIfEmpty(0).Max();
        var (lowerTercile, upperTercile) = PriceTerciles(items.Select(x => x.Price).ToList());

        var existing = await dbContext.MenuItemStats.ToDictionaryAsync(x => x.MenuItemId, cancellationToken);

        foreach (var item in items)
        {
            orders.TryGetValue(item.Id, out var orderCount);
            var recent = orderCount?.Recent ?? 0;
            var week = orderCount?.Week ?? 0;
            var total = orderCount?.Total ?? 0;
            var viewCount = views.GetValueOrDefault(item.Id);
            var favoriteCount = favorites.GetValueOrDefault(item.Id);
            decimal? average = ratings.TryGetValue(item.Id, out var avg) ? Math.Round(avg, 2) : null;

            var stats = existing.GetValueOrDefault(item.Id);
            if (stats is null)
            {
                stats = new MenuItemStats { MenuItemId = item.Id };
                dbContext.MenuItemStats.Add(stats);
            }

            stats.OrdersTotal = total;
            stats.OrdersLast30Days = recent;
            stats.OrdersLast7Days = week;
            stats.ViewCount = viewCount;
            stats.FavoriteCount = favoriteCount;
            stats.AvgRating = average;
            stats.AvgRatingNormalized = NormalizeRating(average);
            stats.PopularityScore = Popularity(recent, minRecent, maxRecent);
            stats.FeatureVectorJson = BuildFeatureVector(item, lowerTercile, upperTercile, tags);
            stats.ComputedAt = now;
        }

        // Jela koja su u međuvremenu obrisana više nemaju statistiku.
        foreach (var stale in existing.Values.Where(x => !itemIds.Contains(x.MenuItemId)))
        {
            dbContext.MenuItemStats.Remove(stale);
        }

        // Parovi -----------------------------------------------------------------------------------------------------
        // Jednostavnije i sigurnije nego uskladjivanje: stari parovi se brišu, novi upisuju u istoj transakciji.
        var stalePairs = await dbContext.MenuItemPairs.ExecuteDeleteAsync(cancellationToken);

        var pairs = 0;
        foreach (var row in pairRows.Where(r => itemIds.Contains(r.ItemA) && itemIds.Contains(r.ItemB)))
        {
            var ordersA = orders.TryGetValue(row.ItemA, out var a) ? a.Total : 0;
            var ordersB = orders.TryGetValue(row.ItemB, out var b) ? b.Total : 0;

            dbContext.MenuItemPairs.Add(new MenuItemPair
            {
                MenuItemAId = row.ItemA,
                MenuItemBId = row.ItemB,
                PairCount = row.PairCount,
                Strength = PairStrength(row.PairCount, ordersA, ordersB),
                ComputedAt = now,
            });
            pairs++;
        }

        await dbContext.SaveChangesAsync(cancellationToken);
        await transaction.CommitAsync(cancellationToken);

        stopwatch.Stop();
        var result = new RecommenderRecalculationResult(items.Count, pairs, stalePairs, stopwatch.Elapsed);
        logger.LogInformation(
            "Preračun preporuka završen: {Items} jela, {Pairs} parova (prag {MinPairCount}), zamijenjeno {Replaced} starih parova, trajanje {Elapsed} ms.",
            result.Items, result.Pairs, minPairCount, result.StalePairsRemoved, (long)result.Duration.TotalMilliseconds);
        return result;
    }

    /// <summary>Popularnost 0-1: broj narudžbi u zadnjih 30 dana, min-max normalizovan među jelima. Kad sva jela imaju isti broj, 0.</summary>
    public static decimal Popularity(int recent, int minRecent, int maxRecent) =>
        maxRecent <= minRecent ? 0m : Math.Round((decimal)(recent - minRecent) / (maxRecent - minRecent), 4);

    /// <summary>Granice cjenovnih razreda prema tercilima cijena na meniju: do donje je nisko, do gornje srednje, iznad visoko.</summary>
    public static (decimal Lower, decimal Upper) PriceTerciles(IReadOnlyList<decimal> prices)
    {
        if (prices.Count == 0)
        {
            return (0m, 0m);
        }

        var sorted = prices.Order().ToList();
        return (sorted[(sorted.Count - 1) / 3], sorted[2 * (sorted.Count - 1) / 3]);
    }

    /// <summary>0 = nisko, 1 = srednje, 2 = visoko.</summary>
    public static int PriceTier(decimal price, decimal lower, decimal upper) => price <= lower ? 0 : price <= upper ? 1 : 2;

    /// <summary>(prosjek - 1) / 4: ocjena 1 daje 0, ocjena 5 daje 1; jelo bez recenzija daje 0.</summary>
    public static decimal NormalizeRating(decimal? average) =>
        average.HasValue ? Math.Round(Math.Clamp((average.Value - 1m) / 4m, 0m, 1m), 4) : 0m;

    /// <summary>Kosinusna mjera: zajedničke narudžbe / sqrt(narudžbe(A) * narudžbe(B)), uvijek u rasponu 0-1.</summary>
    public static decimal PairStrength(int pairCount, int ordersA, int ordersB)
    {
        if (pairCount <= 0 || ordersA <= 0 || ordersB <= 0)
        {
            return 0m;
        }

        var strength = pairCount / Math.Sqrt((double)ordersA * ordersB);
        return Math.Round((decimal)Math.Clamp(strength, 0d, 1d), 4);
    }

    /// <summary>
    /// Osobine jela kako ih opisuje prijava: kategorija, prehrambene oznake, cjenovni razred i period dana. API ih pretvara u
    /// one-hot vektor jedinične dužine (Sofra.API/Recommender/FeatureVector.cs) - ovdje se samo upisuju sirove osobine.
    /// </summary>
    private static string BuildFeatureVector(ItemRow item, decimal lowerTercile, decimal upperTercile, ILookup<int, int> tags) =>
        JsonSerializer.Serialize(new
        {
            categoryId = item.MenuCategoryId,
            dietaryTagIds = tags[item.Id].Order().ToArray(),
            priceTier = PriceTier(item.Price, lowerTercile, upperTercile),
            servingPeriods = item.ServingPeriods,
        });

    private async Task<ILookup<int, int>> LoadLinksAsync(string table, string column, CancellationToken cancellationToken)
    {
        // Naziv tabele i kolone su konstante iz ovog fajla, nikad korisnički unos.
        var rows = await dbContext.Database
            .SqlQueryRaw<LinkRow>($"SELECT MenuItemId AS MenuItemId, {column} AS LinkedId FROM {table}")
            .ToListAsync(cancellationToken);
        return rows.ToLookup(x => x.MenuItemId, x => x.LinkedId);
    }

    private sealed class ItemRow
    {
        public int Id { get; set; }
        public int MenuCategoryId { get; set; }
        public decimal Price { get; set; }
        public int ServingPeriods { get; set; }
    }

    private sealed class OrderCountRow
    {
        public int MenuItemId { get; set; }
        public int Total { get; set; }
        public int Recent { get; set; }
        public int Week { get; set; }
    }

    private sealed class CountRow
    {
        public int MenuItemId { get; set; }
        public int Value { get; set; }
    }

    private sealed class RatingRow
    {
        public int MenuItemId { get; set; }
        public decimal Average { get; set; }
    }

    private sealed class LinkRow
    {
        public int MenuItemId { get; set; }
        public int LinkedId { get; set; }
    }

    private sealed class PairRow
    {
        public int ItemA { get; set; }
        public int ItemB { get; set; }
        public int PairCount { get; set; }
    }
}
