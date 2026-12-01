namespace Sofra.API.Recommender;

/// <summary>Jelo u modelu preporuke: osobine i statistika koje je izračunao Worker.</summary>
public sealed record ModelItem(
    int Id,
    string Name,
    int CategoryId,
    string CategoryName,
    FeatureVector Vector,
    IReadOnlyList<int> TagIds,
    decimal Popularity,
    decimal AvgRatingNormalized,
    decimal? AvgRating,
    int OrdersLast7Days,
    int OrdersLast30Days);

/// <summary>Veza jela sa drugim jelom iz iste narudžbe (MenuItemPair).</summary>
public sealed record ModelPair(int OtherItemId, int PairCount, decimal Strength);

/// <summary>
/// Sve što preporuka treba a ne zavisi od korisnika: jela s vektorima i statistikom, nazivi kategorija i oznaka te parovi.
/// Učitava se jednom i kešira; odbacuje se kad Worker završi preračun.
/// </summary>
public sealed class RecommendationModel
{
    public required IReadOnlyDictionary<int, ModelItem> Items { get; init; }
    public required IReadOnlyDictionary<int, string> TagNames { get; init; }
    public required IReadOnlyDictionary<int, IReadOnlyList<ModelPair>> PairsByItem { get; init; }
    public required IReadOnlyDictionary<int, string> CategoryNames { get; init; }
    public DateTime? ComputedAt { get; init; }

    private IReadOnlyDictionary<int, double>? _tagShares;

    /// <summary>Udio jela koja imaju pojedinu oznaku (0-1); oznaka na većini jela ne razlikuje preporučeno jelo od ostalih.</summary>
    public IReadOnlyDictionary<int, double> TagShares => _tagShares ??= Items.Values
        .SelectMany(x => x.TagIds)
        .GroupBy(id => id)
        .ToDictionary(g => g.Key, g => (double)g.Count() / Items.Count);
}
