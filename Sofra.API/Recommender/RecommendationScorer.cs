using Sofra.API.Options;

namespace Sofra.API.Recommender;

/// <summary>
/// Ocjena jednog jela i njeni dijelovi. <see cref="CosineCategory"/>, <see cref="CosineTag"/> i <see cref="CosineOther"/>
/// (cijena i period dana) zajedno daju kosinus; ponderisani doprinosi score-u su u <see cref="Contributions"/>.
/// </summary>
public sealed record ScoredItem(
    ModelItem Item,
    double Score,
    double Cosine,
    double CosineCategory,
    double CosineTag,
    double CosineOther,
    bool IsColdStart)
{
    /// <summary>Doprinosi score-u: kosinus po grupama (već ponderisan), popularnost i ocjena.</summary>
    public required ScoreContributions Contributions { get; init; }
}

public sealed record ScoreContributions(double Category, double Tag, double Other, double Popularity, double Rating);

public static class RecommendationScorer
{
    /// <summary>
    /// <c>score = 0,60 · cos(profil, jelo) + 0,25 · popularnost + 0,15 · ocjena</c> (težine iz konfiguracije).
    /// Hladni start nema profil, pa je score ponderisani prosjek samo popularnosti i ocjene: isti odnos težina, skaliran da
    /// zbir bude 1.
    /// </summary>
    public static ScoredItem Score(UserProfile? profile, ModelItem item, RecommenderOptions options)
    {
        var popularity = (double)item.Popularity;
        var rating = (double)item.AvgRatingNormalized;

        if (profile is null || profile.IsColdStart(options))
        {
            var total = options.WeightPopularity + options.WeightRating;
            var popularityPart = total <= 0 ? 0 : options.WeightPopularity / total * popularity;
            var ratingPart = total <= 0 ? 0 : options.WeightRating / total * rating;

            return new ScoredItem(item, popularityPart + ratingPart, 0, 0, 0, 0, IsColdStart: true)
            {
                Contributions = new ScoreContributions(0, 0, 0, popularityPart, ratingPart),
            };
        }

        var category = profile.Vector.Contribution(item.Vector, FeatureVector.CategoryGroup);
        var tag = profile.Vector.Contribution(item.Vector, FeatureVector.TagGroup);
        var other = profile.Vector.Contribution(item.Vector, FeatureVector.PriceGroup)
                    + profile.Vector.Contribution(item.Vector, FeatureVector.PeriodGroup);
        var cosine = category + tag + other;

        var contributions = new ScoreContributions(
            options.WeightCosine * category,
            options.WeightCosine * tag,
            options.WeightCosine * other,
            options.WeightPopularity * popularity,
            options.WeightRating * rating);

        var score = contributions.Category + contributions.Tag + contributions.Other + contributions.Popularity + contributions.Rating;
        return new ScoredItem(item, score, cosine, category, tag, other, IsColdStart: false) { Contributions = contributions };
    }
}
