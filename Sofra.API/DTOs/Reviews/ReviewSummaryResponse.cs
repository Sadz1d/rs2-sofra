namespace Sofra.API.DTOs.Reviews;

/// <summary>Koliko recenzija ima pojedinu ocjenu (1-5).</summary>
public record RatingBucket(int Rating, int Count);

/// <summary>Jelo među najbolje ocijenjenima: prosječna ocjena i broj recenzija.</summary>
public record TopRatedMenuItem(int MenuItemId, string MenuItemName, decimal AverageRating, int ReviewCount);

/// <summary>Zadovoljstvo gostiju: prosječna ocjena svih recenzija (null bez recenzija), distribucija ocjena 1-5 i najbolje ocijenjena jela.</summary>
public record ReviewSummaryResponse(decimal? AverageRating, int ReviewCount, IReadOnlyList<RatingBucket> Distribution, IReadOnlyList<TopRatedMenuItem> TopItems);
