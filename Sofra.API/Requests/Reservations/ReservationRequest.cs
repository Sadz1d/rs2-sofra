namespace Sofra.API.Requests.Reservations;

public class ReservationRequest
{
    public DateTime ReservationAt { get; set; }
    public int DurationMinutes { get; set; } = 120;
    public int Guests { get; set; }
    public int ZoneId { get; set; }
    public int? DiningTableId { get; set; }
    public string? Note { get; set; }

    /// <summary>
    /// Gost za kojeg se rezervacija kreira. Prazno = pozivalac rezerviše za sebe.
    /// Osoblje (Konobar/Admin) ga moze postaviti na drugog korisnika; gost smije poslati jedino svoj Id.
    /// </summary>
    public int? UserId { get; set; }
}
