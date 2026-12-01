namespace Sofra.API.Requests.Statistics;

/// <summary>
/// Razbijanje uspješnosti preporuka po jelu. Pretraga po nazivu jela; sortiranje po <c>shown</c> (zadano), <c>clicked</c>,
/// <c>ctr</c> ili <c>name</c>. <see cref="OnlyWithoutClicks"/> ostavlja samo jela koja su prikazivana, a nikad nisu kliknuta.
/// </summary>
public class RecommendationItemStatsRequest : PagedRequest
{
    public DateOnly DateFrom { get; set; }
    public DateOnly DateTo { get; set; }
    public bool OnlyWithoutClicks { get; set; }
}
