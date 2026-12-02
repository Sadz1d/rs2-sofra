using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.SignalR;
using Sofra.Shared.Constants;
using Sofra.API.Extensions;

namespace Sofra.API.Hubs;

/// <summary>
/// Grupa "user:{id}" po prijavljenom korisniku, a gosti su dodatno u grupi "guests" (za notifikacije svim gostima,
/// npr. nova obavijest ili promocija - jedna poruka u grupu umjesto jedne po korisniku). Clanstvo se odredjuje
/// iskljucivo iz JWT claim-ova na konekciji (Context.User), nikad iz parametra koji bi klijent mogao poslati.
/// </summary>
[Authorize]
public class NotificationHub : Hub
{
    public const string GuestsGroup = "guests";

    public override async Task OnConnectedAsync()
    {
        var user = Context.User!;
        await Groups.AddToGroupAsync(Context.ConnectionId, $"user:{user.GetUserId()}");

        if (user.IsInRole(Roles.Gost))
        {
            await Groups.AddToGroupAsync(Context.ConnectionId, GuestsGroup);
        }

        await base.OnConnectedAsync();
    }
}
