using QuestPDF.Fluent;
using QuestPDF.Infrastructure;

namespace Sofra.API.Reports;

public record RevenueDayRow(DateOnly Date, int OrderCount, decimal Subtotal, decimal Tax, decimal Total);

public record RevenueCategoryRow(string CategoryName, int Quantity, decimal Revenue);

public record RevenuePaymentRow(string PaymentMethodName, int OrderCount, decimal Total);

public record RevenueWaiterRow(string WaiterName, int OrderCount, decimal Total);

/// <summary>Podaci izvještaja o prometu: po danima, kategorijama jela, načinu plaćanja i konobaru.</summary>
public record RevenueReportData(
    IReadOnlyList<RevenueDayRow> Days,
    IReadOnlyList<RevenueCategoryRow> Categories,
    IReadOnlyList<RevenuePaymentRow> PaymentMethods,
    IReadOnlyList<RevenueWaiterRow> Waiters);

public class RevenueReportDocument(string restaurantName, DateOnly from, DateOnly to, RevenueReportData data) : IDocument
{
    public DocumentMetadata GetMetadata() => DocumentMetadata.Default;

    public void Compose(IDocumentContainer container)
    {
        container.Page(page =>
        {
            page.Margin(30);
            page.Size(QuestPDF.Helpers.PageSizes.A4);
            page.Header().Element(c => ReportHeader.Compose(c, restaurantName, "Izvještaj o prometu", from, to));

            page.Content().Column(column =>
            {
                column.Item().Element(c => ReportTable.Compose(
                    c,
                    "Promet po danima",
                    [new("Datum", 2, false), new("Broj narudžbi"), new("Osnovica"), new("PDV"), new("Ukupno")],
                    data.Days.Select(x => new[]
                    {
                        x.Date.ToString("dd.MM.yyyy."), x.OrderCount.ToString(), Money(x.Subtotal), Money(x.Tax), Money(x.Total),
                    }).ToList(),
                    [
                        "Ukupno", data.Days.Sum(x => x.OrderCount).ToString(), Money(data.Days.Sum(x => x.Subtotal)),
                        Money(data.Days.Sum(x => x.Tax)), Money(data.Days.Sum(x => x.Total)),
                    ]));

                column.Item().Element(c => ReportTable.Compose(
                    c,
                    "Prihod po kategorijama jela (bez PDV-a i popusta)",
                    [new("Kategorija", 2, false), new("Prodano porcija"), new("Prihod")],
                    data.Categories.Select(x => new[] { x.CategoryName, x.Quantity.ToString(), Money(x.Revenue) }).ToList(),
                    ["Ukupno", data.Categories.Sum(x => x.Quantity).ToString(), Money(data.Categories.Sum(x => x.Revenue))]));

                column.Item().Element(c => ReportTable.Compose(
                    c,
                    "Promet po načinu plaćanja",
                    [new("Način plaćanja", 2, false), new("Broj narudžbi"), new("Ukupno")],
                    data.PaymentMethods.Select(x => new[] { x.PaymentMethodName, x.OrderCount.ToString(), Money(x.Total) }).ToList(),
                    ["Ukupno", data.PaymentMethods.Sum(x => x.OrderCount).ToString(), Money(data.PaymentMethods.Sum(x => x.Total))]));

                column.Item().Element(c => ReportTable.Compose(
                    c,
                    "Promet po konobaru",
                    [new("Konobar", 2, false), new("Broj narudžbi"), new("Ukupno")],
                    data.Waiters.Select(x => new[] { x.WaiterName, x.OrderCount.ToString(), Money(x.Total) }).ToList(),
                    ["Ukupno", data.Waiters.Sum(x => x.OrderCount).ToString(), Money(data.Waiters.Sum(x => x.Total))]));
            });

            page.Footer().AlignCenter().Text(text =>
            {
                text.CurrentPageNumber();
                text.Span(" / ");
                text.TotalPages();
            });
        });
    }

    private static string Money(decimal value) => $"{value:0.00} KM";
}
