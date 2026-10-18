using System.Security.Claims;

namespace Sofra.API.Extensions;

public static class ClaimsPrincipalExtensions
{
    public static int GetUserId(this ClaimsPrincipal principal)
    {
        var value = principal.FindFirstValue(ClaimTypes.NameIdentifier)
            ?? throw new UnauthorizedAccessException("Korisnik nije autentifikovan.");
        return int.Parse(value);
    }

    /// <summary>Id korisnika iz tokena ili null za neautentifikovan poziv.</summary>
    public static int? GetUserIdOrNull(this ClaimsPrincipal principal) =>
        principal.Identity?.IsAuthenticated == true ? principal.GetUserId() : null;

    public static IReadOnlyCollection<string> GetRoles(this ClaimsPrincipal principal) =>
        principal.FindAll(ClaimTypes.Role).Select(x => x.Value).ToList();
}
