using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Sofra.Shared.Events;
using Sofra.Worker.Data;
using Sofra.Worker.Entities;
using Sofra.Worker.Enums;
using Sofra.Worker.Options;

namespace Sofra.Worker.Messaging.Consumers;

/// <summary>Notifikacija gostu o odgovoru menadzera na njegovu recenziju (ReferenceId je jelo koje je ocijenjeno).</summary>
public class ReviewRepliedConsumer(
    RabbitMqConnectionService connectionService,
    IOptions<RabbitMqOptions> rabbitOptions,
    IServiceScopeFactory scopeFactory,
    ILogger<ReviewRepliedConsumer> logger)
    : EventConsumerBase<ReviewRepliedEvent>(connectionService, rabbitOptions, scopeFactory, logger, "sofra.review-replied", EventRoutingKeys.ReviewReplied)
{
    protected override Task PersistAsync(ReviewRepliedEvent @event, IServiceProvider services, CancellationToken cancellationToken)
    {
        var dbContext = services.GetRequiredService<WorkerDbContext>();
        var (title, text) = NotificationContent.For(@event);

        dbContext.Notifications.Add(new Notification
        {
            UserId = @event.UserId,
            Type = NotificationType.Review,
            Title = title,
            Text = text,
            ReferenceId = @event.MenuItemId,
            IsRead = false,
            CreatedAt = DateTime.UtcNow,
        });

        return Task.CompletedTask;
    }
}
