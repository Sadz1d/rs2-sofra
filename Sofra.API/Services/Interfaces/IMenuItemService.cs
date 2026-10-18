using Microsoft.AspNetCore.Http;
using Sofra.API.DTOs;
using Sofra.API.DTOs.Menu;
using Sofra.API.Requests.Menu;

namespace Sofra.API.Services.Interfaces;

public interface IMenuItemService
{
    /// <param name="userId">Korisnik za kojeg se racuna IsFavorite; null za neautentifikovan poziv.</param>
    Task<PagedResult<MenuItemResponse>> GetListAsync(MenuItemListRequest request, int? userId, CancellationToken cancellationToken = default);
    Task<MenuItemResponse> GetByIdAsync(int id, int? userId, CancellationToken cancellationToken = default);
    Task<MenuItemResponse> CreateAsync(MenuItemRequest request, int userId, CancellationToken cancellationToken = default);
    Task<MenuItemResponse> UpdateAsync(int id, MenuItemRequest request, int userId, CancellationToken cancellationToken = default);
    Task DeleteAsync(int id, CancellationToken cancellationToken = default);

    Task<IReadOnlyList<MenuItemIngredientResponse>> GetIngredientsAsync(int id, CancellationToken cancellationToken = default);
    Task<IReadOnlyList<MenuItemIngredientResponse>> UpdateIngredientsAsync(int id, UpdateMenuItemIngredientsRequest request, CancellationToken cancellationToken = default);

    Task<MenuItemResponse> SetImageAsync(int id, IFormFile file, int userId, CancellationToken cancellationToken = default);
}
