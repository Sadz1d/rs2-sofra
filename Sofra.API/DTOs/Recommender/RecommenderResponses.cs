namespace Sofra.API.DTOs.Recommender;

/// <summary>Zahtjev za preračun je objavljen; sam preračun radi Worker, pa se rezultat vidi u statusu tek kad završi.</summary>
public record RecalculationRequestedResponse(Guid EventId, DateTime RequestedAt);

/// <summary>Stanje podataka sistema preporuke: kad su zadnji put izračunati i koliko ih ima.</summary>
public record RecommenderStatusResponse(DateTime? LastComputedAt, int ItemsWithStats, int Pairs);
