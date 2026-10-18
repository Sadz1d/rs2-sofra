using FluentValidation;
using Sofra.API.Requests.Auth;

namespace Sofra.API.Validators.Auth;

public class ChangePasswordRequestValidator : AbstractValidator<ChangePasswordRequest>
{
    public ChangePasswordRequestValidator()
    {
        RuleFor(x => x.CurrentPassword)
            .NotEmpty().WithMessage("Trenutna lozinka je obavezna.");

        RuleFor(x => x.NewPassword)
            .NotEmpty().WithMessage("Nova lozinka je obavezna.")
            .MeetsPasswordPolicy()
            .NotEqual(x => x.CurrentPassword).WithMessage("Nova lozinka mora biti različita od trenutne.");
    }
}
