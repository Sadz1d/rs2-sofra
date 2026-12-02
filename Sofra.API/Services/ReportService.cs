using Microsoft.EntityFrameworkCore;
using Microsoft.Extensions.Options;
using QuestPDF.Fluent;
using Sofra.API.Data;
using Sofra.API.Enums;
using Sofra.API.Exceptions;
using Sofra.API.Options;
using Sofra.API.Reports;
using Sofra.API.Services.Interfaces;

namespace Sofra.API.Services;

public class ReportService(AppDbContext dbContext, IOptions<RestaurantOptions> restaurantOptions, IRestaurantClock clock) : IReportService
{
    private const string NoWaiterLabel = "Bez konobara (za ponijeti)";
    private const int MaxRejectedRows = 100;

    private string RestaurantName => restaurantOptions.Value.Name;

    public async Task<byte[]> GenerateRevenueReportAsync(DateOnly from, DateOnly to, CancellationToken cancellationToken = default)
    {
        var (fromUtc, toUtc) = ToRange(from, to);

        var orders = dbContext.Orders.AsNoTracking()
            .Where(x => x.CreatedAt >= fromUtc && x.CreatedAt < toUtc && x.Status != OrderStatus.Cancelled);

        // DateOnly.FromDateTime ne moze se prevesti u SQL - agregacija ide u bazi, konverzija u DateOnly u memoriji.
        var rawDays = await orders
            .GroupBy(x => x.CreatedAt.Date)
            .Select(g => new { Date = g.Key, Count = g.Count(), Subtotal = g.Sum(x => x.Subtotal), Tax = g.Sum(x => x.Tax), Total = g.Sum(x => x.Total) })
            .OrderBy(x => x.Date)
            .ToListAsync(cancellationToken);
        var days = rawDays.Select(x => new RevenueDayRow(DateOnly.FromDateTime(x.Date), x.Count, x.Subtotal, x.Tax, x.Total)).ToList();

        var data = new RevenueReportData(
            days,
            await GetRevenueByCategoryAsync(fromUtc, toUtc, cancellationToken),
            await GetRevenueByPaymentMethodAsync(fromUtc, toUtc, cancellationToken),
            await GetRevenueByWaiterAsync(fromUtc, toUtc, cancellationToken));

        return new RevenueReportDocument(RestaurantName, from, to, data).GeneratePdf();
    }

    public async Task<byte[]> GenerateInventoryReportAsync(DateOnly from, DateOnly to, CancellationToken cancellationToken = default)
    {
        var (fromUtc, toUtc) = ToRange(from, to);

        var stock = await dbContext.InventoryItems.AsNoTracking()
            .Where(x => x.IsActive)
            .OrderBy(x => x.InventoryCategory.Name).ThenBy(x => x.Name)
            .Select(x => new InventoryStockRow(x.Name, x.InventoryCategory.Name, x.UnitOfMeasure.Abbreviation, x.Quantity, x.MinQuantity, x.UnitCost))
            .ToListAsync(cancellationToken);

        // Jedan upit: zbir po artiklu i tipu promjene; spajanje u red po artiklu radi se u memoriji nad malim skupom.
        var movements = await dbContext.InventoryTransactions.AsNoTracking()
            .Where(x => x.CreatedAt >= fromUtc && x.CreatedAt < toUtc)
            .GroupBy(x => new { x.InventoryItemId, x.Type })
            .Select(g => new { g.Key.InventoryItemId, g.Key.Type, Quantity = g.Sum(x => x.Quantity) })
            .ToListAsync(cancellationToken);

        var itemIds = movements.Select(x => x.InventoryItemId).Distinct().ToList();
        var items = await dbContext.InventoryItems.AsNoTracking()
            .Where(x => itemIds.Contains(x.Id))
            .Select(x => new { x.Id, x.Name, Unit = x.UnitOfMeasure.Abbreviation })
            .ToDictionaryAsync(x => x.Id, cancellationToken);

        var movementRows = movements
            .GroupBy(x => x.InventoryItemId)
            .Select(g => new InventoryMovementRow(
                items[g.Key].Name,
                items[g.Key].Unit,
                g.Where(x => x.Type == InventoryTransactionType.In).Sum(x => x.Quantity),
                g.Where(x => x.Type == InventoryTransactionType.Out).Sum(x => x.Quantity),
                g.Where(x => x.Type == InventoryTransactionType.WriteOff).Sum(x => x.Quantity)))
            .OrderBy(x => x.Name)
            .ToList();

        return new InventoryReportDocument(RestaurantName, from, to, new InventoryReportData(stock, movementRows)).GeneratePdf();
    }

