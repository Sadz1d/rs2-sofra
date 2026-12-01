using Microsoft.EntityFrameworkCore;
using Sofra.Worker.Enums;

namespace Sofra.Worker.Data;

/// <summary>
/// Notifikacija "svim gostima": primaoci se razrjesavaju u bazi, jednim INSERT ... SELECT upitom, a ne petljom nad
/// listom koju bi API poslao u dogadjaju. Upit je idempotentan - gost koji za isti tip i referencu vec ima
/// notifikaciju je preskocen - pa ponovljena isporuka dogadjaja (retry) ne pravi duplikate.
/// </summary>
public static class GuestNotificationWriter
{
    /// <summary>Mora ostati usklađeno sa Sofra.API.Constants.Roles.Gost.</summary>
    private const string GuestRole = "Gost";

    public static Task<int> InsertForAllGuestsAsync(
        WorkerDbContext dbContext, NotificationType type, string title, string text, int referenceId, DateTime createdAt, CancellationToken cancellationToken)
    {
        var typeValue = (int)type;

        return dbContext.Database.ExecuteSqlInterpolatedAsync($"""
            INSERT INTO Notifications (UserId, Title, [Text], [Type], ReferenceId, IsRead, CreatedAt)
            SELECT u.Id, {title}, {text}, {typeValue}, {referenceId}, 0, {createdAt}
            FROM AspNetUsers u
            WHERE u.IsActive = 1
              AND EXISTS (
                  SELECT 1 FROM AspNetUserRoles ur
                  INNER JOIN AspNetRoles r ON r.Id = ur.RoleId
                  WHERE ur.UserId = u.Id AND r.Name = {GuestRole})
              AND NOT EXISTS (
                  SELECT 1 FROM Notifications n
                  WHERE n.UserId = u.Id AND n.[Type] = {typeValue} AND n.ReferenceId = {referenceId})
            """, cancellationToken);
    }
}
