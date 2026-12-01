namespace Sofra.API.DTOs.Statistics;

/// <summary>Učinak konobara u periodu: broj narudžbi i promet (s PDV-om) te prosječna ocjena usluge iz recenzija (null bez ocjena).</summary>
public record WaiterStatItem(int WaiterId, string WaiterName, int OrderCount, decimal Revenue, decimal? AverageRating, int ReviewCount);
