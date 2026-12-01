using Sofra.API.DTOs.Recommender;

namespace Sofra.API.Services.Interfaces;

public interface IRecommenderJobService
{
    /// <summary>Objavljuje zahtjev za preračun na RabbitMQ; preračun radi Worker. Ne baca zbog nedostupnog RabbitMQ-a (vidi IEventPublisher).</summary>
    Task<RecalculationRequestedResponse> RequestRecalculationAsync(string trigger, int? requestedByUserId, CancellationToken cancellationToken = default);

    Task<RecommenderStatusResponse> GetStatusAsync(CancellationToken cancellationToken = default);
}
