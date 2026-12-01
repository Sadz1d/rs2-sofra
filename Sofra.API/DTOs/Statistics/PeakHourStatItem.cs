namespace Sofra.API.DTOs.Statistics;

/// <summary>Broj narudžbi i promet u jednom satu dana (Hour je lokalno vrijeme restorana, 0-23).</summary>
public record PeakHourStatItem(int Hour, int OrderCount, decimal Revenue);
