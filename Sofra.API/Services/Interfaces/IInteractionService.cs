using Sofra.API.Requests.Interactions;

namespace Sofra.API.Services.Interfaces;

public interface IInteractionService
{
    /// <summary>Prima interakciju prijavljenog gosta i prepušta upis pozadinskom servisu; ne čeka bazu i ne baca zbog nje.</summary>
    void Record(RecordInteractionRequest request, int userId);
}
