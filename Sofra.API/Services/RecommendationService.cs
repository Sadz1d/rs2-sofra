using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Sofra.API.Data;
using Sofra.API.DTOs;
using Sofra.API.DTOs.Menu;
using Sofra.API.DTOs.Recommender;
using Sofra.API.Enums;
using Sofra.API.Exceptions;
using Sofra.API.Options;
using Sofra.API.Recommender;
using Sofra.API.Requests;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Services;

public class RecommendationService(
    AppDbContext dbContext,
    IRecommendationCache cache,
    IOptions<RecommenderOptions> options,
    ILogger<RecommendationService> logger) : IRecommendationService
{
    private readonly RecommenderOptions _options = options.Value;

    public async Task<PagedResult<RecommendationResponse>> GetForUserAsync(int userId, PagedRequest request, CancellationToken cancellationToken = default)
    {
        var model = await GetModelAsync(cancellationToken);
        var ranked = cache.GetUser(userId) ?? await BuildRankedAsync(userId, model, cancellationToken);

        // Dostupnost se provjerava svjeze pri svakom zahtjevu (jedan mali upit), ne iz kesa - jelo koje je upravo postalo
        // nedostupno ili obrisano ne smije se preporuciti ni dok kesirana lista jos vazi.
        var availableIds = await AvailableItemIdsAsync(cancellationToken);
        var available = ranked.Where(r => availableIds.Contains(r.Scored.Item.Id)).ToList();

        var diversified = DiversityRanker.Rank(available.Select(r => r.Scored).ToList(), _options.MaxPerCategory, _options.DiversityWindow);
        var reasons = available.ToDictionary(r => r.Scored.Item.Id, r => r.Reason);

        var page = diversified.Skip((request.Page - 1) * request.PageSize).Take(request.PageSize).ToList();
        var cards = await LoadCardsAsync(page.Select(x => x.Item.Id), userId, cancellationToken);

        var items = page
            .Where(scored => cards.ContainsKey(scored.Item.Id))
            .Select(scored =>
            {
                var reason = reasons[scored.Item.Id];
                return new RecommendationResponse(
                    cards[scored.Item.Id], reason.Text, reason.Type, Math.Round((decimal)scored.Score, 4), scored.IsColdStart);
            })
            .ToList();

        return new PagedResult<RecommendationResponse>
        {
            Items = items,
            TotalCount = diversified.Count,
            Page = request.Page,
            PageSize = request.PageSize,
        };
    }

    public async Task<IReadOnlyList<PopularItemResponse>> GetPopularAsync(int count, int? userId, CancellationToken cancellationToken = default)
    {
        var model = await GetModelAsync(cancellationToken);
        var availableIds = await AvailableItemIdsAsync(cancellationToken);

        var top = model.Items.Values
            .Where(x => x.OrdersLast7Days > 0 && availableIds.Contains(x.Id))
            .OrderByDescending(x => x.OrdersLast7Days)
            .ThenByDescending(x => x.OrdersLast30Days)
            .ThenByDescending(x => x.AvgRatingNormalized)
            .ThenBy(x => x.Id)
            .Take(count)
            .ToList();

        var cards = await LoadCardsAsync(top.Select(x => x.Id), userId, cancellationToken);
        return top
            .Where(x => cards.ContainsKey(x.Id))
            .Select((x, index) => new PopularItemResponse(cards[x.Id], x.OrdersLast7Days, index + 1))
            .ToList();
    }

    public async Task<ProfileDescriptionResponse> DescribeProfileAsync(int userId, CancellationToken cancellationToken = default)
    {
        var model = await GetModelAsync(cancellationToken);
        var signals = await LoadSignalsAsync(userId, cancellationToken);
        var profile = ProfileBuilder.Build(signals, model, _options, DateTime.UtcNow);

        string Describe(string key)
        {
            var id = int.Parse(key[2..]);
            return key[0] switch
            {
                FeatureVector.CategoryGroup => $"Kategorija: {model.CategoryNames.GetValueOrDefault(id, key)}",
                FeatureVector.TagGroup => $"Oznaka: {model.TagNames.GetValueOrDefault(id, key)}",
                FeatureVector.PriceGroup => $"Cijena: {id switch { 0 => "nisko", 1 => "srednje", _ => "visoko" }}",
                _ => $"Period dana: {id switch { 1 => "doručak", 2 => "ručak", _ => "večera" }}",
            };
        }

        return new ProfileDescriptionResponse(
            userId,
            profile.SignalCount,
            profile.IsColdStart(_options),
            signals.GroupBy(x => x.Kind.ToString()).ToDictionary(g => g.Key, g => g.Count()),
            profile.Vector.Weights
                .OrderByDescending(x => x.Value)
                .Take(8)
                .Select(x => new ProfileFeatureResponse(Describe(x.Key), Math.Round((decimal)x.Value, 4)))
                .ToList());
    }

    public async Task<IReadOnlyList<PairedItemResponse>> GetPairsAsync(int menuItemId, int? userId, CancellationToken cancellationToken = default)
    {
        if (!await dbContext.MenuItems.AnyAsync(x => x.Id == menuItemId, cancellationToken))
        {
            throw new NotFoundException($"Jelo sa Id {menuItemId} ne postoji.");
        }

        var model = await GetModelAsync(cancellationToken);
        if (!model.Items.TryGetValue(menuItemId, out var source) || !model.PairsByItem.TryGetValue(menuItemId, out var pairs))
        {
            return [];
        }

        var availableIds = await AvailableItemIdsAsync(cancellationToken);
        var top = PairRanker.Top(pairs, availableIds, _options);
        var cards = await LoadCardsAsync(top.Select(x => x.Pair.OtherItemId), userId, cancellationToken);

        return top
            .Where(x => cards.ContainsKey(x.Pair.OtherItemId))
            .Select(x => new PairedItemResponse(
                cards[x.Pair.OtherItemId],
                x.Pair.PairCount,
                x.Pair.Strength,
                Math.Round((decimal)x.Relevance, 4),
                $"Gosti koji naruče {source.Name} često uzimaju i {model.Items[x.Pair.OtherItemId].Name}"))
            .ToList();
    }

    // --- Model ---------------------------------------------------------------------------------------------------------

    private async Task<RecommendationModel> GetModelAsync(CancellationToken cancellationToken)
    {
        var cached = cache.GetModel();
        if (cached is not null)
        {
            return cached;
        }

        var model = await LoadModelAsync(cancellationToken);
        cache.SetModel(model);
        return model;
    }

    private async Task<RecommendationModel> LoadModelAsync(CancellationToken cancellationToken)
    {
        var rows = await dbContext.MenuItems.AsNoTracking()
            .Join(dbContext.MenuItemStats, item => item.Id, stats => stats.MenuItemId, (item, stats) => new
            {
                item.Id,
                item.Name,
                item.MenuCategoryId,
                CategoryName = item.MenuCategory.Name,
                TagIds = item.MenuItemDietaryTags.Select(t => t.DietaryTagId).ToList(),
                stats.FeatureVectorJson,
                stats.PopularityScore,
                stats.AvgRatingNormalized,
                stats.AvgRating,
                stats.OrdersLast7Days,
                stats.OrdersLast30Days,
                stats.ComputedAt,
            })
            .ToListAsync(cancellationToken);

        var featureWeights = FeatureWeights.From(_options);
        var items = new Dictionary<int, ModelItem>();
        foreach (var row in rows)
        {
            try
            {
                items[row.Id] = new ModelItem(
                    row.Id, row.Name, row.MenuCategoryId, row.CategoryName, FeatureVector.FromJson(row.FeatureVectorJson, featureWeights), row.TagIds,
                    row.PopularityScore, row.AvgRatingNormalized, row.AvgRating, row.OrdersLast7Days, row.OrdersLast30Days);
            }
            catch (Exception ex) when (ex is System.Text.Json.JsonException or KeyNotFoundException or InvalidOperationException or FormatException)
            {
                // Red iz starijeg oblika vektora: preskace se do sljedeceg preracuna.
                logger.LogWarning(ex, "Vektor jela {MenuItemId} se ne može pročitati - jelo se preskače do sljedećeg preračuna.", row.Id);
            }
        }

        var tagNames = await dbContext.DietaryTags.AsNoTracking().ToDictionaryAsync(x => x.Id, x => x.Name, cancellationToken);
        var categoryNames = items.Values.DistinctBy(x => x.CategoryId).ToDictionary(x => x.CategoryId, x => x.CategoryName);

        var pairRows = await dbContext.MenuItemPairs.AsNoTracking()
            .Select(p => new { p.MenuItemAId, p.MenuItemBId, p.PairCount, p.Strength })
            .ToListAsync(cancellationToken);

        // Par je pohranjen jednom (A < B); za pretragu po jelu treba oba smjera.
        var pairsByItem = pairRows
            .SelectMany(p => new[]
            {
                (Item: p.MenuItemAId, Pair: new ModelPair(p.MenuItemBId, p.PairCount, p.Strength)),
                (Item: p.MenuItemBId, Pair: new ModelPair(p.MenuItemAId, p.PairCount, p.Strength)),
            })
            .Where(x => items.ContainsKey(x.Item) && items.ContainsKey(x.Pair.OtherItemId))
            .GroupBy(x => x.Item)
            .ToDictionary(g => g.Key, g => (IReadOnlyList<ModelPair>)g.Select(x => x.Pair).ToList());

        return new RecommendationModel
        {
            Items = items,
            TagNames = tagNames,
            CategoryNames = categoryNames,
            PairsByItem = pairsByItem,
            ComputedAt = rows.Count == 0 ? null : rows.Max(r => r.ComputedAt),
        };
    }

    // --- Korisnik ------------------------------------------------------------------------------------------------------

    private async Task<IReadOnlyList<RankedRecommendation>> BuildRankedAsync(int userId, RecommendationModel model, CancellationToken cancellationToken)
    {
        var now = DateTime.UtcNow;
        var signals = await LoadSignalsAsync(userId, cancellationToken);
        var profile = ProfileBuilder.Build(signals, model, _options, now);

        // Jela naručena u posljednjih 24 sata se ne preporučuju ponovo.
        var since = now.AddHours(-_options.RecentOrderExclusionHours);
        var recentlyOrdered = (await dbContext.OrderItems.AsNoTracking()
                .Where(x => x.Order.UserId == userId && x.Order.Status != OrderStatus.Cancelled && x.Order.CreatedAt >= since)
                .Select(x => x.MenuItemId)
                .Distinct()
                .ToListAsync(cancellationToken))
            .ToHashSet();

        var ranked = model.Items.Values
            .Where(item => !recentlyOrdered.Contains(item.Id))
            .Select(item => RecommendationScorer.Score(profile, item, _options))
            .OrderByDescending(scored => scored.Score)
            .ThenBy(scored => scored.Item.Id)
            .Select(scored => new RankedRecommendation(scored, ReasonBuilder.Build(scored, profile, model, _options)))
            .ToList();

        cache.SetUser(userId, ranked);
        logger.LogDebug(
            "Preporuke za korisnika {UserId}: {Signals} signala, hladni start {ColdStart}, {Count} jela.",
            userId, profile.SignalCount, profile.IsColdStart(_options), ranked.Count);
        return ranked;
    }

    /// <summary>Signali gosta iz stvarnih izvora (narudžbe, recenzije, omiljena, pregledi i pretrage); iz svakog najnoviji, pa se profil reže na najnovijih N ukupno.</summary>
    private async Task<List<UserSignal>> LoadSignalsAsync(int userId, CancellationToken cancellationToken)
    {
        var limit = _options.MaxProfileSignals;

        var orders = await dbContext.OrderItems.AsNoTracking()
            .Where(x => x.Order.UserId == userId && x.Order.Status == OrderStatus.Completed)
            .OrderByDescending(x => x.Order.CompletedAt ?? x.Order.CreatedAt)
            .Take(limit)
            .Select(x => new { x.MenuItemId, At = x.Order.CompletedAt ?? x.Order.CreatedAt })
            .ToListAsync(cancellationToken);

        var reviews = await dbContext.Reviews.AsNoTracking()
            .Where(x => x.UserId == userId && x.MenuItemId != null)
            .OrderByDescending(x => x.CreatedAt)
            .Take(limit)
            .Select(x => new { x.MenuItemId, x.Rating, x.CreatedAt })
            .ToListAsync(cancellationToken);

        var favorites = await dbContext.Favorites.AsNoTracking()
            .Where(x => x.UserId == userId)
            .OrderByDescending(x => x.CreatedAt)
            .Take(limit)
            .Select(x => new { x.MenuItemId, x.CreatedAt })
            .ToListAsync(cancellationToken);

        var interactions = await dbContext.UserInteractions.AsNoTracking()
            .Where(x => x.UserId == userId && (x.Type == InteractionType.View || x.Type == InteractionType.Search))
            .OrderByDescending(x => x.CreatedAt)
            .Take(limit)
            .Select(x => new { x.Type, x.MenuItemId, x.SearchTerm, x.CreatedAt })
            .ToListAsync(cancellationToken);

        return
        [
            .. orders.Select(x => new UserSignal(SignalKind.Order, x.At, x.MenuItemId, null, null)),
            .. reviews.Select(x => new UserSignal(SignalKind.Review, x.CreatedAt, x.MenuItemId, x.Rating, null)),
            .. favorites.Select(x => new UserSignal(SignalKind.Favorite, x.CreatedAt, x.MenuItemId, null, null)),
            .. interactions.Select(x => x.Type == InteractionType.Search
                ? new UserSignal(SignalKind.Search, x.CreatedAt, null, null, x.SearchTerm)
                : new UserSignal(SignalKind.View, x.CreatedAt, x.MenuItemId, null, null)),
        ];
    }

    // --- Zajednicko ----------------------------------------------------------------------------------------------------

    private async Task<HashSet<int>> AvailableItemIdsAsync(CancellationToken cancellationToken) =>
        (await dbContext.MenuItems.AsNoTracking().Where(x => x.IsAvailable).Select(x => x.Id).ToListAsync(cancellationToken)).ToHashSet();

    private async Task<Dictionary<int, MenuItemResponse>> LoadCardsAsync(IEnumerable<int> ids, int? userId, CancellationToken cancellationToken)
    {
        var idList = ids.Distinct().ToList();
        if (idList.Count == 0)
        {
            return [];
        }

        var cards = await dbContext.MenuItems.AsNoTracking()
            .Where(x => idList.Contains(x.Id) && x.IsAvailable)
            .Select(MenuItemProjection.ToResponse(dbContext, userId))
            .ToListAsync(cancellationToken);

        return cards.ToDictionary(x => x.Id);
    }
}
