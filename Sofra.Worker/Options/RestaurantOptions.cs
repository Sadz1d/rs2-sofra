using System.ComponentModel.DataAnnotations;

namespace Sofra.Worker.Options;

public sealed class RestaurantOptions
{
    public const string SectionName = "Restaurant";

    /// <summary>IANA identifikator vremenske zone restorana (npr. Europe/Sarajevo); vremena u porukama gostima su lokalna.</summary>
    [Required] public string TimeZone { get; set; } = string.Empty;
}
