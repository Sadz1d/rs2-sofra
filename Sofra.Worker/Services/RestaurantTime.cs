using Microsoft.Extensions.Options;
using Sofra.Worker.Options;

namespace Sofra.Worker.Services;

/// <summary>Dogadjaji nose UTC vremena; gostu se u notifikacijama i e-mailovima prikazuju u lokalnom vremenu restorana.</summary>
public sealed class RestaurantTime(IOptions<RestaurantOptions> options)
{
    private readonly TimeZoneInfo _zone = TimeZoneInfo.FindSystemTimeZoneById(options.Value.TimeZone);

    public DateTime ToLocal(DateTime utc) =>
        TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), _zone);
}
