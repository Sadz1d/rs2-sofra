using System.Globalization;
using Sofra.API.Enums;
using Sofra.API.Options;

namespace Sofra.API.Recommender;

public sealed record Reason(RecommendationReason Type, string Text);

/// <summary>
/// Objašnjenje preporuke izvedeno iz najvećeg doprinosa score-u (kategorija, oznaka, popularnost ili ocjena; cijena i period
/// dana su "slično naručivanom"). Kad dominira kosinus, pokušava se konkretnije: jelo koje je gost ocijenio sa 4-5★ ili omiljeno
/// jelo dovoljno slično preporučenom, inače kategorija ili oznaka. Hladni start je uvijek izričito označen.
/// </summary>
public static class ReasonBuilder
{
    private static readonly CultureInfo Bosnian = new("bs-Latn-BA");

    public const string ColdStartText = "Popularno kod gostiju";

    public static Reason Build(ScoredItem scored, UserProfile? profile, RecommendationModel model, RecommenderOptions options)
    {
        if (scored.IsColdStart || profile is null)
        {
            return new Reason(RecommendationReason.ColdStart, ColdStartText);
        }

        // Cijena i period dana su dio kosinusa, ali nisu razlog koji se gostu moze lijepo reci - razlog se bira medju kategorijom,
        // oznakom, popularnoscu i ocjenom; "slicno naruceno" ostaje samo kad nista od toga ne doprinosi.
        var c = scored.Contributions;
        var specificTag = SpecificTag(scored, profile, model, options);
        var strongest = new[]
        {
            (Part: "category", Value: c.Category),
            (Part: "tag", Value: specificTag is null ? 0d : c.Tag),
            (Part: "popularity", Value: c.Popularity),
            (Part: "rating", Value: c.Rating),
        }.MaxBy(x => x.Value);

        if (strongest.Value <= 0)
        {
            return c.Other > 0
                ? new Reason(RecommendationReason.Similar, "Jer ste naručivali slična jela")
                : new Reason(RecommendationReason.Popular, "Popularno kod gostiju");
        }

        return strongest.Part switch
        {
            "category" => CategoryReason(scored, profile, model, options),
            "tag" => TagReason(specificTag!.Value, model),
            "rating" => new Reason(
                RecommendationReason.TopRated,
                $"Visoko ocijenjeno – gosti ga ocjenjuju s {Format(scored.Item.AvgRating)} ★"),
            _ => new Reason(RecommendationReason.Popular, "Popularno kod gostiju"),
        };
    }

    private static Reason CategoryReason(ScoredItem scored, UserProfile profile, RecommendationModel model, RecommenderOptions options)
    {
        var rated = MostSimilar(scored.Item, profile, model, x => x.Kind == SignalKind.Review && x.Rating >= 4);
        if (rated is { Similarity: var ratedSimilarity, Reference: var reference, Item: var ratedItem } && ratedSimilarity >= options.SimilarityThreshold)
        {
            return new Reason(RecommendationReason.SimilarRated, $"Slično jelu {ratedItem.Name} koje ste ocijenili sa {reference.Rating}★");
        }

        var favorite = MostSimilar(scored.Item, profile, model, x => x.Kind == SignalKind.Favorite);
        if (favorite is { Similarity: var favoriteSimilarity } && favoriteSimilarity >= options.SimilarityThreshold)
        {
            return new Reason(RecommendationReason.Favorites, "Slično vašim omiljenim jelima");
        }

        return new Reason(RecommendationReason.Category, $"Jer često naručujete jela iz kategorije {scored.Item.CategoryName}");
    }

    /// <summary>Oznaka jela koja najviše doprinosi kosinusu, ali samo ona koja nije na većini jela; inače null.</summary>
    private static int? SpecificTag(ScoredItem scored, UserProfile profile, RecommendationModel model, RecommenderOptions options)
    {
        var best = scored.Item.TagIds
            .Where(id => model.TagNames.ContainsKey(id) && model.TagShares.GetValueOrDefault(id) <= options.TagReasonMaxShare)
            .Select(id => (Id: id, Value: profile.Vector.Contribution(scored.Item.Vector, FeatureVector.TagKey(id))))
            .Where(x => x.Value > 0)
            .OrderByDescending(x => x.Value)
            .FirstOrDefault();

        return best == default ? null : best.Id;
    }

    private static Reason TagReason(int tagId, RecommendationModel model) =>
        new(RecommendationReason.Tag, $"Odgovara vašim oznakama: {model.TagNames[tagId].ToLowerInvariant()}");

    private static (double Similarity, ReferenceItem Reference, ModelItem Item)? MostSimilar(
        ModelItem candidate, UserProfile profile, RecommendationModel model, Func<ReferenceItem, bool> filter)
    {
        (double Similarity, ReferenceItem Reference, ModelItem Item)? best = null;

        foreach (var reference in profile.References.Where(filter))
        {
            if (reference.ItemId == candidate.Id || !model.Items.TryGetValue(reference.ItemId, out var item))
            {
                continue;
            }

            var similarity = candidate.Vector.Cosine(item.Vector);
            if (best is null || similarity > best.Value.Similarity)
            {
                best = (similarity, reference, item);
            }
        }

        return best;
    }

    private static string Format(decimal? rating) => rating is null ? "–" : rating.Value.ToString("0.0", Bosnian);
}
