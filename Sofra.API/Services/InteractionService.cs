using Sofra.API.Entities;
using Sofra.API.Enums;
using Sofra.API.Requests.Interactions;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Services;

public class InteractionService(IInteractionRecorder recorder, ILogger<InteractionService> logger) : IInteractionService
{
    public void Record(RecordInteractionRequest request, int userId)
    {
        var interaction = new UserInteraction
        {
            UserId = userId,
            Type = request.Type,
            MenuItemId = request.MenuItemId,
            SearchTerm = request.Type == InteractionType.Search ? request.SearchTerm!.Trim() : null,
            CreatedAt = DateTime.UtcNow,
        };

        if (!recorder.TryEnqueue(interaction))
        {
            logger.LogWarning("Red interakcija je pun - interakcija tipa {Type} je odbačena.", request.Type);
        }
    }
}
