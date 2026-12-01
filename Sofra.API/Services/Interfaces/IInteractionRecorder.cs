using Sofra.API.Entities;

namespace Sofra.API.Services.Interfaces;

/// <summary>
/// Red u memoriji iz kojeg pozadinski servis upisuje interakcije u bazu u serijama. Zahtjev gosta zato nikad ne
/// čeka bazu, a pad upisa ga ne može oboriti.
/// </summary>
public interface IInteractionRecorder
{
    /// <summary>Stavlja interakciju u red. Vraća false ako je red pun; interakcija se tada odbacuje jer je signal, ne podatak zbog kojeg se smije kočiti zahtjev.</summary>
    bool TryEnqueue(UserInteraction interaction);
}
