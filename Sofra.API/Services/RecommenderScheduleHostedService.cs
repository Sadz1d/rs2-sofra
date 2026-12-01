using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using Sofra.API.Data;
using Sofra.API.Options;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Services;

/// <summary>
/// Okidač noćnog preračuna preporuka: svaki dan u <see cref="RecommenderOptions.RecalculateAtUtc"/> (UTC) objavljuje
/// zahtjev na RabbitMQ. Sam preračun radi Worker - ovaj servis samo okida. Pri prvom pokretanju, kad još nema
/// nikakvih podataka (svježa baza), zahtjev se objavljuje jednom odmah (uz kratko čekanje da Worker podigne svoj red),
/// da demo ne mora čekati do noći.
/// </summary>
public class RecommenderScheduleHostedService(
    IServiceScopeFactory scopeFactory,
    IOptions<RecommenderOptions> options,
    ILogger<RecommenderScheduleHostedService> logger) : BackgroundService
{
    private static readonly TimeSpan StartupDelay = TimeSpan.FromSeconds(30);

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        try
        {
            await Task.Delay(StartupDelay, stoppingToken);
            await RequestIfEmptyAsync(stoppingToken);

            while (!stoppingToken.IsCancellationRequested)
            {
                await Task.Delay(UntilNextRun(DateTime.UtcNow, ParseTime(options.Value.RecalculateAtUtc)), stoppingToken);
                await RequestAsync("Scheduled", stoppingToken);
            }
        }
        catch (OperationCanceledException)
        {
            // Normalno gašenje servisa.
        }
    }

    /// <summary>Vrijeme do sljedećeg pojavljivanja datog sata (UTC) - danas ako tek dolazi, inače sutra.</summary>
    public static TimeSpan UntilNextRun(DateTime utcNow, TimeOnly runAt)
    {
        var next = utcNow.Date.Add(runAt.ToTimeSpan());
        if (next <= utcNow)
        {
            next = next.AddDays(1);
        }

        return next - utcNow;
    }

    public static bool IsValidTime(string value) => TimeOnly.TryParseExact(value, "HH:mm", out _);

    private static TimeOnly ParseTime(string value) => TimeOnly.ParseExact(value, "HH:mm");

    private async Task RequestIfEmptyAsync(CancellationToken cancellationToken)
    {
        try
        {
            using var scope = scopeFactory.CreateScope();
            var dbContext = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            if (!await dbContext.MenuItemStats.AnyAsync(cancellationToken))
            {
                await RequestAsync("Startup", cancellationToken);
            }
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Provjera podataka preporuka pri pokretanju nije uspjela.");
        }
    }

    private async Task RequestAsync(string trigger, CancellationToken cancellationToken)
    {
        try
        {
            using var scope = scopeFactory.CreateScope();
            var job = scope.ServiceProvider.GetRequiredService<IRecommenderJobService>();
            var requested = await job.RequestRecalculationAsync(trigger, requestedByUserId: null, cancellationToken);
            logger.LogInformation("Zahtjev za preračun preporuka ({Trigger}) objavljen, događaj {EventId}.", trigger, requested.EventId);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogError(ex, "Objavljivanje zahtjeva za preračun preporuka ({Trigger}) nije uspjelo.", trigger);
        }
    }
}
