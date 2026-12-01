using Microsoft.EntityFrameworkCore;
using Sofra.API.Data;
using Sofra.API.DTOs;
using Sofra.API.DTOs.Menu;
using Sofra.API.Entities;
using Sofra.API.Exceptions;
using Sofra.API.Requests.Menu;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Services;

public class FavoriteService(AppDbContext dbContext, IRecommendationCache recommendationCache) : IFavoriteService
{
    public async Task<PagedResult<MenuItemResponse>> GetListAsync(FavoriteListRequest request, int userId, CancellationToken cancellationToken = default)
    {
        // Polazi se od jela (ne od Favorite) da globalni filter za obrisana jela vazi i ovdje.
        var favorites = dbContext.Favorites.AsNoTracking().Where(x => x.UserId == userId);
        var query = dbContext.MenuItems.AsNoTracking().Where(x => favorites.Any(f => f.MenuItemId == x.Id));

        if (!string.IsNullOrWhiteSpace(request.Search))
        {
            query = query.Where(x => x.Name.Contains(request.Search));
        }

        query = request.SortBy?.ToLowerInvariant() switch
        {
            "name" => request.SortDesc ? query.OrderByDescending(x => x.Name) : query.OrderBy(x => x.Name),
            "price" => request.SortDesc ? query.OrderByDescending(x => x.Price) : query.OrderBy(x => x.Price),
            _ => query.OrderByDescending(x => favorites.Where(f => f.MenuItemId == x.Id).Max(f => f.CreatedAt)),
        };

        return await query.Select(MenuItemProjection.ToResponse(dbContext, userId)).ToPagedResultAsync(request, cancellationToken);
    }

    public async Task AddAsync(int menuItemId, int userId, CancellationToken cancellationToken = default)
    {
        var menuItemExists = await dbContext.MenuItems.AnyAsync(x => x.Id == menuItemId, cancellationToken);
        if (!menuItemExists)
        {
            throw new NotFoundException($"Jelo sa Id {menuItemId} ne postoji.");
        }

        if (await IsFavoriteAsync(menuItemId, userId, cancellationToken))
        {
            return;
        }

        dbContext.Favorites.Add(new Favorite { UserId = userId, MenuItemId = menuItemId, CreatedAt = DateTime.UtcNow });

        try
        {
            await dbContext.SaveChangesAsync(cancellationToken);
            recommendationCache.InvalidateUser(userId);
        }
        catch (DbUpdateException)
        {
            // Istovremeni zahtjev je mogao upravo dodati isto jelo (duplikat primarnog kljuca) - ishod je isti, nije
            // greska. Ako jela i dalje nema, uzrok je nesto drugo i greska ide dalje.
            dbContext.ChangeTracker.Clear();
            if (!await IsFavoriteAsync(menuItemId, userId, cancellationToken))
            {
                throw;
            }
        }
    }

    public async Task RemoveAsync(int menuItemId, int userId, CancellationToken cancellationToken = default)
    {
        await dbContext.Favorites
            .Where(x => x.UserId == userId && x.MenuItemId == menuItemId)
            .ExecuteDeleteAsync(cancellationToken);
        recommendationCache.InvalidateUser(userId);
    }

    private Task<bool> IsFavoriteAsync(int menuItemId, int userId, CancellationToken cancellationToken) =>
        dbContext.Favorites.AsNoTracking().AnyAsync(x => x.UserId == userId && x.MenuItemId == menuItemId, cancellationToken);
}
