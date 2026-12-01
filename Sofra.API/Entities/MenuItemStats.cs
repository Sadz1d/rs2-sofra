namespace Sofra.API.Entities;

public class MenuItemStats
{
    public int Id { get; set; }
    public int MenuItemId { get; set; }
    public MenuItem MenuItem { get; set; } = null!;

    /// <summary>Broj narudzbi (bez otkazanih) koje sadrze jelo - ukupno i u zadnjih 30 dana.</summary>
    public int OrdersTotal { get; set; }
    public int OrdersLast30Days { get; set; }

    /// <summary>Isto, zadnjih 7 dana - za "Popularno ove sedmice".</summary>
    public int OrdersLast7Days { get; set; }

    /// <summary>Broj otvaranja detalja jela (UserInteraction tipa View).</summary>
    public int ViewCount { get; set; }

    /// <summary>Broj gostiju koji trenutno imaju jelo u omiljenima.</summary>
    public int FavoriteCount { get; set; }

    /// <summary>Prosjecna ocjena recenzija (1-5); null dok jelo nema recenzija.</summary>
    public decimal? AvgRating { get; set; }

    /// <summary>Popularnost 0-1: OrdersLast30Days, min-max normalizovan (vidi docs/recommender-dokumentacija.md).</summary>
    public decimal PopularityScore { get; set; }

    /// <summary>(AvgRating - 1) / 4, 0 kad jelo nema recenzija.</summary>
    public decimal AvgRatingNormalized { get; set; }
    public string FeatureVectorJson { get; set; } = string.Empty;
    public DateTime ComputedAt { get; set; }
}
