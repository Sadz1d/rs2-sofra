namespace Sofra.API.Recommender;

/// <summary>
/// Raznolikost: lista se slaže u uzastopne "prozore" od <c>window</c> jela, a u jednom prozoru nijedna kategorija nema više od
/// <c>maxPerCategory</c> jela (prijava: najviše dva od šest). Jela koja ne stanu u prozor ostaju za sljedeći, redom po score-u.
/// Ako je kategorija toliko dominantna da prozor ne može biti popunjen bez prekoračenja, prozor se dopunjava najboljim
/// preostalim jelima - bolje je vratiti manje raznoliku listu nego kraću.
/// </summary>
public static class DiversityRanker
{
    public static List<ScoredItem> Rank(IReadOnlyList<ScoredItem> sortedByScore, int maxPerCategory, int window)
    {
        var remaining = sortedByScore.ToList();
        var result = new List<ScoredItem>(sortedByScore.Count);

        while (remaining.Count > 0)
        {
            var block = new List<ScoredItem>(window);
            var perCategory = new Dictionary<int, int>();

            foreach (var candidate in remaining)
            {
                if (block.Count == window)
                {
                    break;
                }

                var categoryId = candidate.Item.CategoryId;
                if (perCategory.GetValueOrDefault(categoryId) >= maxPerCategory)
                {
                    continue;
                }

                block.Add(candidate);
                perCategory[categoryId] = perCategory.GetValueOrDefault(categoryId) + 1;
            }

            // Prozor nije popunjen jer preostala jela dolaze iz premalo kategorija - dopuni najboljim preostalim.
            foreach (var candidate in remaining.Where(x => !block.Contains(x)))
            {
                if (block.Count == window)
                {
                    break;
                }

                block.Add(candidate);
            }

            foreach (var picked in block)
            {
                remaining.Remove(picked);
            }

            result.AddRange(block.OrderByDescending(x => x.Score));
        }

        return result;
    }
}
