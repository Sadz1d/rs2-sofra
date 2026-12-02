using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Http;
using Microsoft.AspNetCore.Mvc;
using Sofra.Shared.Constants;
using Sofra.API.DTOs;
using Sofra.API.DTOs.Menu;
using Sofra.API.DTOs.Recommender;
using Sofra.API.Extensions;
using Sofra.API.Requests.Menu;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Controllers;

[ApiController]
[Route("api/menu-items")]
[Authorize]
public class MenuItemsController(IMenuItemService service, IRecommendationService recommendations) : ControllerBase
{
    private const int MaxPopularCount = 20;

    [HttpGet]
    [AllowAnonymous]
    public async Task<ActionResult<PagedResult<MenuItemResponse>>> GetList([FromQuery] MenuItemListRequest request, CancellationToken cancellationToken)
    {
        var result = await service.GetListAsync(request, User.GetUserIdOrNull(), cancellationToken);
        return Ok(result);
    }

    /// <summary>"Popularno ove sedmice": najnaručivanija dostupna jela u zadnjih 7 dana (count 1-20).</summary>
    [HttpGet("popular")]
    [AllowAnonymous]
    public async Task<ActionResult<IReadOnlyList<PopularItemResponse>>> GetPopular([FromQuery] int count = 5, CancellationToken cancellationToken = default)
    {
        var result = await recommendations.GetPopularAsync(Math.Clamp(count, 1, MaxPopularCount), User.GetUserIdOrNull(), cancellationToken);
        return Ok(result);
    }

    /// <summary>"Često se naručuje uz": jela iz istih narudžbi, poredana po relevantnosti (jačina veze i broj zajedničkih narudžbi).</summary>
    [HttpGet("{id:int}/pairs")]
    [AllowAnonymous]
    public async Task<ActionResult<IReadOnlyList<PairedItemResponse>>> GetPairs(int id, CancellationToken cancellationToken)
    {
        var result = await recommendations.GetPairsAsync(id, User.GetUserIdOrNull(), cancellationToken);
        return Ok(result);
    }

    [HttpGet("{id:int}")]
    [AllowAnonymous]
    public async Task<ActionResult<MenuItemResponse>> GetById(int id, CancellationToken cancellationToken)
    {
        var result = await service.GetByIdAsync(id, User.GetUserIdOrNull(), cancellationToken);
        return Ok(result);
    }

    [HttpPost]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<MenuItemResponse>> Create(MenuItemRequest request, CancellationToken cancellationToken)
    {
        var result = await service.CreateAsync(request, User.GetUserId(), cancellationToken);
        return CreatedAtAction(nameof(GetById), new { id = result.Id }, result);
    }

    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<MenuItemResponse>> Update(int id, MenuItemRequest request, CancellationToken cancellationToken)
    {
        var result = await service.UpdateAsync(id, request, User.GetUserId(), cancellationToken);
        return Ok(result);
    }

    [HttpDelete("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await service.DeleteAsync(id, cancellationToken);
        return NoContent();
    }

    [HttpGet("{id:int}/ingredients")]
    public async Task<ActionResult<IReadOnlyList<MenuItemIngredientResponse>>> GetIngredients(int id, CancellationToken cancellationToken)
    {
        var result = await service.GetIngredientsAsync(id, cancellationToken);
        return Ok(result);
    }

    [HttpPut("{id:int}/ingredients")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<IReadOnlyList<MenuItemIngredientResponse>>> UpdateIngredients(int id, UpdateMenuItemIngredientsRequest request, CancellationToken cancellationToken)
    {
        var result = await service.UpdateIngredientsAsync(id, request, cancellationToken);
        return Ok(result);
    }

    [HttpPost("{id:int}/image")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<MenuItemResponse>> UploadImage(int id, IFormFile file, CancellationToken cancellationToken)
    {
        var result = await service.SetImageAsync(id, file, User.GetUserId(), cancellationToken);
        return Ok(result);
    }
}
