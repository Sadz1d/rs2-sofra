namespace Sofra.API.DTOs.Users;

/// <summary>Minimalni zapis gosta za birace osoblja (npr. kreiranje rezervacije u ime gosta).</summary>
public record GuestOptionResponse(int Id, string FullName, string? Phone);
