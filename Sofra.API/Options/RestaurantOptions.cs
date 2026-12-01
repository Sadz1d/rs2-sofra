using System.ComponentModel.DataAnnotations;

namespace Sofra.API.Options;

public sealed class RestaurantOptions
{
    public const string SectionName = "Restaurant";

    [Required] public string Name { get; set; } = string.Empty;

    /// <summary>Radno vrijeme je izrazeno u lokalnom vremenu restorana ([TimeZone]), ne u UTC-u.</summary>
    [Required] public TimeSpan OpenTime { get; set; }
    [Required] public TimeSpan CloseTime { get; set; }

    /// <summary>IANA identifikator vremenske zone restorana (npr. Europe/Sarajevo); provjerava se pri startu.</summary>
    [Required] public string TimeZone { get; set; } = string.Empty;
}