    public async Task<byte[]> GenerateReservationsReportAsync(DateOnly from, DateOnly to, CancellationToken cancellationToken = default)
    {
        var (fromUtc, toUtc) = ToRange(from, to);

        var reservations = dbContext.Reservations.AsNoTracking()
            .Where(x => x.ReservationAt >= fromUtc && x.ReservationAt < toUtc);

        var counts = await reservations
            .GroupBy(x => x.Status)
            .Select(g => new { Status = g.Key, Count = g.Count() })
            .ToListAsync(cancellationToken);

        var statuses = Enum.GetValues<ReservationStatus>()
            .Select(status => new ReservationStatusRow(
                ReservationStateMachine.GetStatusLabel(status),
                counts.FirstOrDefault(x => x.Status == status)?.Count ?? 0))
            .ToList();

        // GroupBy po navigation propertyju (Zone.Name) se ne prevodi u SQL - grupisanje po FK, naziv se dovlaci posebno.
        var rawZones = await reservations
            .GroupBy(x => x.ZoneId)
            .Select(g => new { ZoneId = g.Key, Count = g.Count(), Guests = g.Sum(x => x.Guests) })
            .OrderByDescending(x => x.Count)
            .ToListAsync(cancellationToken);
        var zoneNames = await dbContext.Zones.AsNoTracking().ToDictionaryAsync(x => x.Id, x => x.Name, cancellationToken);
        var zones = rawZones
            .Select(x => new ReservationZoneRow(zoneNames.GetValueOrDefault(x.ZoneId, string.Empty), x.Count, x.Guests))
            .ToList();

        var rawRejected = await reservations
            .Where(x => x.Status == ReservationStatus.Rejected)
            .OrderBy(x => x.ReservationAt)
            .Take(MaxRejectedRows)
            .Select(x => new { x.ReservationAt, Guest = x.User.FirstName + " " + x.User.LastName, Zone = x.Zone.Name, x.RejectReason })
            .ToListAsync(cancellationToken);
        var rejected = rawRejected
            .Select(x => new RejectedReservationRow(clock.ToLocal(x.ReservationAt), x.Guest, x.Zone, x.RejectReason ?? "Razlog nije naveden"))
            .ToList();

        return new ReservationsReportDocument(RestaurantName, from, to, new ReservationsReportData(statuses, zones, rejected)).GeneratePdf();
    }

    public async Task<byte[]> GenerateReceiptAsync(int orderId, int actorUserId, bool isStaff, CancellationToken cancellationToken = default)
    {
        // IgnoreQueryFilters: racun mora sadrzati i stavke jela koja su u medjuvremenu obrisana (soft-delete); obrisane narudzbe se izuzimaju.
        var order = await dbContext.Orders.IgnoreQueryFilters().AsNoTracking()
            .Include(x => x.Items).ThenInclude(x => x.MenuItem)
            .Include(x => x.DiningTable)
            .Include(x => x.Payment).ThenInclude(x => x!.PaymentMethod)
            .FirstOrDefaultAsync(x => x.Id == orderId && !x.IsDeleted, cancellationToken)
            ?? throw new NotFoundException($"Narudžba sa Id {orderId} ne postoji.");

        if (!isStaff && order.UserId != actorUserId)
        {
            throw new ForbiddenException("Ne možete preuzeti račun za tuđu narudžbu.");
        }

        var data = new ReceiptData(
            RestaurantName, order.Number, order.CreatedAt, order.DiningTable?.Number,
            order.Items.Select(i => new ReceiptItemRow(i.MenuItem.Name, i.Quantity, i.UnitPrice, i.UnitPrice * i.Quantity)).ToList(),
            order.Subtotal, order.Discount, order.Tax, order.Total,
            order.Payment?.PaymentMethod.Name,
            order.Payment?.Status == PaymentStatus.Succeeded);

        var document = new ReceiptDocument(data);
        return document.GeneratePdf();
    }

