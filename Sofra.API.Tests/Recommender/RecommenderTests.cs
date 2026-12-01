using Sofra.API.Enums;
using Sofra.API.Options;
using Sofra.API.Recommender;
using Sofra.Worker.Services;

namespace Sofra.API.Tests.Recommender;

public class RecommenderTests
{
    private static readonly DateTime Now = new(2026, 12, 1, 12, 0, 0, DateTimeKind.Utc);
    private static readonly RecommenderOptions Options = new();

    private static ModelItem Item(
        int id, string name, int category, int[]? tags = null, int tier = 1, int periods = 6,
        decimal popularity = 0, decimal rating = 0, decimal? avg = null, string? categoryName = null)
    {
        var group = FeatureWeights.Default;
        var weights = new Dictionary<string, double>
        {
            [FeatureVector.CategoryKey(category)] = group.Category,
            [$"p:{tier}"] = group.Price,
        };
        foreach (var tag in tags ?? [])
        {
            weights[FeatureVector.TagKey(tag)] = group.Tag;
        }

        foreach (var bit in new[] { 1, 2, 4 }.Where(bit => (periods & bit) != 0))
        {
            weights[$"s:{bit}"] = group.Period;
        }

        return new ModelItem(
            id, name, category, categoryName ?? $"Kategorija {category}", FeatureVector.FromWeights(weights),
            tags ?? [], popularity, rating, avg, 0, 0);
    }

    private static RecommendationModel Model(params ModelItem[] items) => new()
    {
        Items = items.ToDictionary(x => x.Id),
        TagNames = new Dictionary<int, string> { [1] = "Vegetarijansko", [2] = "Ljuto" },
        CategoryNames = items.GroupBy(x => x.CategoryId).ToDictionary(g => g.Key, g => g.First().CategoryName),
        PairsByItem = new Dictionary<int, IReadOnlyList<ModelPair>>(),
    };

    private static UserSignal Order(int itemId, int daysAgo = 1) => new(SignalKind.Order, Now.AddDays(-daysAgo), itemId, null, null);

    [Fact]
    public void FeatureVectorIsUnitLengthAndGroupContributionsSumToCosine()
    {
        var a = Item(1, "A", 1, [1], tier: 2).Vector;
        var b = Item(2, "B", 1, [1, 2], tier: 0).Vector;

        Assert.Equal(1d, Math.Sqrt(a.Weights.Values.Sum(w => w * w)), 9);
        Assert.Equal(1d, a.Cosine(a), 9);

        var byGroup = new[] { 'c', 't', 'p', 's' }.Sum(group => a.Contribution(b, group));
        Assert.Equal(a.Cosine(b), byGroup, 9);
    }

    [Fact]
    public void FeatureVectorParsesWorkerJson()
    {
        var vector = FeatureVector.FromJson("""{"categoryId":3,"dietaryTagIds":[1,2],"priceTier":2,"servingPeriods":6}""", FeatureWeights.Default);

        Assert.Equal(
            new[] { "c:3", "p:2", "s:2", "s:4", "t:1", "t:2" },
            vector.Weights.Keys.Order().ToArray());
    }

    [Fact]
    public void SignalOlderThanHalfLifeCountsHalf()
    {
        Assert.Equal(1d, ProfileBuilder.TimeDecay(TimeSpan.Zero, 90), 9);
        Assert.Equal(0.5d, ProfileBuilder.TimeDecay(TimeSpan.FromDays(90), 90), 9);
        Assert.Equal(0.25d, ProfileBuilder.TimeDecay(TimeSpan.FromDays(180), 90), 9);
        Assert.Equal(0.5d, ProfileBuilder.TimeDecay(TimeSpan.FromDays(30), 30), 9);
    }

    [Fact]
    public void SignalWeightsFollowOrderFavoriteViewSearchAndReviewRating()
    {
        double Weight(SignalKind kind, int? rating = null) => ProfileBuilder.SignalWeight(new UserSignal(kind, Now, 1, rating, null), Options);

        Assert.True(Weight(SignalKind.Order) > Weight(SignalKind.Favorite));
        Assert.True(Weight(SignalKind.Favorite) > Weight(SignalKind.View));
        Assert.Equal(3d, Weight(SignalKind.Order));
        Assert.Equal(2d, Weight(SignalKind.Favorite));
        Assert.Equal(0.5d, Weight(SignalKind.View));
        Assert.Equal(2d, Weight(SignalKind.Review, 5));
        Assert.Equal(-2d, Weight(SignalKind.Review, 1));
        Assert.Equal(0d, Weight(SignalKind.Review, 3));
    }

    [Fact]
    public void ProfileFavorsCategoryOfOrderedItemsAndNewerSignalsOutweighOlderOnes()
    {
        var grill = Item(1, "Ćevapi", 1);
        var dessert = Item(2, "Torta", 2);
        var model = Model(grill, dessert, Item(3, "Pljeskavica", 1), Item(4, "Baklava", 2));

        // 3 narudzbe roštilja davno, 3 narudzbe deserta nedavno -> profil je bliži desertima.
        var signals = new[] { Order(1, 200), Order(1, 210), Order(1, 220), Order(2, 1), Order(2, 2), Order(2, 3) };
        var profile = ProfileBuilder.Build(signals, model, Options, Now);

        Assert.Equal(6, profile.SignalCount);
        Assert.True(profile.Vector.Cosine(dessert.Vector) > profile.Vector.Cosine(grill.Vector));
    }

