using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Sofra.Shared.Events;
using Sofra.Worker.Data;
using Sofra.Worker.Enums;
using Sofra.Worker.Options;

namespace Sofra.Worker.Messaging.Consumers;

/// <summary>Notifikacija svim gostima o novoj obavijesti. Nema e-mail sablon (nije trazen); sadrzaj je u NotificationContent.</summary>
public class NewsPublishedConsumer(
    RabbitMqConnectionService connectionService,
    IOptions<RabbitMqOptions> rabbitOptions,
    IServiceScopeFactory scopeFactory,
    ILogger<NewsPublishedConsumer> logger)
    : EventConsumerBase<NewsPublishedEvent>(connectionService, rabbitOptions, scopeFactory, logger, "sofra.news-published", EventRoutingKeys.NewsPublished)
{
    protected override async Task PersistAsync(NewsPublishedEvent @event, IServiceProvider services, CancellationToken cancellationToken)
    {
        var dbContext = services.GetRequiredService<WorkerDbContext>();
        var (title, text) = NotificationContent.For(@event);

        var inserted = await GuestNotificationWriter.InsertForAllGuestsAsync(
            dbContext, NotificationType.News, title, text, @event.NewsId, DateTime.UtcNow, cancellationToken);

        logger.LogInformation("Obavijest {NewsId}: upisano {Count} notifikacija gostima.", @event.NewsId, inserted);
    }
}
