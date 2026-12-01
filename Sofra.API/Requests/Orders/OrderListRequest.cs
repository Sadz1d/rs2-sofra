using Microsoft.AspNetCore.Mvc;
using Sofra.API.Enums;
using Sofra.API.Requests.Catalog;

namespace Sofra.API.Requests.Orders;

public class OrderListRequest : LookupListRequest
{
    /// <summary>Jedan ili vise statusa (<c>status=1&amp;status=2</c>); prazno znaci sve statuse.</summary>
    [FromQuery(Name = "status")]
    public List<OrderStatus> Statuses { get; set; } = [];

    public OrderType? Type { get; set; }
    public int? UserId { get; set; }
    public int? DiningTableId { get; set; }
    public int? WaiterId { get; set; }
    public DateTime? DateFrom { get; set; }
    public DateTime? DateTo { get; set; }
}
