using Sofra.API.DTOs;
using Sofra.API.DTOs.Recommender;
using Sofra.API.Requests;

namespace Sofra.API.Services.Interfaces;

public interface IRecommendationService
{
    /// <summary>
    /// Personalizovane preporuke za gosta: profil iz njegovih signala, score iz prijave, raznolikost po kategorijama i objašnjenje
    /// po jelu. Gost bez dovoljno signala dobija hladni start (popularnost i ocjena), izričito označen. Nedostupna i obrisana
    /// jela se ne vraćaju.
    /// </summary>
    Task<PagedResult<RecommendationResponse>> GetForUserAsync(int userId, PagedRequest request, CancellationToken cancellationToken = default);

    /// <summary>"Popularno ove sedmice": najnaručivanija dostupna jela u zadnjih 7 dana.</summary>
    Task<IReadOnlyList<PopularItemResponse>> GetPopularAsync(int count, int? userId, CancellationToken cancellationToken = default);

    /// <summary>Dijagnostika (Admin): signali i najjače osobine profila gosta, kako ih vidi recommender.</summary>
    Task<ProfileDescriptionResponse> DescribeProfileAsync(int userId, CancellationToken cancellationToken = default);

    /// <summary>"Često se naručuje uz": jela iz istih narudžbi, poredana po relevantnosti (jačina veze i broj zajedničkih narudžbi).</summary>
    Task<IReadOnlyList<PairedItemResponse>> GetPairsAsync(int menuItemId, int? userId, CancellationToken cancellationToken = default);
}
