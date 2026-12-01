using FluentValidation;
using Sofra.API.Requests.Statistics;

namespace Sofra.API.Validators.Statistics;

public class RecommendationItemStatsRequestValidator : AbstractValidator<RecommendationItemStatsRequest>
{
    private static readonly string[] SortFields = ["shown", "clicked", "ctr", "name"];

    public RecommendationItemStatsRequestValidator()
    {
        RuleFor(x => x.DateTo)
            .GreaterThanOrEqualTo(x => x.DateFrom).WithMessage("Datum 'do' mora biti isti ili poslije datuma 'od'.");

        RuleFor(x => x.SortBy)
            .Must(sort => sort is null || SortFields.Contains(sort.ToLowerInvariant()))
            .WithMessage("Sortiranje je moguće po: shown, clicked, ctr ili name.");

        RuleFor(x => x.Search).MaximumLength(100).WithMessage("Pretraga može imati najviše 100 znakova.");
    }
}
