using Sofra.API.Requests.Catalog;

namespace Sofra.API.Requests.Reviews;

public class ReviewListRequest : LookupListRequest
{
    public int? MenuItemId { get; set; }

    /// <summary>Recenzije dane uz jednu narudzbu - gost iz toga vidi koja je jela iz nje vec ocijenio.</summary>
    public int? OrderId { get; set; }
    public int? Rating { get; set; }
    public bool? HasReply { get; set; }
}
