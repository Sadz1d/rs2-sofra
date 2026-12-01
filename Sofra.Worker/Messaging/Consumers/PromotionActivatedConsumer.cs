using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Sofra.Shared.Events;
using Sofra.Worker.Data;
using Sofra.Worker.Enums;
using Sofra.Worker.Options;

namespace Sofra.Worker.Messaging.Consumers;

/// <summary>Notifikacija svim gostima o aktiviranoj promociji. Nema e-mail sablon (nije trazen); sadrzaj je u NotificationContent.</summary>
public class PromotionActivatedConsumer(
    RabbitMqConnectionService connectionService,
    IOptions<RabbitMqOptions> rabbitOptions,
    IServiceScopeFactory scopeFactory,
    ILogger<PromotionActivatedConsumer> logger)
    : EventConsumerBase<PromotionActivatedEvent>(connectionService, rabbitOptions, scopeFactory, logger, "sofra.promotion-activated", EventRoutingKeys.PromotionActivated)
{
    protected override async Task PersistAsync(PromotionActivatedEvent @event, IServiceProvider services, CancellationToken cancellationToken)
    {
        var dbContext = services.GetRequiredService<WorkerDbContext>();
        var (title, text) = NotificationContent.For(@event);

        var inserted = await GuestNotificationWriter.InsertForAllGuestsAsync(
            dbContext, NotificationType.Promotion, title, text, @event.PromotionId, DateTime.UtcNow, cancellationToken);

        logger.LogInformation("Promocija {PromotionId}: upisano {Count} notifikacija gostima.", @event.PromotionId, inserted);
    }
}
