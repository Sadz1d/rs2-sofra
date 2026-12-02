using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Sofra.Shared.Constants;
using Sofra.API.Requests;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Controllers;

[ApiController]
[Route("api/reports")]
[Authorize(Roles = Roles.Admin)]
public class ReportsController(IReportService service) : ControllerBase
{
    [HttpGet("revenue")]
    public async Task<IActionResult> Revenue([FromQuery] DateRangeRequest request, CancellationToken cancellationToken)
    {
        var pdf = await service.GenerateRevenueReportAsync(request.DateFrom, request.DateTo, cancellationToken);
        return File(pdf, "application/pdf", $"promet-{request.DateFrom:yyyyMMdd}-{request.DateTo:yyyyMMdd}.pdf");
    }

    [HttpGet("inventory")]
    public async Task<IActionResult> Inventory([FromQuery] DateRangeRequest request, CancellationToken cancellationToken)
    {
        var pdf = await service.GenerateInventoryReportAsync(request.DateFrom, request.DateTo, cancellationToken);
        return File(pdf, "application/pdf", $"zalihe-{request.DateFrom:yyyyMMdd}-{request.DateTo:yyyyMMdd}.pdf");
    }

    [HttpGet("reservations")]
    public async Task<IActionResult> Reservations([FromQuery] DateRangeRequest request, CancellationToken cancellationToken)
    {
        var pdf = await service.GenerateReservationsReportAsync(request.DateFrom, request.DateTo, cancellationToken);
        return File(pdf, "application/pdf", $"rezervacije-{request.DateFrom:yyyyMMdd}-{request.DateTo:yyyyMMdd}.pdf");
    }
}
