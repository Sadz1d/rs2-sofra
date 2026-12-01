using System.ComponentModel.DataAnnotations;

namespace Sofra.API.Options;

public sealed class OrderOptions
{
    public const string SectionName = "Order";

    [Range(0, 100)] public decimal TaxRatePercent { get; set; } = 17;

    /// <summary>Procjena vremena pripreme (minute) dok nema dovoljno završenih narudžbi za prosjek.</summary>
    [Range(1, 240)] public int DefaultPreparationMinutes { get; set; } = 20;

    /// <summary>Prosječno vrijeme pripreme računa se iz narudžbi spremnih u zadnjih toliko dana.</summary>
    [Range(1, 365)] public int PreparationAverageDays { get; set; } = 30;
}
