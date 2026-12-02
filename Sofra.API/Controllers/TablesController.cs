using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sofra.Shared.Constants;
using Sofra.API.DTOs;
using Sofra.API.DTOs.Tables;
using Sofra.API.Requests.Tables;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Controllers;

[ApiController]
[Route("api/tables")]
[Authorize]
public class TablesController(IDiningTableService service) : ControllerBase
{
    [HttpGet]
    public async Task<ActionResult<PagedResult<DiningTableResponse>>> GetList([FromQuery] DiningTableListRequest request, CancellationToken cancellationToken)
    {
        var result = await service.GetListAsync(request, cancellationToken);
        return Ok(result);
    }

    [HttpGet("{id:int}")]
    public async Task<ActionResult<DiningTableResponse>> GetById(int id, CancellationToken cancellationToken)
    {
        var result = await service.GetByIdAsync(id, cancellationToken);
        return Ok(result);
    }

    /// <summary>Gost skenira QR kod (ili ga unese rucno) i prije narudzbe vidi koji je to sto.</summary>
    [HttpGet("by-code/{qrCode}")]
    public async Task<ActionResult<DiningTableResponse>> GetByQrCode(string qrCode, CancellationToken cancellationToken)
    {
        var result = await service.GetByQrCodeAsync(qrCode, cancellationToken);
        return Ok(result);
    }

    [HttpPost]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<DiningTableResponse>> Create(DiningTableRequest request, CancellationToken cancellationToken)
    {
        var result = await service.CreateAsync(request, cancellationToken);
        return CreatedAtAction(nameof(GetById), new { id = result.Id }, result);
    }

    [HttpPut("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<ActionResult<DiningTableResponse>> Update(int id, DiningTableRequest request, CancellationToken cancellationToken)
    {
        var result = await service.UpdateAsync(id, request, cancellationToken);
        return Ok(result);
    }

    [HttpDelete("{id:int}")]
    [Authorize(Roles = Roles.Admin)]
    public async Task<IActionResult> Delete(int id, CancellationToken cancellationToken)
    {
        await service.DeleteAsync(id, cancellationToken);
        return NoContent();
    }
}
