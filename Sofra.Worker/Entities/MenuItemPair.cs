namespace Sofra.Worker.Entities;

/// <summary>Mapira tabelu MenuItemPairs koju kreira API-jeva migracija; Worker je jedini koji je puni. Uvijek A &lt; B.</summary>
public class MenuItemPair
{
    public int Id { get; set; }
    public int MenuItemAId { get; set; }
    public int MenuItemBId { get; set; }
    public int PairCount { get; set; }
    public decimal Strength { get; set; }
    public DateTime ComputedAt { get; set; }
}
