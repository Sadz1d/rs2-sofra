using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Sofra.API.Data;
using Sofra.API.DTOs;
using Sofra.API.DTOs.Statistics;
using Sofra.API.Entities;
using Sofra.API.Enums;
using Sofra.API.Options;
using Sofra.API.Requests;
using Sofra.API.Requests.Statistics;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Services;

/// <summary>
/// Mjere uspješnosti preporuka, izračunate iz stvarnih zapisa (nikad procijenjene): CTR iz interakcija
/// <see cref="InteractionType.RecommendationShown"/> i <see cref="InteractionType.RecommendationClicked"/>, a udio narudžbi s
/// preporučenim jelom iz narudžbi i prikaza koji im prethode.
/// </summary>
public class RecommendationStatisticsService(AppDbContext dbContext, IOptions<RecommenderOptions> options) : IRecommendationStatisticsService
{
    private readonly int _attributionWindowDays = options.Value.AttributionWindowDays;

    public async Task<RecommendationSummaryResponse> GetSummaryAsync(DateRangeRequest request, CancellationToken cancellationToken = default)
    {
        var (fromUtc, toUtc) = ToRange(request.DateFrom, request.DateTo);

        var counts = await InteractionsInRange(fromUtc, toUtc)
            .GroupBy(x => x.Type)
            .Select(g => new { Type = g.Key, Count = g.Count() })
            .ToListAsync(cancellationToken);
        var shown = counts.FirstOrDefault(x => x.Type == InteractionType.RecommendationShown)?.Count ?? 0;
        var clicked = counts.FirstOrDefault(x => x.Type == InteractionType.RecommendationClicked)?.Count ?? 0;

        // Narudzba "ima preporuceno jelo" kad sadrzi jelo koje je istom gostu prikazano kao preporuka prije narudzbe,
        // najvise AttributionWindowDays dana ranije. Provjera je jedan upit nad bazom (EXISTS), bez ucitavanja narudzbi.
        var window = _attributionWindowDays;
        var orders = dbContext.Orders.AsNoTracking()
            .Where(o => o.CreatedAt >= fromUtc && o.CreatedAt < toUtc && o.Status != OrderStatus.Cancelled);
        var ordersTotal = await orders.CountAsync(cancellationToken);
        var ordersWithRecommended = await orders.CountAsync(
            o => o.Items.Any(i => dbContext.UserInteractions.Any(u =>
                u.UserId == o.UserId
                && u.Type == InteractionType.RecommendationShown
                && u.MenuItemId == i.MenuItemId
                && u.CreatedAt < o.CreatedAt
                && u.CreatedAt >= o.CreatedAt.AddDays(-window))),
            cancellationToken);

        return new RecommendationSummaryResponse(
            shown, clicked, Ratio(clicked, shown), ordersTotal, ordersWithRecommended, Ratio(ordersWithRecommended, ordersTotal), window);
    }

    public async Task<IReadOnlyList<RecommendationCtrPoint>> GetCtrOverTimeAsync(RevenueStatisticsRequest request, CancellationToken cancellationToken = default)
    {
        var (fromUtc, toUtc) = ToRange(request.DateFrom, request.DateTo);
        var interactions = InteractionsInRange(fromUtc, toUtc);

        if (request.Period == StatisticsPeriod.Month)
        {
            var months = await interactions
                .GroupBy(x => new { x.CreatedAt.Year, x.CreatedAt.Month })
                .Select(g => new
                {
                    g.Key.Year,
                    g.Key.Month,
                    Shown = g.Count(x => x.Type == InteractionType.RecommendationShown),
                    Clicked = g.Count(x => x.Type == InteractionType.RecommendationClicked),
                })
                .OrderBy(x => x.Year).ThenBy(x => x.Month)
                .ToListAsync(cancellationToken);

            return months
                .Select(x => new RecommendationCtrPoint(new DateTime(x.Year, x.Month, 1, 0, 0, 0, DateTimeKind.Utc), x.Shown, x.Clicked, Ratio(x.Clicked, x.Shown)))
                .ToList();
        }

        var days = await interactions
            .GroupBy(x => x.CreatedAt.Date)
            .Select(g => new
            {
                Date = g.Key,
                Shown = g.Count(x => x.Type == InteractionType.RecommendationShown),
                Clicked = g.Count(x => x.Type == InteractionType.RecommendationClicked),
            })
            .OrderBy(x => x.Date)
            .ToListAsync(cancellationToken);

        return days
            .Select(x => new RecommendationCtrPoint(DateTime.SpecifyKind(x.Date, DateTimeKind.Utc), x.Shown, x.Clicked, Ratio(x.Clicked, x.Shown)))
            .ToList();
    }

