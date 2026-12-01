using System.Text.Json;

namespace Sofra.API.Recommender;

/// <summary>Težine grupa osobina (kategorija, oznaka, cjenovni razred, period dana) iz konfiguracije.</summary>
public sealed record FeatureWeights(double Category, double Tag, double Price, double Period)
{
    public static FeatureWeights From(Sofra.API.Options.RecommenderOptions options) => new(
        options.FeatureWeightCategory, options.FeatureWeightTag, options.FeatureWeightPrice, options.FeatureWeightPeriod);

    public static FeatureWeights Default { get; } = From(new Sofra.API.Options.RecommenderOptions());
}

/// <summary>
/// Rijedak vektor osobina jela (i profila gosta) u zajedničkom prostoru: kategorija (one-hot), prehrambene oznake,
/// cjenovni razred (nisko/srednje/visoko) i period dana. Dimenzije su stringovi sa prefiksom grupe
/// ("c:3" kategorija, "t:2" oznaka, "p:1" cjenovni razred, "s:4" period dana), pa se kosinus može rastaviti po grupama
/// i objasniti šta je najviše doprinijelo sličnosti.
/// </summary>
public sealed class FeatureVector
{
    public const char CategoryGroup = 'c';
    public const char TagGroup = 't';
    public const char PriceGroup = 'p';
    public const char PeriodGroup = 's';

    private static readonly int[] PeriodBits = [1, 2, 4];

    private readonly Dictionary<string, double> _weights;

    private FeatureVector(Dictionary<string, double> weights)
    {
        _weights = weights;
    }

    public static FeatureVector Empty { get; } = new([]);

    public IReadOnlyDictionary<string, double> Weights => _weights;

    public bool IsEmpty => _weights.Count == 0;

    public static string CategoryKey(int categoryId) => $"{CategoryGroup}:{categoryId}";

    public static string TagKey(int tagId) => $"{TagGroup}:{tagId}";

    /// <summary>
    /// Vektor jela iz FeatureVectorJson koji upisuje Worker: <c>{categoryId, dietaryTagIds, priceTier, servingPeriods}</c>.
    /// Svaka postavljena osobina dobija težinu svoje grupe (<see cref="FeatureWeights"/>), pa se vektor normalizuje na
    /// jediničnu dužinu.
    /// </summary>
    public static FeatureVector FromJson(string json, FeatureWeights groupWeights)
    {
        using var document = JsonDocument.Parse(json);
        var root = document.RootElement;
        var weights = new Dictionary<string, double>
        {
            [CategoryKey(root.GetProperty("categoryId").GetInt32())] = groupWeights.Category,
            [$"{PriceGroup}:{root.GetProperty("priceTier").GetInt32()}"] = groupWeights.Price,
        };

        foreach (var tag in root.GetProperty("dietaryTagIds").EnumerateArray())
        {
            weights[TagKey(tag.GetInt32())] = groupWeights.Tag;
        }

        var periods = root.GetProperty("servingPeriods").GetInt32();
        foreach (var bit in PeriodBits.Where(bit => (periods & bit) != 0))
        {
            weights[$"{PeriodGroup}:{bit}"] = groupWeights.Period;
        }

        return FromWeights(weights);
    }

    /// <summary>Vektor iz zadatih težina, normalizovan na jediničnu dužinu (prazan ostaje prazan).</summary>
    public static FeatureVector FromWeights(Dictionary<string, double> weights)
    {
        var norm = Math.Sqrt(weights.Values.Sum(w => w * w));
        return norm <= 0 ? Empty : new FeatureVector(weights.ToDictionary(x => x.Key, x => x.Value / norm));
    }

    /// <summary>Kosinusna sličnost dva vektora jedinične dužine = skalarni proizvod; 0 ako je neki prazan.</summary>
    public double Cosine(FeatureVector other) => Dot(other, _ => true);

    /// <summary>Doprinos jedne grupe osobina kosinusu; zbir svih grupa je jednak <see cref="Cosine"/>.</summary>
    public double Contribution(FeatureVector other, char group) => Dot(other, key => key[0] == group);

    /// <summary>Doprinos jedne dimenzije (npr. jedne oznake) kosinusu.</summary>
    public double Contribution(FeatureVector other, string key) =>
        _weights.TryGetValue(key, out var mine) && other._weights.TryGetValue(key, out var theirs) ? mine * theirs : 0d;

    private double Dot(FeatureVector other, Func<string, bool> include)
    {
        var (small, large) = _weights.Count <= other._weights.Count ? (_weights, other._weights) : (other._weights, _weights);
        var sum = 0d;
        foreach (var (key, weight) in small)
        {
            if (include(key) && large.TryGetValue(key, out var counterpart))
            {
                sum += weight * counterpart;
            }
        }

        return sum;
    }
}
