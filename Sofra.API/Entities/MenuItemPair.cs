namespace Sofra.API.Entities;

public class MenuItemPair
{
    public int Id { get; set; }
    public int MenuItemAId { get; set; }
    public MenuItem MenuItemA { get; set; } = null!;
    public int MenuItemBId { get; set; }
    public MenuItem MenuItemB { get; set; } = null!;

    /// <summary>U koliko narudzbi (bez otkazanih) se oba jela pojavljuju zajedno.</summary>
    public int PairCount { get; set; }

    /// <summary>Normalizovana jacina veze 0-1: PairCount / sqrt(narudzbe(A) * narudzbe(B)) (kosinusna mjera).</summary>
    public decimal Strength { get; set; }
    public DateTime ComputedAt { get; set; }
}
