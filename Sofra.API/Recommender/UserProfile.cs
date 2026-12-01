using Sofra.API.Options;

namespace Sofra.API.Recommender;

public enum SignalKind
{
    Order,
    Review,
    Favorite,
    View,
    Search,
}

/// <summary>Jedan signal gosta: naručeno jelo (završena narudžba), ocjena, omiljeno, pregled ili pretraga.</summary>
public sealed record UserSignal(SignalKind Kind, DateTime At, int? MenuItemId, int? Rating, string? SearchTerm);

/// <summary>Jelo koje je oblikovalo profil - koristi se za objašnjenje ("Slično jelu X koje ste ocijenili sa 5★").</summary>
public sealed record ReferenceItem(int ItemId, SignalKind Kind, int? Rating);

public sealed class UserProfile
{
    public required FeatureVector Vector { get; init; }
    public required int SignalCount { get; init; }
    public required IReadOnlyList<ReferenceItem> References { get; init; }

    /// <summary>Premalo signala (ili se oni međusobno poništavaju): preporuke idu po popularnosti i ocjeni.</summary>
    public bool IsColdStart(RecommenderOptions options) => SignalCount < options.ColdStartMinSignals || Vector.IsEmpty;
}
