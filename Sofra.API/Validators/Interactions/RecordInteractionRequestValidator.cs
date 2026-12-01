using FluentValidation;
using Sofra.API.Enums;
using Sofra.API.Requests.Interactions;

namespace Sofra.API.Validators.Interactions;

public class RecordInteractionRequestValidator : AbstractValidator<RecordInteractionRequest>
{
    public const int MinSearchTermLength = 2;
    public const int MaxSearchTermLength = 100;

    public RecordInteractionRequestValidator()
    {
        RuleFor(x => x.Type)
            .IsInEnum().WithMessage("Nepoznat tip interakcije.");

        When(x => x.Type == InteractionType.Search, () =>
        {
            RuleFor(x => x.SearchTerm)
                .NotEmpty().WithMessage("Tekst pretrage je obavezan.")
                .Must(term => term!.Trim().Length >= MinSearchTermLength)
                    .WithMessage($"Tekst pretrage mora imati najmanje {MinSearchTermLength} znaka.")
                .MaximumLength(MaxSearchTermLength)
                    .WithMessage($"Tekst pretrage može imati najviše {MaxSearchTermLength} znakova.");

            RuleFor(x => x.MenuItemId)
                .Null().WithMessage("Pretraga se ne vezuje za jelo.");
        }).Otherwise(() =>
        {
            RuleFor(x => x.MenuItemId)
                .NotNull().WithMessage("Jelo je obavezno za ovaj tip interakcije.")
                .GreaterThan(0).WithMessage("Nevažeće jelo.");

            RuleFor(x => x.SearchTerm)
                .Null().WithMessage("Tekst pretrage se bilježi samo za pretragu.");
        });
    }
}
