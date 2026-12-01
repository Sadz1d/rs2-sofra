using Sofra.API.Data;
using Sofra.API.Entities;
using Sofra.API.Enums;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Services;

/// <summary>
/// Upisuje interakcije iz reda u bazu u serijama (jedan SaveChanges za do <see cref="BatchSize"/> interakcija). Ako serija
/// padne (npr. nepostojeće jelo krši FK), interakcije se upisuju pojedinačno da jedna loša ne odnese ostale; greške se
/// loguju i nikad ne dolaze do korisnika - zahtjev je odavno završen.
/// </summary>
public sealed class InteractionWriterHostedService(
    InteractionRecorder recorder,
    IRecommendationCache recommendationCache,
    IServiceScopeFactory scopeFactory,
    ILogger<InteractionWriterHostedService> logger) : BackgroundService
{
    private const int BatchSize = 100;

    protected override async Task ExecuteAsync(CancellationToken stoppingToken)
    {
        var batch = new List<UserInteraction>(BatchSize);

        try
        {
            while (await recorder.Reader.WaitToReadAsync(stoppingToken))
            {
                batch.Clear();
                while (batch.Count < BatchSize && recorder.Reader.TryRead(out var interaction))
                {
                    batch.Add(interaction);
                }

                await WriteAsync(batch, stoppingToken);
            }
        }
        catch (OperationCanceledException)
        {
            // Normalno gašenje servisa.
        }
    }

    private async Task WriteAsync(List<UserInteraction> batch, CancellationToken cancellationToken)
    {
        try
        {
            using var scope = scopeFactory.CreateScope();
            var dbContext = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            dbContext.UserInteractions.AddRange(batch);
            await dbContext.SaveChangesAsync(cancellationToken);
            InvalidateRecommendations(batch);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogWarning(ex, "Upis serije od {Count} interakcija nije uspio - pokušava se pojedinačno.", batch.Count);
            foreach (var interaction in batch)
            {
                await WriteSingleAsync(interaction, cancellationToken);
            }
        }
    }

    /// <summary>Pregled, pretraga i omiljeno mijenjaju profil gosta; prikaz i klik preporuke ne (samo mjere ucinak).</summary>
    private void InvalidateRecommendations(IEnumerable<UserInteraction> written)
    {
        var profileTypes = new[] { InteractionType.View, InteractionType.Search, InteractionType.Favorite };
        foreach (var userId in written.Where(x => profileTypes.Contains(x.Type)).Select(x => x.UserId).Distinct())
        {
            recommendationCache.InvalidateUser(userId);
        }
    }

    private async Task WriteSingleAsync(UserInteraction interaction, CancellationToken cancellationToken)
    {
        try
        {
            using var scope = scopeFactory.CreateScope();
            var dbContext = scope.ServiceProvider.GetRequiredService<AppDbContext>();
            dbContext.UserInteractions.Add(new UserInteraction
            {
                UserId = interaction.UserId,
                MenuItemId = interaction.MenuItemId,
                Type = interaction.Type,
                SearchTerm = interaction.SearchTerm,
                CreatedAt = interaction.CreatedAt,
            });
            await dbContext.SaveChangesAsync(cancellationToken);
            InvalidateRecommendations([interaction]);
        }
        catch (Exception ex) when (ex is not OperationCanceledException)
        {
            logger.LogWarning(ex, "Interakcija tipa {Type} (jelo {MenuItemId}) nije upisana i odbacuje se.", interaction.Type, interaction.MenuItemId);
        }
    }
}
