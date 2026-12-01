using QuestPDF.Fluent;
using QuestPDF.Infrastructure;

namespace Sofra.API.Reports;

/// <summary>Kolona tabele izvještaja: naziv, relativna širina i poravnanje (brojevi desno).</summary>
public record ReportColumn(string Title, float Width = 1, bool AlignRight = true);

/// <summary>
/// Zajednička tabela izvještaja (naslov odjeljka, zaglavlje, redovi i opcioni red "Ukupno"), da svaki dokument ne ponavlja isti
/// raspored. Prazan odjeljak ispisuje <paramref name="emptyMessage"/> umjesto praznog zaglavlja.
/// </summary>
public static class ReportTable
{
    public static void Compose(
        IContainer container,
        string title,
        IReadOnlyList<ReportColumn> columns,
        IReadOnlyList<string[]> rows,
        string[]? totals = null,
        string emptyMessage = "Nema podataka u odabranom periodu.")
    {
        container.PaddingTop(14).Column(column =>
        {
            column.Item().PaddingBottom(4).Text(title).FontSize(12).SemiBold();

            if (rows.Count == 0)
            {
                column.Item().Text(emptyMessage).FontSize(10).Italic();
                return;
            }

            column.Item().Table(table =>
            {
                table.ColumnsDefinition(definition =>
                {
                    foreach (var item in columns)
                    {
                        definition.RelativeColumn(item.Width);
                    }
                });

                table.Header(header =>
                {
                    foreach (var item in columns)
                    {
                        Cell(header.Cell(), item).Text(item.Title).Bold();
                    }
                });

                foreach (var row in rows)
                {
                    for (var i = 0; i < columns.Count; i++)
                    {
                        Cell(table.Cell(), columns[i]).Text(row[i]);
                    }
                }

                if (totals is not null)
                {
                    for (var i = 0; i < columns.Count; i++)
                    {
                        Cell(table.Cell(), columns[i]).Text(totals[i]).Bold();
                    }
                }
            });
        });
    }

    private static IContainer Cell(IContainer container, ReportColumn column) =>
        column.AlignRight ? container.AlignRight() : container;
}
