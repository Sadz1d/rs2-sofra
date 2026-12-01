using Sofra.API.Options;

namespace Sofra.API.Recommender;

/// <summary>
/// "Često se naručuje uz": poredak parova po relevantnosti, ne samo po kosinusnoj jačini. Jačina je visoka i za rijetka jela sa
/// 2-3 zajedničke narudžbe, pa se množi faktorom podrške <c>PairCount / (PairCount + prior)</c> koji raste od 0 prema 1 kako
/// raste broj zajedničkih narudžbi: relevantnost = Strength · PairCount / (PairCount + prior).
/// </summary>
public static class PairRanker
{
    public static double Relevance(decimal strength, int pairCount, double supportPrior) =>
        pairCount <= 0 ? 0d : (double)strength * pairCount / (pairCount + supportPrior);

    /// <summary>Najrelevantniji parovi jela, bez jela koja nisu dostupna.</summary>
    public static List<(ModelPair Pair, double Relevance)> Top(
        IEnumerable<ModelPair> pairs, ISet<int> availableItemIds, RecommenderOptions options) =>
        pairs
            .Where(p => availableItemIds.Contains(p.OtherItemId))
            .Select(p => (Pair: p, Relevance: Relevance(p.Strength, p.PairCount, options.PairSupportPrior)))
            .OrderByDescending(x => x.Relevance)
            .ThenByDescending(x => x.Pair.PairCount)
            .Take(options.PairsPerItem)
            .ToList();
}
