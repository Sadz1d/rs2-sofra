using Sofra.API.Enums;

namespace Sofra.API.DTOs.Inventory;

/// <summary>Jedno kretanje zalihe (ulaz, izlaz ili otpis) s artiklom i kategorijom, za pregled historije svih artikala.</summary>
public record InventoryMovementResponse(
    int Id,
    int InventoryItemId,
    string ItemName,
    string CategoryName,
    string Unit,
    InventoryTransactionType Type,
    decimal Quantity,
    string? Note,
    string CreatedByName,
    DateTime CreatedAt);
