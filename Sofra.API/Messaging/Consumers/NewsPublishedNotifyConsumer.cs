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
public class NewsPublishedNotifyConsumer(
    RabbitMqConnectionService connectionService,
    IOptions<RabbitMqOptions> rabbitOptions,
    IServiceScopeFactory scopeFactory,
    ILogger<NewsPublishedNotifyConsumer> logger)
    : NotificationPushConsumerBase<NewsPublishedEvent>(connectionService, rabbitOptions, scopeFactory, logger, "sofra.api-notify.news-published", EventRoutingKeys.NewsPublished)
{
    protected override async Task PushAsync(NewsPublishedEvent @event, IServiceProvider services, CancellationToken cancellationToken)
    {
        var hub = services.GetRequiredService<IHubContext<NotificationHub>>();
        var (title, text) = NotificationContent.For(@event);

        await hub.Clients.Group(NotificationHub.GuestsGroup).SendAsync(
            "notificationReceived",
            new NotificationPushMessage(title, text, "News", @event.NewsId, @event.OccurredAt),
            cancellationToken);
    }
}
