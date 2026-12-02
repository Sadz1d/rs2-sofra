using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Sofra.API.Entities;

namespace Sofra.API.Data.Configurations;

public class OrderItemConfiguration : IEntityTypeConfiguration<OrderItem>
{
    public void Configure(EntityTypeBuilder<OrderItem> builder)
    {
        builder.Property(x => x.UnitPrice).HasPrecision(10, 2);
        builder.Property(x => x.Note).HasMaxLength(200);

        builder.HasOne(x => x.MenuItem)
            .WithMany()
            .HasForeignKey(x => x.MenuItemId)
            .OnDelete(DeleteBehavior.Restrict);

        // Stavke obrisane narudzbe se ne vide. Filter za obrisano jelo se namjerno ne dodaje: stavka postojece narudzbe ostaje (uz uvjet
        // da se pri ucitavanju s nazivom jela koristi IgnoreQueryFilters).
        builder.HasQueryFilter(x => !x.Order.IsDeleted);
    }
}
