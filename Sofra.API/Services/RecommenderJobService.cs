using Microsoft.EntityFrameworkCore;
using Sofra.API.Data;
using Sofra.API.DTOs.Recommender;
using Sofra.API.Services.Interfaces;
using Sofra.Shared.Events;

namespace Sofra.API.Services;

public class RecommenderJobService(AppDbContext dbContext, IEventPublisher eventPublisher) : IRecommenderJobService
{
    public async Task<RecalculationRequestedResponse> RequestRecalculationAsync(string trigger, int? requestedByUserId, CancellationToken cancellationToken = default)
    {
        var @event = new RecommenderRecalculateEvent(Guid.NewGuid(), DateTime.UtcNow, trigger, requestedByUserId);
        await eventPublisher.PublishAsync(@event, EventRoutingKeys.RecommenderRecalculate, cancellationToken);
        return new RecalculationRequestedResponse(@event.EventId, @event.OccurredAt);
    }

    public async Task<RecommenderStatusResponse> GetStatusAsync(CancellationToken cancellationToken = default)
    {
        var stats = await dbContext.MenuItemStats.AsNoTracking()
            .GroupBy(_ => 1)
            .Select(g => new { Count = g.Count(), Last = g.Max(x => x.ComputedAt) })
            .FirstOrDefaultAsync(cancellationToken);

        var pairs = await dbContext.MenuItemPairs.AsNoTracking().CountAsync(cancellationToken);

        return new RecommenderStatusResponse(stats?.Last, stats?.Count ?? 0, pairs);
    }
}