    [Fact]
    public void LowReviewPushesProfileAwayFromSimilarItems()
    {
        // Razlicite osobine (cijena, period) da kategorija bude jedina zajednicka dimenzija.
        var model = Model(Item(1, "A", 1, tier: 0, periods: 1), Item(2, "B", 2, tier: 2, periods: 4), Item(3, "C", 1, tier: 0, periods: 1));
        var signals = new[]
        {
            Order(2),
            new UserSignal(SignalKind.Review, Now.AddDays(-1), 1, 1, null),
            new UserSignal(SignalKind.Review, Now.AddDays(-2), 2, 5, null),
        };

        var profile = ProfileBuilder.Build(signals, model, Options, Now);

        Assert.True(profile.Vector.Cosine(model.Items[3].Vector) < 0, "jelo slicno loše ocijenjenom ima negativnu slicnost");
    }

    [Fact]
    public void ProfileIsBuiltFromAtMostNewestSignals()
    {
        var model = Model(Item(1, "A", 1, tier: 0, periods: 1), Item(2, "B", 2, tier: 2, periods: 4));
        var options = new RecommenderOptions { MaxProfileSignals = 3 };
        var signals = new[] { Order(2, 1), Order(2, 2), Order(2, 3), Order(1, 50), Order(1, 60) };

        var profile = ProfileBuilder.Build(signals, model, options, Now);

        Assert.Equal(3, profile.SignalCount);
        Assert.Equal(0d, profile.Vector.Cosine(model.Items[1].Vector), 9);
    }

    [Fact]
    public void SearchTermMapsToCategoriesAndTagsIgnoringDiacritics()
    {
        var model = Model(Item(1, "Ćevapi u somunu", 1, categoryName: "Roštilj"), Item(2, "Torta", 2, categoryName: "Deserti"));

        Assert.Equal(["c:1"], ProfileBuilder.MapSearchTerm("rostilj", model));
        Assert.Equal(["c:1"], ProfileBuilder.MapSearchTerm("  CEVAPI ", model));
        Assert.Equal(["t:1"], ProfileBuilder.MapSearchTerm("vegetarijansko", model));
        Assert.Empty(ProfileBuilder.MapSearchTerm("x", model));
    }

    [Fact]
    public void ScoreIsWeightedSumFromConfiguration()
    {
        var model = Model(Item(1, "A", 1), Item(2, "B", 1, popularity: 0.5m, rating: 0.75m, avg: 4m));
        var profile = ProfileBuilder.Build([Order(1), Order(1), Order(1)], model, Options, Now);
        var target = model.Items[2];

        var scored = RecommendationScorer.Score(profile, target, Options);

        var cosine = profile.Vector.Cosine(target.Vector);
        Assert.Equal(0.60 * cosine + 0.25 * 0.5 + 0.15 * 0.75, scored.Score, 9);
        Assert.False(scored.IsColdStart);

        var custom = new RecommenderOptions { WeightCosine = 0.2, WeightPopularity = 0.5, WeightRating = 0.3 };
        Assert.Equal(0.2 * cosine + 0.5 * 0.5 + 0.3 * 0.75, RecommendationScorer.Score(profile, target, custom).Score, 9);
    }

    [Fact]
    public void ColdStartRanksByPopularityAndRatingOnlyAndSaysSo()
    {
        var popular = Item(1, "Popularno", 1, popularity: 1m, rating: 0.5m);
        var rated = Item(2, "Ocijenjeno", 2, popularity: 0m, rating: 1m);
        var model = Model(popular, rated);
        var profile = ProfileBuilder.Build([Order(1)], model, Options, Now); // jedan signal < 3

        Assert.True(profile.IsColdStart(Options));

        var scored = RecommendationScorer.Score(profile, popular, Options);
        Assert.True(scored.IsColdStart);
        Assert.Equal((0.25 * 1 + 0.15 * 0.5) / 0.40, scored.Score, 9);

        var reason = ReasonBuilder.Build(scored, profile, model, Options);
        Assert.Equal(RecommendationReason.ColdStart, reason.Type);
        Assert.Equal("Popularno kod gostiju", reason.Text);
    }

