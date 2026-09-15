using Sofra.API.Enums;

namespace Sofra.API.DTOs.Inventory;

public record InventoryTransactionResponse(
    int Id,
    InventoryTransactionType Type,
    decimal Quantity,
    string? Note,
    int? OrderId,
    int CreatedById,
    string CreatedByName,
    DateTime CreatedAt);
