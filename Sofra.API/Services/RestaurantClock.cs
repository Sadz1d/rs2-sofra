using Microsoft.Extensions.Options;
using Sofra.API.Options;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Services;

public sealed class RestaurantClock(IOptions<RestaurantOptions> options) : IRestaurantClock
{
    private readonly RestaurantOptions _options = options.Value;

    public TimeZoneInfo Zone { get; } = TimeZoneInfo.FindSystemTimeZoneById(options.Value.TimeZone);

    public DateTime ToLocal(DateTime utc) =>
        TimeZoneInfo.ConvertTimeFromUtc(DateTime.SpecifyKind(utc, DateTimeKind.Utc), Zone);

    public DateTime ToUtc(DateTime local)
    {
        var unspecified = DateTime.SpecifyKind(local, DateTimeKind.Unspecified);
        if (Zone.IsInvalidTime(unspecified))
        {
            unspecified = unspecified.AddHours(1);
        }

        return TimeZoneInfo.ConvertTimeToUtc(unspecified, Zone);
    }

    public DateTime OpenUtc(DateOnly localDate) => ToUtc(localDate.ToDateTime(TimeOnly.FromTimeSpan(_options.OpenTime)));

    public DateTime CloseUtc(DateOnly localDate) => ToUtc(localDate.ToDateTime(TimeOnly.FromTimeSpan(_options.CloseTime)));
}
