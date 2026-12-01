using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Logging;
using Microsoft.Extensions.Options;
using Sofra.API.Options;
using Sofra.API.Services.Interfaces;
using Sofra.Shared.Events;

namespace Sofra.API.Messaging.Consumers;

/// <summary>Worker je završio preračun: model i preporuke po korisniku u kešu više ne vrijede. (Zaseban red; poruka se uvijek ack-uje.)</summary>
public class RecommenderRecalculatedConsumer(
    RabbitMqConnectionService connectionService,
    IOptions<RabbitMqOptions> rabbitOptions,
    IServiceScopeFactory scopeFactory,
    ILogger<RecommenderRecalculatedConsumer> logger)
    : NotificationPushConsumerBase<RecommenderRecalculatedEvent>(connectionService, rabbitOptions, scopeFactory, logger, "sofra.api-cache.recommender-recalculated", EventRoutingKeys.RecommenderRecalculated)
{
    protected override Task PushAsync(RecommenderRecalculatedEvent @event, IServiceProvider services, CancellationToken cancellationToken)
    {
        services.GetRequiredService<IRecommendationCache>().InvalidateAll();
        logger.LogInformation("Preračun preporuka završen ({Items} jela, {Pairs} parova) - keš preporuka je odbačen.", @event.Items, @event.Pairs);
        return Task.CompletedTask;
    }
}
