using System.ComponentModel.DataAnnotations;

namespace Sofra.API.Options;

/// <summary>
/// Postavke sistema preporuke (env: Recommender__*). Težine score-a i signala su ovdje, ne u kodu - formule su opisane u
/// docs/recommender-dokumentacija.md i moraju ostati usklađene sa prijavom.
/// </summary>
public sealed class RecommenderOptions
{
    public const string SectionName = "Recommender";

    // --- Preračun (Worker) ---

    /// <summary>Vrijeme (UTC, HH:mm) kad se svake noći objavljuje zahtjev za preračun.</summary>
    public string RecalculateAtUtc { get; set; } = "03:00";

    /// <summary>Najmanji broj zajedničkih narudžbi da bi par jela dobio zapis u MenuItemPair (manje je šum).</summary>
    [Range(1, 1000)] public int MinPairCount { get; set; } = 2;

    // --- Score: score = Cosine·cos(profil, jelo) + Popularity·popularnost + Rating·ocjena ---

    [Range(0, 1)] public double WeightCosine { get; set; } = 0.60;
    [Range(0, 1)] public double WeightPopularity { get; set; } = 0.25;
    [Range(0, 1)] public double WeightRating { get; set; } = 0.15;

    // --- Težine grupa osobina u vektoru jela (pa i profila) ---
    // Svaka osobina je 0/1, a vektor se normalizuje na jediničnu dužinu. Bez težina bi zajednicke osobine (period dana, cjenovni
    // razred koje dijele gotovo sva jela) nadjačale kategoriju i oznake pa bi kosinus bio skoro isti za sva jela.

    [Range(0, 10)] public double FeatureWeightCategory { get; set; } = 1.0;
    [Range(0, 10)] public double FeatureWeightTag { get; set; } = 0.6;
    [Range(0, 10)] public double FeatureWeightPrice { get; set; } = 0.3;
    [Range(0, 10)] public double FeatureWeightPeriod { get; set; } = 0.2;

    // --- Težine signala u profilu ---

    [Range(0, 100)] public double SignalWeightOrder { get; set; } = 3.0;
    [Range(0, 100)] public double SignalWeightFavorite { get; set; } = 2.0;
    [Range(0, 100)] public double SignalWeightView { get; set; } = 0.5;

    /// <summary>Težina pretrage po pogođenoj kategoriji ili oznaci.</summary>
    [Range(0, 100)] public double SignalWeightSearch { get; set; } = 0.5;

    /// <summary>Ocjena recenzije koja ne mijenja profil; težina recenzije je (ocjena − ovo): 5★ = +2, 1★ = −2.</summary>
    [Range(1, 5)] public int ReviewNeutralRating { get; set; } = 3;

    /// <summary>Poluvrijeme signala u danima: signal star toliko dana utiče upola slabije (eksponencijalno opadanje).</summary>
    [Range(1, 3650)] public double SignalHalfLifeDays { get; set; } = 90;

    /// <summary>Profil se računa iz najnovijih toliko signala.</summary>
    [Range(1, 10000)] public int MaxProfileSignals { get; set; } = 200;

    // --- Hladni start, filteri, raznolikost ---

    /// <summary>Gost sa manje signala od ovoga dobija hladni start (popularnost i ocjena).</summary>
    [Range(1, 1000)] public int ColdStartMinSignals { get; set; } = 3;

    /// <summary>Jela naručena u posljednjih toliko sati se ne preporučuju ponovo.</summary>
    [Range(0, 720)] public int RecentOrderExclusionHours { get; set; } = 24;

    /// <summary>Najviše jela iz iste kategorije unutar jednog "prozora" preporuka.</summary>
    [Range(1, 100)] public int MaxPerCategory { get; set; } = 2;

    /// <summary>Veličina prozora preporuka u kojem važi <see cref="MaxPerCategory"/> (prva stranica sekcije "Preporučeno za vas").</summary>
    [Range(1, 100)] public int DiversityWindow { get; set; } = 6;

    /// <summary>Oznaka se navodi kao razlog samo ako je ima najviše ovaj udio jela (0-1); češća ne razlikuje jelo od ostalih.</summary>
    [Range(0, 1)] public double TagReasonMaxShare { get; set; } = 0.4;

    /// <summary>Najmanja sličnost (kosinus) jela sa ocijenjenim/omiljenim jelom da bi objašnjenje navelo to jelo.</summary>
    [Range(0, 1)] public double SimilarityThreshold { get; set; } = 0.6;

    // --- "Često se naručuje uz" ---

    /// <summary>Koliko jela se vraća uz jedno jelo.</summary>
    [Range(1, 20)] public int PairsPerItem { get; set; } = 3;

    /// <summary>
    /// Prior podrške para: relevantnost = Strength · PairCount / (PairCount + prior). Sama kosinusna jačina je visoka i za
    /// rijetka jela s 2-3 zajedničke narudžbe; ovo je smanjuje dok broj zajedničkih narudžbi ne naraste.
    /// </summary>
    [Range(0, 1000)] public double PairSupportPrior { get; set; } = 5;

    // --- Mjere uspješnosti ---

    /// <summary>Narudžba se računa kao "s preporučenim jelom" ako je jelo istom gostu prikazano kao preporuka najviše toliko dana prije narudžbe.</summary>
    [Range(1, 90)] public int AttributionWindowDays { get; set; } = 7;

    // --- Keširanje ---

    /// <summary>Koliko minuta se kešira rangirana lista preporuka po korisniku (briše se i ranije pri novoj interakciji, narudžbi, recenziji ili preračunu).</summary>
    [Range(1, 1440)] public int ProfileCacheMinutes { get; set; } = 10;

    /// <summary>Najduže koliko minuta se kešira model (vektori, statistika, parovi); preračun ga odbacuje odmah.</summary>
    [Range(1, 1440)] public int ModelCacheMinutes { get; set; } = 60;
}
