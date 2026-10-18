using Microsoft.AspNetCore.Identity;

namespace Sofra.API.Extensions;

public static class IdentityResultExtensions
{
    /// <summary>
    /// Identity greske razvrstava po polju zahtjeva (korisnicko ime, e-mail, lozinka) da ih klijent prikaze ispod
    /// odgovarajuce kontrole. Greske bez polja (npr. ConcurrencyFailure) idu pod kljuc "identity".
    /// </summary>
    /// <param name="passwordField">Naziv polja lozinke u zahtjevu (Password, NewPassword).</param>
    public static Dictionary<string, string[]> ToFieldErrors(this IdentityResult result, string passwordField = "Password") =>
        result.Errors
            .GroupBy(error => FieldFor(error.Code, passwordField))
            .ToDictionary(group => group.Key, group => group.Select(error => error.Description).ToArray());

    private static string FieldFor(string code, string passwordField) => code switch
    {
        nameof(IdentityErrorDescriber.DuplicateUserName) or nameof(IdentityErrorDescriber.InvalidUserName) => "Username",
        nameof(IdentityErrorDescriber.DuplicateEmail) or nameof(IdentityErrorDescriber.InvalidEmail) => "Email",
        _ when code.StartsWith("Password", StringComparison.Ordinal) => passwordField,
        _ => "identity",
    };
}
