using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sofra.API.DTOs;
using Sofra.API.DTOs.Menu;
using Sofra.API.Extensions;
using Sofra.API.Requests.Menu;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Controllers;

/// <summary>Omiljena jela trenutnog korisnika; korisnik se uvijek uzima iz tokena.</summary>
[ApiController]
[Route("api/favorites")]
[Authorize]
public class FavoritesController(IFavoriteService service) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<PagedResult<MenuItemResponse>>> GetList([FromQuery] FavoriteListRequest request, CancellationToken cancellationToken)
    {
        var result = await service.GetListAsync(request, User.GetUserId(), cancellationToken);
        return Ok(result);
    }

    [HttpPost("{menuItemId:int}")]
    public async Task<IActionResult> Add(int menuItemId, CancellationToken cancellationToken)
    {
        await service.AddAsync(menuItemId, User.GetUserId(), cancellationToken);
        return NoContent();
    }

    [HttpDelete("{menuItemId:int}")]
    public async Task<IActionResult> Remove(int menuItemId, CancellationToken cancellationToken)
    {
        await service.RemoveAsync(menuItemId, User.GetUserId(), cancellationToken);
        return NoContent();
    }
}
