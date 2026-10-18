using FluentValidation;
using Sofra.API.Requests.Auth;

namespace Sofra.API.Validators.Auth;

public class ResetPasswordRequestValidator : AbstractValidator<ResetPasswordRequest>
{
    public ResetPasswordRequestValidator()
    {
        RuleFor(x => x.Email)
            .NotEmpty().WithMessage("E-mail je obavezan.")
            .EmailAddress().WithMessage("E-mail mora biti u ispravnom formatu (npr. ime@domena.com).");

        RuleFor(x => x.Code)
            .NotEmpty().WithMessage("Kod je obavezan.");

        RuleFor(x => x.NewPassword)
            .NotEmpty().WithMessage("Nova lozinka je obavezna.")
            .MeetsPasswordPolicy();
    }
}
