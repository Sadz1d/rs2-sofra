using Microsoft.Extensions.DependencyInjection;
using Microsoft.Extensions.Hosting;
using Microsoft.Extensions.Logging;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Services;

/// <summary>
/// Obavijest sa SendPush koja je zakazana za kasnije (PublishAt u buducnosti) ne smije obavijestiti goste dok nije
/// vidljiva. Ovaj servis svake minute provjerava da li je neka takva obavijest u medjuvremenu postala aktuelna i
/// objavljuje dogadjaj; sama notifikacija se i dalje upisuje u Workeru, ovo je samo okidac.
/// </summary>
public class NewsPushHostedService(IServiceScopeFactory scopeFactory, ILogger<NewsPushHostedService> logger) : BackgroundService
{
    private static readonly TimeSpan Interval = TimeSpan.FromMinutes(1);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        using var timer = new PeriodicTimer(Interval);

        do
        {
            try
            {
                using var scope = scopeFactory.CreateScope();
                await scope.ServiceProvider.GetRequiredService<INewsService>().NotifyDueAsync(stoppingToken);
            }
            catch (Exception ex) when (ex is not OperationCanceledException)
            {
                logger.LogError(ex, "Greška pri slanju notifikacija za zakazane obavijesti.");
            }
        }
        while (await timer.WaitForNextTickAsync(stoppingToken));
    }
}
