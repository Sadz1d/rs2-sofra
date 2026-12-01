namespace Sofra.Shared.Events;

/// <summary>Promocija je aktivirana (nova ili ponovo ukljucena). Primaoci su svi gosti - razrjesava ih Worker, ne API.</summary>
public record PromotionActivatedEvent(
    Guid EventId,
    DateTime OccurredAt,
    int PromotionId,
    string Name,
    string Code,
    bool IsPercentage,
    decimal Value) : IEvent;