    /// <summary>Prihod po kategoriji jela: grupisanje po jelu u bazi, a kategorija se dodjeljuje u memoriji (obrisana jela ostaju u prometu).</summary>
    private async Task<IReadOnlyList<RevenueCategoryRow>> GetRevenueByCategoryAsync(DateTime fromUtc, DateTime toUtc, CancellationToken cancellationToken)
    {
        var perItem = await dbContext.OrderItems.AsNoTracking()
            .Where(x => x.Order.CreatedAt >= fromUtc && x.Order.CreatedAt < toUtc && x.Order.Status != OrderStatus.Cancelled)
            .GroupBy(x => x.MenuItemId)
            .Select(g => new { MenuItemId = g.Key, Quantity = g.Sum(x => x.Quantity), Revenue = g.Sum(x => x.Quantity * x.UnitPrice) })
            .ToListAsync(cancellationToken);

        var itemCategories = await dbContext.MenuItems.IgnoreQueryFilters().AsNoTracking()
            .Select(x => new { x.Id, x.MenuCategoryId })
            .ToDictionaryAsync(x => x.Id, x => x.MenuCategoryId, cancellationToken);
        var categoryNames = await dbContext.MenuCategories.AsNoTracking().ToDictionaryAsync(x => x.Id, x => x.Name, cancellationToken);

        return perItem
            .GroupBy(x => itemCategories[x.MenuItemId])
            .Select(g => new RevenueCategoryRow(categoryNames.GetValueOrDefault(g.Key, string.Empty), g.Sum(x => x.Quantity), g.Sum(x => x.Revenue)))
            .OrderByDescending(x => x.Revenue)
            .ToList();
    }

    private async Task<IReadOnlyList<RevenuePaymentRow>> GetRevenueByPaymentMethodAsync(DateTime fromUtc, DateTime toUtc, CancellationToken cancellationToken)
    {
        var raw = await dbContext.Payments.AsNoTracking()
            .Where(x => x.Status == PaymentStatus.Succeeded
                        && x.Order.CreatedAt >= fromUtc && x.Order.CreatedAt < toUtc && x.Order.Status != OrderStatus.Cancelled)
            .GroupBy(x => x.PaymentMethodId)
            .Select(g => new { PaymentMethodId = g.Key, Count = g.Count(), Total = g.Sum(x => x.Amount) })
            .OrderByDescending(x => x.Total)
            .ToListAsync(cancellationToken);

        var names = await dbContext.PaymentMethods.AsNoTracking().ToDictionaryAsync(x => x.Id, x => x.Name, cancellationToken);
        return raw.Select(x => new RevenuePaymentRow(names.GetValueOrDefault(x.PaymentMethodId, string.Empty), x.Count, x.Total)).ToList();
    }

    private async Task<IReadOnlyList<RevenueWaiterRow>> GetRevenueByWaiterAsync(DateTime fromUtc, DateTime toUtc, CancellationToken cancellationToken)
    {
        var raw = await dbContext.Orders.AsNoTracking()
            .Where(x => x.CreatedAt >= fromUtc && x.CreatedAt < toUtc && x.Status != OrderStatus.Cancelled)
            .GroupBy(x => x.WaiterId)
            .Select(g => new { WaiterId = g.Key, Count = g.Count(), Total = g.Sum(x => x.Total) })
            .OrderByDescending(x => x.Total)
            .ToListAsync(cancellationToken);

        var waiterIds = raw.Where(x => x.WaiterId != null).Select(x => x.WaiterId!.Value).ToList();
        var names = await dbContext.Users.AsNoTracking()
            .Where(x => waiterIds.Contains(x.Id))
            .ToDictionaryAsync(x => x.Id, x => x.FirstName + " " + x.LastName, cancellationToken);

        return raw
            .Select(x => new RevenueWaiterRow(x.WaiterId is { } id ? names.GetValueOrDefault(id, string.Empty) : NoWaiterLabel, x.Count, x.Total))
            .ToList();
    }

    private static (DateTime FromUtc, DateTime ToUtcExclusive) ToRange(DateOnly from, DateOnly to) =>
        (from.ToDateTime(TimeOnly.MinValue), to.AddDays(1).ToDateTime(TimeOnly.MinValue));
}
