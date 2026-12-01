using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Sofra.Shared.Events;
using Sofra.Worker.Options;
using Sofra.Worker.Services;

namespace Sofra.Worker.Messaging.Consumers;

/// <summary>
/// Preračun podataka sistema preporuke (MenuItemStats, MenuItemPair). Za razliku od ostalih consumera, upis radi sam
/// kalkulator u jednoj transakciji (SaveChanges unutar PersistAsync); to je bezbjedno jer je preračun idempotentan,
/// pa ponovna isporuka iste poruke samo ponovo izračuna isti rezultat.
/// </summary>
public class RecommenderRecalculateConsumer(
    RabbitMqConnectionService connectionService,
    IOptions<RabbitMqOptions> rabbitOptions,
    IServiceScopeFactory scopeFactory,
    ILogger<RecommenderRecalculateConsumer> logger)
    : EventConsumerBase<RecommenderRecalculateEvent>(connectionService, rabbitOptions, scopeFactory, logger, "sofra.recommender-recalculate", EventRoutingKeys.RecommenderRecalculate)
{
    protected override async Task PersistAsync(RecommenderRecalculateEvent @event, IServiceProvider services, CancellationToken cancellationToken)
    {
        logger.LogInformation(
            "Preračun preporuka zatražen ({Trigger}, korisnik {UserId}, događaj {EventId}).",
            @event.Trigger, @event.RequestedByUserId, @event.EventId);

        var result = await services.GetRequiredService<RecommenderCalculator>().RecalculateAsync(cancellationToken);

        // Tek sad (podaci su vec u bazi) API smije odbaciti keširani model i preporuke.
        await services.GetRequiredService<WorkerEventPublisher>().PublishAsync(
            new RecommenderRecalculatedEvent(Guid.NewGuid(), DateTime.UtcNow, result.Items, result.Pairs),
            EventRoutingKeys.RecommenderRecalculated,
            cancellationToken);
    }
}
