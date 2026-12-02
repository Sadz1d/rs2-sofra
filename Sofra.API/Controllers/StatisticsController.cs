using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sofra.Shared.Constants;
using Sofra.API.DTOs;
using Sofra.API.DTOs.Statistics;
using Sofra.API.Requests;
using Sofra.API.Requests.Statistics;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Controllers;

[ApiController]
[Route("api/statistics")]
[Authorize]
public class StatisticsController(IStatisticsService service, IRecommendationStatisticsService recommendationStatistics) : ControllerBase
{
    /// <summary>Sve za Dashboard u jednom pozivu - dostupno svom osoblju. Finansijska polja
    /// (promet, prosjecna vrijednost narudzbe, PDV) dolaze null za ne-Admin osoblje.</summary>
    [HttpGet("dashboard")]
    [Authorize(Roles = $"{Roles.Admin},{Roles.Konobar},{Roles.Kuhar}")]
    public async Task<ActionResult<DashboardResponse>> Dashboard([FromQuery] RevenueStatisticsRequest request, CancellationToken cancellationToken)
    {
        var result = await service.GetDashboardAsync(request, User.IsInRole(Roles.Admin), cancellationToken);
        return Ok(result);
    }

    [HttpGet("revenue")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<IReadOnlyList<RevenueStatItem>>> Revenue([FromQuery] RevenueStatisticsRequest request, CancellationToken cancellationToken)
    {
        var result = await service.GetRevenueAsync(request, cancellationToken);
        return Ok(result);
    }

    [HttpGet("orders-by-status")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<IReadOnlyList<OrderStatusStatItem>>> OrdersByStatus([FromQuery] DateRangeRequest request, CancellationToken cancellationToken)
    {
        var result = await service.GetOrdersByStatusAsync(request, cancellationToken);
        return Ok(result);
    }

    [HttpGet("average-order-value")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<AverageOrderValueResponse>> AverageOrderValue([FromQuery] DateRangeRequest request, CancellationToken cancellationToken)
    {
        var result = await service.GetAverageOrderValueAsync(request, cancellationToken);
        return Ok(result);
    }

    [HttpGet("top-items")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<IReadOnlyList<TopMenuItemStatItem>>> TopItems([FromQuery] DateRangeRequest request, [FromQuery] int take, CancellationToken cancellationToken)
    {
        var result = await service.GetTopMenuItemsAsync(request, take <= 0 ? 10 : take, cancellationToken);
        return Ok(result);
    }

    [HttpGet("zone-occupancy")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<IReadOnlyList<ZoneOccupancyStatItem>>> ZoneOccupancy([FromQuery] DateRangeRequest request, CancellationToken cancellationToken)
    {
        var result = await service.GetZoneOccupancyAsync(request, cancellationToken);
        return Ok(result);
    }

    /// <summary>Broj narudzbi i promet po satu dana (lokalno vrijeme restorana).</summary>
    [HttpGet("peak-hours")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<IReadOnlyList<PeakHourStatItem>>> PeakHours([FromQuery] DateRangeRequest request, CancellationToken cancellationToken)
    {
        var result = await service.GetPeakHoursAsync(request, cancellationToken);
        return Ok(result);
    }

    /// <summary>Promet i prosjecna ocjena usluge po konobaru.</summary>
    [HttpGet("waiters")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<IReadOnlyList<WaiterStatItem>>> Waiters([FromQuery] DateRangeRequest request, CancellationToken cancellationToken)
    {
        var result = await service.GetWaiterStatsAsync(request, cancellationToken);
        return Ok(result);
    }

    /// <summary>Prikazi, klikovi i CTR preporuka te udio narudzbi s preporucenim jelom u periodu.</summary>
    [HttpGet("recommendations/summary")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<RecommendationSummaryResponse>> RecommendationSummary([FromQuery] DateRangeRequest request, CancellationToken cancellationToken)
    {
        var result = await recommendationStatistics.GetSummaryAsync(request, cancellationToken);
        return Ok(result);
    }

    /// <summary>CTR preporuka po danima ili mjesecima.</summary>
    [HttpGet("recommendations/ctr-over-time")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<IReadOnlyList<RecommendationCtrPoint>>> RecommendationCtrOverTime([FromQuery] RevenueStatisticsRequest request, CancellationToken cancellationToken)
    {
        var result = await recommendationStatistics.GetCtrOverTimeAsync(request, cancellationToken);
        return Ok(result);
    }

    /// <summary>Preporucivana jela s brojem prikaza, klikova i CTR-om (paginirano; moze se filtrirati na jela bez klikova).</summary>
    [HttpGet("recommendations/items")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<PagedResult<RecommendationItemStatItem>>> RecommendationItems([FromQuery] RecommendationItemStatsRequest request, CancellationToken cancellationToken)
    {
        var result = await recommendationStatistics.GetItemsAsync(request, cancellationToken);
        return Ok(result);
    }

    [HttpGet("average-rating")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<AverageRatingResponse>> AverageRating([FromQuery] DateRangeRequest request, CancellationToken cancellationToken)
    {
        var result = await service.GetAverageRatingAsync(request, cancellationToken);
        return Ok(result);
    }
}
