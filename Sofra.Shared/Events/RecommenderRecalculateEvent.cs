namespace Sofra.Shared.Events;

/// <summary>
/// Zahtjev za preračun podataka sistema preporuke (MenuItemStats, MenuItemPair). Preračun radi Worker, ne API.
/// Trigger je "Scheduled" (noćni zadatak), "Startup" (prvo pokretanje bez ikakvih podataka) ili "Manual" (Admin).
/// </summary>
public record RecommenderRecalculateEvent(
    Guid EventId,
    DateTime OccurredAt,
    string Trigger,
    int? RequestedByUserId) : IEvent;
