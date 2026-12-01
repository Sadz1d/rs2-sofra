using Microsoft.Extensions.Caching.Memory;
using Microsoft.Extensions.Options;
using Sofra.API.Options;
using Sofra.API.Recommender;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Services;

/// <summary>
/// IMemoryCache oko modela i lista po korisniku. "Invalidate sve" mijenja verziju koja je dio svakog ključa, pa stari unosi
/// postaju nedostižni i sami isteknu - bez praćenja svih ključeva. Trajanja dolaze iz konfiguracije.
/// </summary>
public sealed class RecommendationCache(IMemoryCache cache, IOptions<RecommenderOptions> options) : IRecommendationCache
{
    private long _version;

    private string ModelKey => $"recommender:model:{Interlocked.Read(ref _version)}";

    private string UserKey(int userId) => $"recommender:user:{Interlocked.Read(ref _version)}:{userId}";

    public RecommendationModel? GetModel() => cache.TryGetValue(ModelKey, out RecommendationModel? model) ? model : null;

    public void SetModel(RecommendationModel model) =>
        cache.Set(ModelKey, model, TimeSpan.FromMinutes(options.Value.ModelCacheMinutes));

    public IReadOnlyList<RankedRecommendation>? GetUser(int userId) =>
        cache.TryGetValue(UserKey(userId), out IReadOnlyList<RankedRecommendation>? ranked) ? ranked : null;

    public void SetUser(int userId, IReadOnlyList<RankedRecommendation> ranked) =>
        cache.Set(UserKey(userId), ranked, TimeSpan.FromMinutes(options.Value.ProfileCacheMinutes));

    public void InvalidateUser(int userId) => cache.Remove(UserKey(userId));

    public void InvalidateAll() => Interlocked.Increment(ref _version);
}
