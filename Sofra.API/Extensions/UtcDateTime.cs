using System.Text.Json;
using System.Text.Json.Serialization;
using Microsoft.EntityFrameworkCore.Storage.ValueConversion;

namespace Sofra.API.Extensions;

/// <summary>
/// Sva vremena u bazi i API ugovoru su UTC. SQL Server vraca DateTime bez oznake vrste (Unspecified), pa bi se u JSON-u
/// pojavilo bez "Z" i klijent bi ga mogao procitati kao lokalno vrijeme - zato se vrsta svuda postavlja na UTC.
/// </summary>
public static class UtcDateTime
{
    /// <summary>Utc ostaje, Local se pretvara u UTC, a vrijeme bez oznake se po ugovoru smatra UTC-om.</summary>
    public static DateTime Normalize(DateTime value) => value.Kind switch
    {
        DateTimeKind.Utc => value,
        DateTimeKind.Local => value.ToUniversalTime(),
        _ => DateTime.SpecifyKind(value, DateTimeKind.Utc),
    };
}

public sealed class UtcDateTimeJsonConverter : JsonConverter<DateTime>
{
    public override DateTime Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
        UtcDateTime.Normalize(reader.GetDateTime());

    public override void Write(Utf8JsonWriter writer, DateTime value, JsonSerializerOptions options) =>
        writer.WriteStringValue(UtcDateTime.Normalize(value));
}

public sealed class NullableUtcDateTimeJsonConverter : JsonConverter<DateTime?>
{
    public override DateTime? Read(ref Utf8JsonReader reader, Type typeToConvert, JsonSerializerOptions options) =>
        reader.TokenType == JsonTokenType.Null ? null : UtcDateTime.Normalize(reader.GetDateTime());

    public override void Write(Utf8JsonWriter writer, DateTime? value, JsonSerializerOptions options)
    {
        if (value.HasValue)
        {
            writer.WriteStringValue(UtcDateTime.Normalize(value.Value));
        }
        else
        {
            writer.WriteNullValue();
        }
    }
}

/// <summary>Vremena se cuvaju kao UTC i uvijek citaju kao UTC (SQL Server ne cuva vrstu vremena).</summary>
public sealed class UtcDateTimeValueConverter()
    : ValueConverter<DateTime, DateTime>(v => UtcDateTime.Normalize(v), v => DateTime.SpecifyKind(v, DateTimeKind.Utc));

public sealed class NullableUtcDateTimeValueConverter()
    : ValueConverter<DateTime?, DateTime?>(
        v => v.HasValue ? UtcDateTime.Normalize(v.Value) : v,
        v => v.HasValue ? DateTime.SpecifyKind(v.Value, DateTimeKind.Utc) : v);
