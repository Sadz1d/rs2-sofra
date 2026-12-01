using Sofra.API.DTOs;
using Sofra.API.DTOs.Statistics;
using Sofra.API.Requests;
using Sofra.API.Requests.Statistics;

namespace Sofra.API.Services.Interfaces;

public interface IRecommendationStatisticsService
{
    Task<RecommendationSummaryResponse> GetSummaryAsync(DateRangeRequest request, CancellationToken cancellationToken = default);

    Task<IReadOnlyList<RecommendationCtrPoint>> GetCtrOverTimeAsync(RevenueStatisticsRequest request, CancellationToken cancellationToken = default);

    Task<PagedResult<RecommendationItemStatItem>> GetItemsAsync(RecommendationItemStatsRequest request, CancellationToken cancellationToken = default);
}
