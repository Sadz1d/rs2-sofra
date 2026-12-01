using System.Threading.Channels;
using Sofra.API.Entities;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Services;

/// <summary>Singleton s ograničenim redom; iz njega upisuje <see cref="InteractionWriterHostedService"/>.</summary>
public sealed class InteractionRecorder : IInteractionRecorder
{
    private const int Capacity = 10_000;

    private readonly Channel<UserInteraction> _channel = Channel.CreateBounded<UserInteraction>(
        new BoundedChannelOptions(Capacity) { FullMode = BoundedChannelFullMode.Wait, SingleReader = true });

    public ChannelReader<UserInteraction> Reader => _channel.Reader;

    public bool TryEnqueue(UserInteraction interaction) => _channel.Writer.TryWrite(interaction);
}
