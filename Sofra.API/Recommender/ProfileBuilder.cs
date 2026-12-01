using System.Globalization;
using System.Text;
using Sofra.API.Options;

namespace Sofra.API.Recommender;

/// <summary>
/// Profil gosta: težinski zbir vektora jela s kojima je imao interakciju, normalizovan na jediničnu dužinu (ista dužina kao
/// vektori jela, pa je kosinus običan skalarni proizvod). Težina signala = težina tipa signala × vremenski faktor
/// 0,5^(starost / poluvrijeme): stariji signali utiču eksponencijalno slabije. Recenzija ima težinu (ocjena − 3), pa niska
/// ocjena smanjuje sklonost ka sličnim jelima. Pretraga se preslikava na kategorije i oznake čije ime sadrži pojam (ili čija
/// jela imaju taj pojam u nazivu), uz težinu pretrage po pogođenoj dimenziji.
/// </summary>
public static class ProfileBuilder
{
    public static UserProfile Build(IEnumerable<UserSignal> signals, RecommendationModel model, RecommenderOptions options, DateTime nowUtc)
    {
        var groupWeights = FeatureWeights.From(options);
        var recent = signals
            .OrderByDescending(x => x.At)
            .Take(options.MaxProfileSignals)
            .ToList();

        var weights = new Dictionary<string, double>();
        var references = new List<ReferenceItem>();
        var counted = 0;

        foreach (var signal in recent)
        {
            var decay = TimeDecay(nowUtc - signal.At, options.SignalHalfLifeDays);

            if (signal.Kind == SignalKind.Search)
            {
                var keys = MapSearchTerm(signal.SearchTerm, model);
                if (keys.Count == 0)
                {
                    continue;
                }

                counted++;
                // Pretraga kategorije ili oznake je kao pregled jela s tom osobinom: dimenzija dobija i težinu svoje grupe.
                foreach (var key in keys)
                {
                    var groupWeight = key[0] == FeatureVector.CategoryGroup ? groupWeights.Category : groupWeights.Tag;
                    weights[key] = weights.GetValueOrDefault(key) + options.SignalWeightSearch * decay * groupWeight;
                }

                continue;
            }

            if (signal.MenuItemId is not { } itemId || !model.Items.TryGetValue(itemId, out var item))
            {
                continue; // jelo koje vise ne postoji u modelu ne utice na profil
            }

            var weight = SignalWeight(signal, options) * decay;
            counted++;
            references.Add(new ReferenceItem(itemId, signal.Kind, signal.Rating));

            foreach (var (key, value) in item.Vector.Weights)
            {
                weights[key] = weights.GetValueOrDefault(key) + weight * value;
            }
        }

        return new UserProfile { Vector = FeatureVector.FromWeights(weights), SignalCount = counted, References = references };
    }

    /// <summary>0,5^(starost / poluvrijeme): signal star jedno poluvrijeme vrijedi upola, dva poluvremena četvrtinu.</summary>
    public static double TimeDecay(TimeSpan age, double halfLifeDays) =>
        age <= TimeSpan.Zero ? 1d : Math.Pow(0.5, age.TotalDays / halfLifeDays);

    public static double SignalWeight(UserSignal signal, RecommenderOptions options) => signal.Kind switch
    {
        SignalKind.Order => options.SignalWeightOrder,
        SignalKind.Favorite => options.SignalWeightFavorite,
        SignalKind.View => options.SignalWeightView,
        SignalKind.Review => (signal.Rating ?? options.ReviewNeutralRating) - options.ReviewNeutralRating,
        _ => 0d,
    };

    /// <summary>Dimenzije pogođene pojmom pretrage: kategorije i oznake sa tim pojmom u imenu, te kategorije jela sa pojmom u nazivu.</summary>
    public static IReadOnlyCollection<string> MapSearchTerm(string? term, RecommendationModel model)
    {
        var normalized = Normalize(term);
        if (normalized.Length < 2)
        {
            return [];
        }

        var keys = new HashSet<string>();

        foreach (var (id, name) in model.CategoryNames)
        {
            if (Normalize(name).Contains(normalized))
            {
                keys.Add(FeatureVector.CategoryKey(id));
            }
        }

        foreach (var (id, name) in model.TagNames)
        {
            if (Normalize(name).Contains(normalized))
            {
                keys.Add(FeatureVector.TagKey(id));
            }
        }

        foreach (var item in model.Items.Values.Where(x => Normalize(x.Name).Contains(normalized)))
        {
            keys.Add(FeatureVector.CategoryKey(item.CategoryId));
        }

        return keys;
    }

    /// <summary>Mala slova bez dijakritika (ć → c, đ → d), da pretraga "cevapi" pogodi "Ćevapi".</summary>
    public static string Normalize(string? value)
    {
        if (string.IsNullOrWhiteSpace(value))
        {
            return string.Empty;
        }

        var decomposed = value.Trim().ToLowerInvariant().Replace('đ', 'd').Normalize(NormalizationForm.FormD);
        var builder = new StringBuilder(decomposed.Length);
        foreach (var character in decomposed.Where(c => CharUnicodeInfo.GetUnicodeCategory(c) != UnicodeCategory.NonSpacingMark))
        {
            builder.Append(character);
        }

        return builder.ToString();
    }
}
