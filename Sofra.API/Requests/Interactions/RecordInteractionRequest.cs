using Sofra.API.Enums;

namespace Sofra.API.Requests.Interactions;

/// <summary>
/// Jedna interakcija gosta sa menijem. Korisnik se uzima iz tokena, nikad iz zahtjeva; od podataka se bilježi samo
/// tip, jelo ili tekst pretrage (zavisno od tipa) i vrijeme prijema.
/// </summary>
public class RecordInteractionRequest
{
    public InteractionType Type { get; set; }

    /// <summary>Obavezno za View, Favorite, RecommendationShown i RecommendationClicked; zabranjeno za Search.</summary>
    public int? MenuItemId { get; set; }

    /// <summary>Obavezno (2-100 znakova) samo za Search.</summary>
    public string? SearchTerm { get; set; }
}
