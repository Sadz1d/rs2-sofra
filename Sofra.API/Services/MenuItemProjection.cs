using System.Linq.Expressions;
using Sofra.API.Data;
using Sofra.API.DTOs.Catalog;
using Sofra.API.DTOs.Menu;
using Sofra.API.Entities;

namespace Sofra.API.Services;

/// <summary>Jedinstven upit-projekcija jela u odgovor, dijeljen izmedju menija i omiljenih jela.</summary>
internal static class MenuItemProjection
{
    /// <param name="userId">Korisnik iz JWT-a za kojeg se racuna IsFavorite; null (neautentifikovan poziv) daje false.</param>
    public static Expression<Func<MenuItem, MenuItemResponse>> ToResponse(AppDbContext dbContext, int? userId) => x => new MenuItemResponse(
        x.Id,
        x.Name,
        x.Description,
        x.Price,
        x.ImageUrl,
        x.MenuCategoryId,
        x.MenuCategory.Name,
        x.ServingPeriods,
        x.IsAvailable,
        x.AvgRating,
        x.ReviewCount,
        x.MenuItemAllergens.Select(a => new AllergenResponse(a.Allergen.Id, a.Allergen.Name)).ToList(),
        x.MenuItemDietaryTags.Select(t => new DietaryTagResponse(t.DietaryTag.Id, t.DietaryTag.Name)).ToList(),
        userId != null && dbContext.Favorites.Any(f => f.MenuItemId == x.Id && f.UserId == userId));
}
