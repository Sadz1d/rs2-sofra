using QuestPDF.Fluent;
using QuestPDF.Infrastructure;

namespace Sofra.API.Reports;

public record ReservationStatusRow(string StatusLabel, int Count);

public record ReservationZoneRow(string ZoneName, int ReservationCount, int TotalGuests);

public record RejectedReservationRow(DateTime ReservationAtLocal, string GuestName, string ZoneName, string Reason);

/// <summary>Podaci izvještaja o rezervacijama: statusi, zauzetost po zonama i odbijeni zahtjevi s razlozima.</summary>
public record ReservationsReportData(
    IReadOnlyList<ReservationStatusRow> Statuses,
    IReadOnlyList<ReservationZoneRow> Zones,
    IReadOnlyList<RejectedReservationRow> Rejected);

public class ReservationsReportDocument(string restaurantName, DateOnly from, DateOnly to, ReservationsReportData data) : IDocument
{
    public DocumentMetadata GetMetadata() => DocumentMetadata.Default;

    public void Compose(IDocumentContainer container)
    {
        container.Page(page =>
        {
            page.Margin(30);
            page.Size(QuestPDF.Helpers.PageSizes.A4);
            page.Header().Element(c => ReportHeader.Compose(c, restaurantName, "Izvještaj o rezervacijama", from, to));

            page.Content().Column(column =>
            {
                column.Item().Element(c => ReportTable.Compose(
                    c,
                    "Rezervacije po statusima",
                    [new("Status", 2, false), new("Broj rezervacija")],
                    data.Statuses.Select(x => new[] { x.StatusLabel, x.Count.ToString() }).ToList(),
                    ["Ukupno", data.Statuses.Sum(x => x.Count).ToString()]));

                column.Item().Element(c => ReportTable.Compose(
                    c,
                    "Zauzetost po zonama",
                    [new("Zona", 2, false), new("Broj rezervacija"), new("Broj gostiju")],
                    data.Zones.Select(x => new[] { x.ZoneName, x.ReservationCount.ToString(), x.TotalGuests.ToString() }).ToList(),
                    ["Ukupno", data.Zones.Sum(x => x.ReservationCount).ToString(), data.Zones.Sum(x => x.TotalGuests).ToString()]));

                column.Item().Element(c => ReportTable.Compose(
                    c,
                    "Odbijeni zahtjevi s razlozima",
                    [new("Termin", 2, false), new("Gost", 2, false), new("Zona", 1, false), new("Razlog", 4, false)],
                    data.Rejected.Select(x => new[]
                    {
                        x.ReservationAtLocal.ToString("dd.MM.yyyy. HH:mm"), x.GuestName, x.ZoneName, x.Reason,
                    }).ToList(),
                    emptyMessage: "Nema odbijenih zahtjeva u odabranom periodu."));
            });

            page.Footer().AlignCenter().Text(text =>
            {
                text.CurrentPageNumber();
                text.Span(" / ");
                text.TotalPages();
            });
        });
    }
}
