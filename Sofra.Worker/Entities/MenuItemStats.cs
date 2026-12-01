namespace Sofra.Worker.Entities;

/// <summary>Mapira tabelu MenuItemStats koju kreira API-jeva migracija; Worker je jedini koji je puni.</summary>
public class MenuItemStats
{
    public int Id { get; set; }
    public int MenuItemId { get; set; }
    public int OrdersTotal { get; set; }
    public int OrdersLast30Days { get; set; }
    public int OrdersLast7Days { get; set; }
    public int ViewCount { get; set; }
    public int FavoriteCount { get; set; }
    public decimal? AvgRating { get; set; }
    public decimal PopularityScore { get; set; }
    public decimal AvgRatingNormalized { get; set; }
    public string FeatureVectorJson { get; set; } = string.Empty;
    public DateTime ComputedAt { get; set; }
}
