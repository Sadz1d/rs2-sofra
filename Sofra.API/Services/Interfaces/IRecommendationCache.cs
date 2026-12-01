using Sofra.API.Recommender;

namespace Sofra.API.Services.Interfaces;

/// <summary>
/// Keš sistema preporuke: model (jela, vektori, statistika, parovi) i rangirana lista po korisniku. Servisi koji mijenjaju
/// signale (interakcije, narudžbe, recenzije, omiljena) pozivaju <see cref="InvalidateUser"/>, a završen preračun
/// <see cref="InvalidateAll"/>.
/// </summary>
public interface IRecommendationCache
{
    RecommendationModel? GetModel();

    void SetModel(RecommendationModel model);

    IReadOnlyList<RankedRecommendation>? GetUser(int userId);

    void SetUser(int userId, IReadOnlyList<RankedRecommendation> ranked);

    /// <summary>Odbacuje preporuke jednog korisnika (nova interakcija, narudžba, recenzija ili omiljeno).</summary>
    void InvalidateUser(int userId);

    /// <summary>Odbacuje model i preporuke svih korisnika (završen preračun).</summary>
    void InvalidateAll();
}

/// <summary>Rangirano jelo u keširanoj listi korisnika: ocjena i objašnjenje su izračunati jednom, pri gradnji liste.</summary>
public sealed record RankedRecommendation(ScoredItem Scored, Reason Reason);
