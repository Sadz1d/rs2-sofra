using System.ComponentModel.DataAnnotations;

namespace Sofra.Worker.Options;

public sealed class RecommenderOptions
{
    public const string SectionName = "Recommender";

    /// <summary>Najmanji broj zajedničkih narudžbi da bi par jela dobio zapis u MenuItemPair (manje je šum).</summary>
    [Range(1, 1000)] public int MinPairCount { get; set; } = 2;
}
