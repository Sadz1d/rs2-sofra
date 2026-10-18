using FluentValidation;

namespace Sofra.API.Validators;

public static class PasswordRuleExtensions
{
    /// <summary>
    /// Politika slozenosti lozinke - jedno mjesto za registraciju, reset i promjenu lozinke.
    /// Mora ostati usklađena sa Identity opcijama u Program.cs.
    /// </summary>
    public static IRuleBuilderOptions<T, string> MeetsPasswordPolicy<T>(this IRuleBuilder<T, string> rule) =>
        rule
            .MinimumLength(8).WithMessage("Lozinka mora imati najmanje 8 znakova.")
            .Matches("[A-Z]").WithMessage("Lozinka mora sadržavati najmanje jedno veliko slovo.")
            .Matches("[a-z]").WithMessage("Lozinka mora sadržavati najmanje jedno malo slovo.")
            .Matches("[0-9]").WithMessage("Lozinka mora sadržavati najmanje jednu cifru.");
}
