using Microsoft.AspNetCore.SignalR;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Sofra.API.Hubs;
using Sofra.API.Hubs.Messages;
using Sofra.API.Options;
using Sofra.Shared.Events;

namespace Sofra.API.Messaging.Consumers;

/// <summary>Live-push svim prijavljenim gostima (jedna poruka u grupu); Worker upisuje trajne Notification redove - sadrzaj dolazi iz zajednickog NotificationContent.</summary>
public class PromotionActivatedNotifyConsumer(
    RabbitMqConnectionService connectionService,
    IOptions<RabbitMqOptions> rabbitOptions,
    IServiceScopeFactory scopeFactory,
    ILogger<PromotionActivatedNotifyConsumer> logger)
    : NotificationPushConsumerBase<PromotionActivatedEvent>(connectionService, rabbitOptions, scopeFactory, logger, "sofra.api-notify.promotion-activated", EventRoutingKeys.PromotionActivated)
{
    protected override async Task PushAsync(PromotionActivatedEvent @event, IServiceProvider services, CancellationToken cancellationToken)
    {
        var hub = services.GetRequiredService<IHubContext<NotificationHub>>();
        var (title, text) = NotificationContent.For(@event);

        await hub.Clients.Group(NotificationHub.GuestsGroup).SendAsync(
            "notificationReceived",
            new NotificationPushMessage(title, text, "Promotion", @event.PromotionId, @event.OccurredAt),
            cancellationToken);
    }
}
