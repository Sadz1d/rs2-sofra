namespace Sofra.API.Enums;

/// <summary>Zašto je jelo preporučeno - izvedeno iz najvećeg doprinosa score-u; uz tekst objašnjenja ide klijentu kao ključ.</summary>
public enum RecommendationReason
{
    /// <summary>Gost nema dovoljno signala: rangirano po popularnosti i ocjeni.</summary>
    ColdStart,

    /// <summary>Slično jelu koje je gost ocijenio sa 4 ili 5.</summary>
    SimilarRated,

    /// <summary>Slično omiljenim jelima.</summary>
    Favorites,

    /// <summary>Gost često naručuje jela iz kategorije jela.</summary>
    Category,

    /// <summary>Odgovara prehrambenim oznakama koje gost bira.</summary>
    Tag,

    /// <summary>Slično jelima koja je gost naručivao (cijena, period dana).</summary>
    Similar,

    Popular,
    TopRated,
}
