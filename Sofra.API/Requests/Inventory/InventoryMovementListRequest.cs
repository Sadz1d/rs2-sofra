using Sofra.API.Enums;

namespace Sofra.API.Requests.Inventory;

/// <summary>
/// Historija kretanja zaliha svih artikala. Pretraga po nazivu artikla; filteri po datumu (raspon, uključivo) i kategoriji
/// namirnice; sortiranje po <c>createdAt</c> (zadano, najnovije prvo), <c>item</c> ili <c>quantity</c>.
/// </summary>
public class InventoryMovementListRequest : PagedRequest
{
    public DateOnly? DateFrom { get; set; }
    public DateOnly? DateTo { get; set; }
    public int? InventoryCategoryId { get; set; }
    public InventoryTransactionType? Type { get; set; }
}