    public async Task<PagedResult<RecommendationItemStatItem>> GetItemsAsync(RecommendationItemStatsRequest request, CancellationToken cancellationToken = default)
    {
        var (fromUtc, toUtc) = ToRange(request.DateFrom, request.DateTo);

        var perItem = InteractionsInRange(fromUtc, toUtc)
            .Where(x => x.MenuItemId != null)
            .GroupBy(x => x.MenuItemId!.Value)
            .Select(g => new
            {
                MenuItemId = g.Key,
                Shown = g.Count(x => x.Type == InteractionType.RecommendationShown),
                Clicked = g.Count(x => x.Type == InteractionType.RecommendationClicked),
            })
            .Where(x => x.Shown > 0);

        // IgnoreQueryFilters: obrisano jelo je i dalje bilo preporucivano u periodu, pa mu historija ostaje vidljiva.
        var query = from stat in perItem
                    join item in dbContext.MenuItems.IgnoreQueryFilters().AsNoTracking() on stat.MenuItemId equals item.Id
                    select new
                    {
                        MenuItemId = item.Id,
                        MenuItemName = item.Name,
                        CategoryName = item.MenuCategory.Name,
                        item.ImageUrl,
                        stat.Shown,
                        stat.Clicked,
                        Ctr = (decimal)stat.Clicked / stat.Shown,
                    };

        if (request.OnlyWithoutClicks)
        {
            query = query.Where(x => x.Clicked == 0);
        }

        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            query = query.Where(x => x.MenuItemName.Contains(request.Search));
        }

        var ordered = request.SortBy?.ToLowerInvariant() switch
        {
            "clicked" => request.SortDesc ? query.OrderByDescending(x => x.Clicked) : query.OrderBy(x => x.Clicked),
            "ctr" => request.SortDesc ? query.OrderByDescending(x => x.Ctr) : query.OrderBy(x => x.Ctr),
            "name" => request.SortDesc ? query.OrderByDescending(x => x.MenuItemName) : query.OrderBy(x => x.MenuItemName),
            _ => request.SortDesc ? query.OrderByDescending(x => x.Shown) : query.OrderBy(x => x.Shown),
        };

        var page = await ordered.ThenBy(x => x.MenuItemId).ToPagedResultAsync(request, cancellationToken);
        return new PagedResult<RecommendationItemStatItem>
        {
            Items = page.Items
                .Select(x => new RecommendationItemStatItem(
                    x.MenuItemId, x.MenuItemName, x.CategoryName, x.ImageUrl, x.Shown, x.Clicked, Math.Round(x.Ctr, 4)))
                .ToList(),
            TotalCount = page.TotalCount,
            Page = page.Page,
            PageSize = page.PageSize,
        };
    }

    private IQueryable<UserInteraction> InteractionsInRange(DateTime fromUtc, DateTime toUtc) =>
        dbContext.UserInteractions.AsNoTracking().Where(x =>
            x.CreatedAt >= fromUtc && x.CreatedAt < toUtc
            && (x.Type == InteractionType.RecommendationShown || x.Type == InteractionType.RecommendationClicked));

    private static decimal Ratio(int part, int whole) => whole == 0 ? 0m : Math.Round((decimal)part / whole, 4);

    private static (DateTime FromUtc, DateTime ToUtcExclusive) ToRange(DateOnly from, DateOnly to) =>
        (from.ToDateTime(TimeOnly.MinValue), to.AddDays(1).ToDateTime(TimeOnly.MinValue));
}
