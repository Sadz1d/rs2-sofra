using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sofra.Shared.Constants;
using Sofra.API.DTOs;
using Sofra.API.DTOs.Recommender;
using Sofra.API.Extensions;
using Sofra.API.Requests.Recommender;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Controllers;

/// <summary>Personalizovane preporuke jela za prijavljenog gosta; korisnik se uvijek uzima iz tokena.</summary>
[ApiController]
[Route("api/recommendations")]
[Authorize(Roles = Roles.Gost)]
public class RecommendationsController(IRecommendationService service) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<PagedResult<RecommendationResponse>>> GetList([FromQuery] RecommendationListRequest request, CancellationToken cancellationToken)
    {
        var result = await service.GetForUserAsync(User.GetUserId(), request, cancellationToken);
        return Ok(result);
    }
}
