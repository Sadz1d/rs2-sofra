using Sofra.API.DTOs.Menu;
using Sofra.API.Enums;

namespace Sofra.API.DTOs.Recommender;

/// <summary>Preporučeno jelo: podaci za karticu jela, objašnjenje na bosanskom i ključ razloga. Hladni start je izričito označen.</summary>
public record RecommendationResponse(
    MenuItemResponse Item,
    string Reason,
    RecommendationReason ReasonType,
    decimal Score,
    bool IsColdStart);

/// <summary>Jelo koje se često naručuje uz neko drugo jelo. Relevantnost kombinuje jačinu veze i broj zajedničkih narudžbi.</summary>
public record PairedItemResponse(
    MenuItemResponse Item,
    int PairCount,
    decimal Strength,
    decimal Relevance,
    string Reason);

/// <summary>Jelo među najnaručivanijim ove sedmice (zadnjih 7 dana), sa brojem narudžbi i mjestom na listi.</summary>
public record PopularItemResponse(MenuItemResponse Item, int Orders, int Rank);

/// <summary>Dijagnostika profila gosta (Admin): koliko signala ga čini i koje osobine najviše vuku preporuke.</summary>
public record ProfileDescriptionResponse(
    int UserId,
    int SignalCount,
    bool IsColdStart,
    IReadOnlyDictionary<string, int> SignalsByKind,
    IReadOnlyList<ProfileFeatureResponse> TopFeatures);

public record ProfileFeatureResponse(string Feature, decimal Weight);