    [Fact]
    public void DiversityLimitsCategoriesInEveryWindowButNeverShortensTheList()
    {
        ScoredItem Scored(int id, int category, double score) => new(Item(id, $"J{id}", category), score, 0, 0, 0, 0, false)
        {
            Contributions = new ScoreContributions(0, 0, 0, 0, 0),
        };

        // 8 jela iz kategorije 1 (najbolja), po jedno iz kategorija 2..4.
        var sorted = Enumerable.Range(1, 8).Select(i => Scored(i, 1, 10 - i * 0.1))
            .Concat([Scored(20, 2, 1), Scored(21, 3, 0.9), Scored(22, 4, 0.8)])
            .OrderByDescending(x => x.Score)
            .ToList();

        var ranked = DiversityRanker.Rank(sorted, maxPerCategory: 2, window: 6);

        Assert.Equal(sorted.Count, ranked.Count);
        var firstWindow = ranked.Take(6);
        // Samo 4 kategorije: 2 + po jedno iz ostalih = 5, a prozor od 6 se dopunjava jos jednim (a ne ostaje kratak).
        Assert.Equal(3, firstWindow.Count(x => x.Item.CategoryId == 1));
        Assert.All([2, 3, 4], category => Assert.Contains(ranked.Take(6), x => x.Item.CategoryId == category));
        Assert.Equal(sorted.Select(x => x.Item.Id).Order(), ranked.Select(x => x.Item.Id).Order());
    }

    [Fact]
    public void ReasonIsDerivedFromStrongestContribution()
    {
        var ordered = Item(1, "Ćevapi", 1, categoryName: "Roštilj");
        var grilled = Item(2, "Pljeskavica", 1, categoryName: "Roštilj");
        var model = Model(ordered, grilled);
        var profile = ProfileBuilder.Build([Order(1), Order(1), Order(1)], model, Options, Now);

        var category = ReasonBuilder.Build(RecommendationScorer.Score(profile, grilled, Options), profile, model, Options);
        Assert.Equal(RecommendationReason.Category, category.Type);
        Assert.Equal("Jer često naručujete jela iz kategorije Roštilj", category.Text);

        var popular = Item(3, "Hit", 2, popularity: 1m, rating: 0.1m);
        var m2 = Model(ordered, popular);
        var p2 = ProfileBuilder.Build([Order(1), Order(1), Order(1)], m2, Options, Now);
        Assert.Equal(RecommendationReason.Popular, ReasonBuilder.Build(RecommendationScorer.Score(p2, popular, Options), p2, m2, Options).Type);

        var rated = Item(4, "Top", 2, popularity: 0m, rating: 1m, avg: 5m);
        var m3 = Model(ordered, rated);
        var p3 = ProfileBuilder.Build([Order(1), Order(1), Order(1)], m3, Options, Now);
        var top = ReasonBuilder.Build(RecommendationScorer.Score(p3, rated, Options), p3, m3, Options);
        Assert.Equal(RecommendationReason.TopRated, top.Type);
        Assert.Contains("5,0 ★", top.Text);
    }

    [Fact]
    public void ReasonNamesSimilarItemTheGuestRatedHigh()
    {
        var rated = Item(1, "Ćevapi", 1, categoryName: "Roštilj");
        var candidate = Item(2, "Pljeskavica", 1, categoryName: "Roštilj");
        var model = Model(rated, candidate);
        var signals = new[]
        {
            new UserSignal(SignalKind.Review, Now.AddDays(-1), 1, 5, null),
            Order(1), Order(1),
        };
        var profile = ProfileBuilder.Build(signals, model, Options, Now);

        var reason = ReasonBuilder.Build(RecommendationScorer.Score(profile, candidate, Options), profile, model, Options);

        Assert.Equal(RecommendationReason.SimilarRated, reason.Type);
        Assert.Equal("Slično jelu Ćevapi koje ste ocijenili sa 5★", reason.Text);
    }

    [Fact]
    public void PairRelevanceDownweightsRarePairsAndRanksByRelevance()
    {
        // Kosinus visok za rijedak par (2 narudzbe), manji za cest par (22 narudzbe).
        var rare = PairRanker.Relevance(0.77m, 2, 5);
        var frequent = PairRanker.Relevance(0.59m, 22, 5);
        Assert.True(frequent > rare);

        var pairs = new[] { new ModelPair(10, 2, 0.77m), new ModelPair(11, 22, 0.59m), new ModelPair(12, 9, 0.50m), new ModelPair(13, 30, 0.40m) };
        var top = PairRanker.Top(pairs, new HashSet<int> { 10, 11, 12 }, new RecommenderOptions { PairsPerItem = 2 });

        Assert.Equal([11, 12], top.Select(x => x.Pair.OtherItemId));
    }

    [Fact]
    public void WorkerPopularityIsMinMaxOfLastThirtyDaysAndTiersFollowTerciles()
    {
        Assert.Equal(0m, RecommenderCalculator.Popularity(0, 0, 15));
        Assert.Equal(1m, RecommenderCalculator.Popularity(15, 0, 15));
        Assert.Equal(0.4m, RecommenderCalculator.Popularity(6, 0, 15));
        Assert.Equal(0m, RecommenderCalculator.Popularity(3, 3, 3));

        var (lower, upper) = RecommenderCalculator.PriceTerciles([2m, 3m, 4m, 6m, 8m, 9m, 12m, 14m, 16m]);
        Assert.Equal([0, 1, 2], new[] { 3m, 8m, 16m }.Select(p => RecommenderCalculator.PriceTier(p, lower, upper)));
    }
}
