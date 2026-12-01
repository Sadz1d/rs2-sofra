namespace Sofra.API.Options;

public sealed class RecommenderOptions
{
    public const string SectionName = "Recommender";

    /// <summary>Vrijeme (UTC, HH:mm) kad se svake noci objavljuje zahtjev za preracun.</summary>
    public string RecalculateAtUtc { get; set; } = "03:00";

    /// <summary>Najmanji broj zajednickih narudzbi da bi par jela dobio zapis u MenuItemPair (manje je sum).</summary>
    [System.ComponentModel.DataAnnotations.Range(1, 1000)]
    public int MinPairCount { get; set; } = 2;

    public int ProfileCacheMinutes { get; set; } = 10;
}
