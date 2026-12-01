using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sofra.API.Constants;
using Sofra.API.DTOs.Recommender;
using Sofra.API.Extensions;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Controllers;

/// <summary>Upravljanje preračunom sistema preporuke: ručno okidanje (isti događaj kao noćni zadatak) i stanje podataka.</summary>
[ApiController]
[Route("api/admin/recommender")]
[Authorize(Roles = Roles.Admin)]
public class AdminRecommenderController(IRecommenderJobService service) : ControllerBase
{
    /// <summary>Objavljuje zahtjev na RabbitMQ i odmah odgovara (202); preračun radi Worker, a rezultat se vidi u /status.</summary>
    [HttpPost("recalculate")]
    public async Task<ActionResult<RecalculationRequestedResponse>> Recalculate(CancellationToken cancellationToken)
    {
        var result = await service.RequestRecalculationAsync("Manual", User.GetUserId(), cancellationToken);
        return Accepted(result);
    }

    [HttpGet("status")]
    public async Task<ActionResult<RecommenderStatusResponse>> GetStatus(CancellationToken cancellationToken)
    {
        var result = await service.GetStatusAsync(cancellationToken);
        return Ok(result);
    }
}
