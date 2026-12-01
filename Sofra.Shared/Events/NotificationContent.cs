using System.Globalization;

namespace Sofra.Shared.Events;

/// <summary>
/// Naslov i tekst notifikacije za dogadjaje koji se gostima prikazuju - jedno mjesto koje koriste i Worker (upis u
/// bazu) i API (live-push), da se sadrzaj nikad ne razilazi. Duzine prate ogranicenja kolona Notifications.
/// </summary>
public static class NotificationContent
{
    private const int MaxTitleLength = 150;
    private const int MaxTextLength = 1000;

    public static (string Title, string Text) For(NewsPublishedEvent @event) =>
        ("Nova obavijest", Limit($"Restoran je objavio: {@event.Title}", MaxTextLength));

    public static (string Title, string Text) For(PromotionActivatedEvent @event)
    {
        var discount = @event.IsPercentage
            ? $"{@event.Value.ToString("0.##", CultureInfo.GetCultureInfo("de-DE"))} % popusta"
            : $"{@event.Value.ToString("0.00", CultureInfo.GetCultureInfo("de-DE"))} KM popusta";
        return ("Nova promocija", Limit($"{@event.Name}: {discount}. Koristite kod {@event.Code}.", MaxTextLength));
    }

    public static (string Title, string Text) For(ReviewRepliedEvent @event) =>
        (Limit("Odgovor na vašu recenziju", MaxTitleLength),
         Limit($"Restoran je odgovorio na vašu recenziju jela „{@event.MenuItemName}“: {@event.Reply}", MaxTextLength));

    private static string Limit(string value, int maxLength) =>
        value.Length <= maxLength ? value : string.Concat(value.AsSpan(0, maxLength - 1), "…");
}
