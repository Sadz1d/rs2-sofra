namespace Sofra.Shared.Events;

/// <summary>
/// Obavijest je objavljena sa ukljucenim SendPush. Namjerno bez liste primalaca: primaoci su "svi gosti", a njih
/// razrjesava Worker iz baze - dogadjaj ne smije rasti s brojem korisnika.
/// </summary>
public record NewsPublishedEvent(
    Guid EventId,
    DateTime OccurredAt,
    int NewsId,
    string Title) : IEvent;
