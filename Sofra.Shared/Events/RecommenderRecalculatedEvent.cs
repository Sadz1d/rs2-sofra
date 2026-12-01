namespace Sofra.Shared.Events;

/// <summary>Worker je završio preračun podataka sistema preporuke - API tada odbacuje keširani model i preporuke po korisniku.</summary>
public record RecommenderRecalculatedEvent(
    Guid EventId,
    DateTime OccurredAt,
    int Items,
    int Pairs) : IEvent;
