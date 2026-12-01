using Microsoft.EntityFrameworkCore;
using Sofra.Worker.Entities;

namespace Sofra.Worker.Data;

/// <summary>
/// Worker je zaseban proces bez pristupa Sofra.API entitetima/migracijama - ovaj DbContext mapira
/// samo tabele koje Worker stvarno pise (Notifications, ProcessedEvents), na istu bazu koju API
/// kreira svojim migracijama. Worker nikad ne generise svoje migracije.
/// </summary>
public class WorkerDbContext(DbContextOptions<WorkerDbContext> options) : DbContext(options)
{
    public DbSet<Notification> Notifications => Set<Notification>();
    public DbSet<ProcessedEvent> ProcessedEvents => Set<ProcessedEvent>();
    public DbSet<MenuItemStats> MenuItemStats => Set<MenuItemStats>();
    public DbSet<MenuItemPair> MenuItemPairs => Set<MenuItemPair>();

    protected override void OnModelCreating(ModelBuilder modelBuilder)
    {
        base.OnModelCreating(modelBuilder);

        modelBuilder.Entity<Notification>(builder =>
        {
            builder.ToTable("Notifications");
            builder.Property(x => x.Title).IsRequired().HasMaxLength(150);
            builder.Property(x => x.Text).IsRequired().HasMaxLength(1000);
        });

        modelBuilder.Entity<MenuItemStats>(builder =>
        {
            builder.ToTable("MenuItemStats");
            builder.Property(x => x.AvgRating).HasPrecision(3, 2);
            builder.Property(x => x.PopularityScore).HasPrecision(5, 4);
            builder.Property(x => x.AvgRatingNormalized).HasPrecision(5, 4);
        });

        modelBuilder.Entity<MenuItemPair>(builder =>
        {
            builder.ToTable("MenuItemPairs");
            builder.Property(x => x.Strength).HasPrecision(5, 4);
        });

        modelBuilder.Entity<ProcessedEvent>(builder =>
        {
            builder.ToTable("ProcessedEvents");
            builder.HasKey(x => x.EventId);
        });
    }
}
