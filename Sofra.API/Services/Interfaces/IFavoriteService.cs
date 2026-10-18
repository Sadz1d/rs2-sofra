using Sofra.API.DTOs;
using Sofra.API.DTOs.Menu;
using Sofra.API.Requests.Menu;

namespace Sofra.API.Services.Interfaces;

public interface IFavoriteService
{
    Task<PagedResult<MenuItemResponse>> GetListAsync(FavoriteListRequest request, int userId, CancellationToken cancellationToken = default);

    /// <summary>Idempotentno: ako je jelo vec omiljeno, nista se ne mijenja.</summary>
    Task AddAsync(int menuItemId, int userId, CancellationToken cancellationToken = default);

    /// <summary>Idempotentno: uklanjanje jela koje nije omiljeno nije greska.</summary>
    Task RemoveAsync(int menuItemId, int userId, CancellationToken cancellationToken = default);
}
