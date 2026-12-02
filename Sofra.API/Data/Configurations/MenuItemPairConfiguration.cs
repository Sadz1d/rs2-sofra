using Microsoft.EntityFrameworkCore;
using Microsoft.EntityFrameworkCore.Metadata.Builders;
using Sofra.API.Entities;

namespace Sofra.API.Data.Configurations;

public class MenuItemPairConfiguration : IEntityTypeConfiguration<MenuItemPair>
{
    public void Configure(EntityTypeBuilder<MenuItemPair> builder)
    {
        builder.Property(x => x.Strength).HasPrecision(5, 4);

        // Par je neusmjeren i pamti se jednom: uvijek A < B.
        builder.ToTable(t => t.HasCheckConstraint("CK_MenuItemPairs_Order", "[MenuItemAId] < [MenuItemBId]"));

        builder.HasOne(x => x.MenuItemA)
            .WithMany()
            .HasForeignKey(x => x.MenuItemAId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasOne(x => x.MenuItemB)
            .WithMany()
            .HasForeignKey(x => x.MenuItemBId)
            .OnDelete(DeleteBehavior.Restrict);

        builder.HasIndex(x => new { x.MenuItemAId, x.MenuItemBId }).IsUnique();

        // Soft-delete roditelja vazi i za zavisne zapise (EF to trazi za obavezne veze s filtriranim entitetom).
        builder.HasQueryFilter(x => !x.MenuItemA.IsDeleted && !x.MenuItemB.IsDeleted);
    }
}
