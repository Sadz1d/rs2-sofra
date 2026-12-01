using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Sofra.API.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddOrdersLast7Days : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<int>(
                name: "OrdersLast7Days",
                table: "MenuItemStats",
                type: "int",
                nullable: false,
                defaultValue: 0);

            // Izvedeni podaci iz starijeg oblika (drugaciji vektor jela i popularnost) se brisu: prazna MenuItemStats pri
            // pokretanju API-ja okida preracun u Workeru, koji ih ponovo gradi u novom obliku.
            migrationBuilder.Sql("DELETE FROM MenuItemPairs");
            migrationBuilder.Sql("DELETE FROM MenuItemStats");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "OrdersLast7Days",
                table: "MenuItemStats");
        }
    }
}
