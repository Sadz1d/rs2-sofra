using System.Text.Json;
using Microsoft.Extensions.Options;
using RabbitMQ.Client;
using Sofra.Shared.Events;
using Sofra.Worker.Options;

namespace Sofra.Worker.Messaging;

/// <summary>
/// Objavljuje dogadjaje koje Worker salje API-ju (npr. zavrsen preracun preporuka). Ako RabbitMQ ne prihvati poruku,
/// greska se loguje i ne ruši obradu: API svejedno osvježava model po isteku kesa.
/// </summary>
public sealed class WorkerEventPublisher(
    RabbitMqConnectionService connectionService,
    IOptions<RabbitMqOptions> options,
    ILogger<WorkerEventPublisher> logger)
{
    public async Task PublishAsync<TEvent>(TEvent @event, string routingKey, CancellationToken cancellationToken) where TEvent : class, IEvent
    {
        try
        {
            using var channel = await connectionService.Connection.CreateChannelAsync(cancellationToken: cancellationToken);
            await channel.ExchangeDeclareAsync(options.Value.Exchange, ExchangeType.Topic, durable: true, cancellationToken: cancellationToken);

            var properties = new BasicProperties { Persistent = true, ContentType = "application/json" };
            await channel.BasicPublishAsync(
                options.Value.Exchange, routingKey, mandatory: false, properties, JsonSerializer.SerializeToUtf8Bytes(@event), cancellationToken);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Događaj {EventType} ({RoutingKey}) nije objavljen na RabbitMQ.", typeof(TEvent).Name, routingKey);
        }
    }
}
