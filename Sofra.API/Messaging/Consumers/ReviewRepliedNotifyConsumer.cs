using Microsoft.AspNetCore.SignalR;
using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Sofra.API.Hubs;
using Sofra.API.Hubs.Messages;
using Sofra.API.Options;
using Sofra.Shared.Events;

namespace Sofra.API.Messaging.Consumers;

/// <summary>Live-push gostu koji je napisao recenziju; Worker upisuje trajni Notification red - sadrzaj dolazi iz zajednickog NotificationContent.</summary>
public class ReviewRepliedNotifyConsumer(
    RabbitMqConnectionService connectionService,
    IOptions<RabbitMqOptions> rabbitOptions,
    IServiceScopeFactory scopeFactory,
    ILogger<ReviewRepliedNotifyConsumer> logger)
    : NotificationPushConsumerBase<ReviewRepliedEvent>(connectionService, rabbitOptions, scopeFactory, logger, "sofra.api-notify.review-replied", EventRoutingKeys.ReviewReplied)
{
    protected override async Task PushAsync(ReviewRepliedEvent @event, IServiceProvider services, CancellationToken cancellationToken)
    {
        var hub = services.GetRequiredService<IHubContext<NotificationHub>>();
        var (title, text) = NotificationContent.For(@event);

        await hub.Clients.Group($"user:{@event.UserId}").SendAsync(
            "notificationReceived",
            new NotificationPushMessage(title, text, "Review", @event.MenuItemId, @event.OccurredAt),
            cancellationToken);
    }
}
