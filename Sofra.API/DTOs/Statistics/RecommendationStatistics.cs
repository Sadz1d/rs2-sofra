namespace Sofra.API.DTOs.Statistics;

/// <summary>
/// Uspješnost preporuka u periodu. Ctr = klikovi / prikazi (0-1). OrderShare = narudžbe koje sadrže jelo preporučeno tom gostu
/// u prozoru od <see cref="AttributionWindowDays"/> dana prije narudžbe / sve (neotkazane) narudžbe u periodu (0-1).
/// </summary>
public record RecommendationSummaryResponse(
    int Shown,
    int Clicked,
    decimal Ctr,
    int OrdersTotal,
    int OrdersWithRecommendedItem,
    decimal OrderShare,
    int AttributionWindowDays);

/// <summary>Prikazi, klikovi i CTR za jedan dan ili mjesec (PeriodStart je UTC ponoć).</summary>
public record RecommendationCtrPoint(DateTime PeriodStart, int Shown, int Clicked, decimal Ctr);

/// <summary>Jelo koje je preporučivano: koliko puta je prikazano, koliko puta kliknuto i CTR.</summary>
public record RecommendationItemStatItem(
    int MenuItemId,
    string MenuItemName,
    string CategoryName,
    string? ImageUrl,
    int Shown,
    int Clicked,
    decimal Ctr);
