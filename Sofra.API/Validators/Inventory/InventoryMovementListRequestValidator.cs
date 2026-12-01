using FluentValidation;
using Sofra.API.Requests.Inventory;

namespace Sofra.API.Validators.Inventory;

public class InventoryMovementListRequestValidator : AbstractValidator<InventoryMovementListRequest>
{
    public InventoryMovementListRequestValidator()
    {
        RuleFor(x => x.DateTo)
            .GreaterThanOrEqualTo(x => x.DateFrom!.Value)
            .When(x => x.DateFrom.HasValue && x.DateTo.HasValue)
            .WithMessage("Datum 'do' mora biti isti ili poslije datuma 'od'.");

        RuleFor(x => x.Search).MaximumLength(100).WithMessage("Pretraga može imati najviše 100 znakova.");
    }
}
