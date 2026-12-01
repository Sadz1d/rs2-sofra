namespace Sofra.API.Services.Interfaces;

/// <summary>
/// Vrijeme restorana: radno vrijeme i termini rezervacija se racunaju u lokalnoj zoni restorana, a u bazi i API
/// ugovoru je sve UTC. Ovo je jedino mjesto koje pretvara izmedju ta dva.
/// </summary>
public interface IRestaurantClock
{
    TimeZoneInfo Zone { get; }

    /// <summary>UTC instant pretvoren u lokalno vrijeme restorana (Kind = Unspecified).</summary>
    DateTime ToLocal(DateTime utc);

    /// <summary>Lokalno vrijeme restorana pretvoreno u UTC. Vrijeme koje u toj zoni ne postoji (prelazak na ljetno
    /// racunanje) pomjera se sat naprijed.</summary>
    DateTime ToUtc(DateTime local);

    /// <summary>Otvaranje restorana na dati (lokalni) datum, kao UTC instant.</summary>
    DateTime OpenUtc(DateOnly localDate);

    /// <summary>Zatvaranje restorana na dati (lokalni) datum, kao UTC instant.</summary>
    DateTime CloseUtc(DateOnly localDate);
}
