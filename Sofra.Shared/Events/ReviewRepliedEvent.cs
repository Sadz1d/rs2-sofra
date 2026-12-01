namespace Sofra.Shared.Events;

/// <summary>Menadzer je odgovorio na recenziju; primalac je gost koji je recenziju napisao.</summary>
public record ReviewRepliedEvent(
    Guid EventId,
    DateTime OccurredAt,
    int ReviewId,
    int? MenuItemId,
    string MenuItemName,
    int UserId,
    string Reply) : IEvent;
