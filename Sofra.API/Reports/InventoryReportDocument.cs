using QuestPDF.Fluent;
using QuestPDF.Infrastructure;

namespace Sofra.API.Reports;

public record InventoryStockRow(string Name, string CategoryName, string Unit, decimal Quantity, decimal MinQuantity, decimal? UnitCost)
{
    public bool IsLow => Quantity <= MinQuantity;

    public decimal Value => Quantity * (UnitCost ?? 0m);
}

/// <summary>Kretanje jedne namirnice u periodu: ulaz (nabavka), izlaz (utrošak) i otpis.</summary>
public record InventoryMovementRow(string Name, string Unit, decimal In, decimal Out, decimal WriteOff);

/// <summary>Podaci izvještaja o stanju zaliha: trenutno stanje, artikli ispod minimuma i kretanje u periodu.</summary>
public record InventoryReportData(IReadOnlyList<InventoryStockRow> Stock, IReadOnlyList<InventoryMovementRow> Movements);

public class InventoryReportDocument(string restaurantName, DateOnly from, DateOnly to, InventoryReportData data) : IDocument
{
    public DocumentMetadata GetMetadata() => DocumentMetadata.Default;

    public void Compose(IDocumentContainer container)
    {
        container.Page(page =>
        {
            page.Margin(30);
            page.Size(QuestPDF.Helpers.PageSizes.A4);
            page.Header().Element(c => ReportHeader.Compose(c, restaurantName, "Izvještaj o stanju zaliha", from, to));

            page.Content().Column(column =>
            {
                var low = data.Stock.Where(x => x.IsLow).ToList();

                column.Item().Element(c => ReportTable.Compose(
                    c,
                    "Trenutno stanje zaliha",
                    [new("Artikal", 3, false), new("Kategorija", 2, false), new("Stanje"), new("Minimum"), new("Vrijednost")],
                    data.Stock.Select(x => new[]
                    {
                        x.Name, x.CategoryName, $"{x.Quantity:0.###} {x.Unit}", $"{x.MinQuantity:0.###} {x.Unit}", $"{x.Value:0.00} KM",
                    }).ToList(),
                    ["Ukupna vrijednost zaliha", string.Empty, string.Empty, string.Empty, $"{data.Stock.Sum(x => x.Value):0.00} KM"]));

                column.Item().Element(c => ReportTable.Compose(
                    c,
                    "Artikli ispod minimalnog nivoa",
                    [new("Artikal", 3, false), new("Stanje"), new("Minimum"), new("Nedostaje")],
                    low.Select(x => new[]
                    {
                        x.Name, $"{x.Quantity:0.###} {x.Unit}", $"{x.MinQuantity:0.###} {x.Unit}", $"{x.MinQuantity - x.Quantity:0.###} {x.Unit}",
                    }).ToList(),
                    emptyMessage: "Nijedan artikal nije ispod minimalnog nivoa."));

                column.Item().Element(c => ReportTable.Compose(
                    c,
                    "Kretanje zaliha u periodu",
                    [new("Artikal", 3, false), new("Ulaz"), new("Izlaz (utrošak)"), new("Otpis")],
                    data.Movements.Select(x => new[]
                    {
                        x.Name, $"{x.In:0.###} {x.Unit}", $"{x.Out:0.###} {x.Unit}", $"{x.WriteOff:0.###} {x.Unit}",
                    }).ToList(),
                    emptyMessage: "Nema kretanja zaliha u odabranom periodu."));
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
