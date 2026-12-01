namespace Sofra.API.Entities;

public class News
{
    public int Id { get; set; }
    public string Title { get; set; } = string.Empty;
    public string Text { get; set; } = string.Empty;
    public string? ImageUrl { get; set; }
    public DateTime PublishAt { get; set; }
    public DateTime? ExpiresAt { get; set; }
    public bool IsPublished { get; set; }
    public int CreatedById { get; set; }
    public ApplicationUser CreatedBy { get; set; } = null!;
    public bool SendPush { get; set; }

    /// <summary>Kad je gostima poslana notifikacija o ovoj obavijesti; null dok nije. Sprecava ponovno slanje pri svakoj izmjeni.</summary>
    public DateTime? PushSentAt { get; set; }
}
