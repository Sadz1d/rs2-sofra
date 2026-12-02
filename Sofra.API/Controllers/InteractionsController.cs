using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sofra.Shared.Constants;
using Sofra.API.Extensions;
using Sofra.API.Requests.Interactions;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Controllers;

/// <summary>Bilježenje interakcija gosta sa menijem (signal za sistem preporuke); korisnik se uvijek uzima iz tokena.</summary>
[ApiController]
[Route("api/interactions")]
[Authorize(Roles = Roles.Gost)]
public class InteractionsController(IInteractionService service) : ControllerBase
{
    /// <summary>Odgovara odmah (202): upis u bazu ide u pozadini, pa spor ili pao upis nikad ne utiče na korisnika.</summary>
    [HttpPost]
    public IActionResult Record(RecordInteractionRequest request)
    {
        service.Record(request, User.GetUserId());
        return Accepted();
    }
}
