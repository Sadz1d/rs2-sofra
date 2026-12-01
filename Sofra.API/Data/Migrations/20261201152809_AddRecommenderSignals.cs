using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Sofra.API.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddRecommenderSignals : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<decimal>(
                name: "AvgRating",
                table: "MenuItemStats",
                type: "decimal(3,2)",
                precision: 3,
                scale: 2,
                nullable: true);

            migrationBuilder.AddColumn<int>(
                name: "FavoriteCount",
                table: "MenuItemStats",
                type: "int",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<int>(
                name: "OrdersTotal",
                table: "MenuItemStats",
                type: "int",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<int>(
                name: "ViewCount",
                table: "MenuItemStats",
                type: "int",
                nullable: false,
                defaultValue: 0);

            migrationBuilder.AddColumn<decimal>(
                name: "Strength",
                table: "MenuItemPairs",
                type: "decimal(5,4)",
                precision: 5,
                scale: 4,
                nullable: false,
                defaultValue: 0m);

            migrationBuilder.AddCheckConstraint(
                name: "CK_MenuItemPairs_Order",
                table: "MenuItemPairs",
                sql: "[MenuItemAId] < [MenuItemBId]");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropCheckConstraint(
                name: "CK_MenuItemPairs_Order",
                table: "MenuItemPairs");

            migrationBuilder.DropColumn(
                name: "AvgRating",
                table: "MenuItemStats");

            migrationBuilder.DropColumn(
                name: "FavoriteCount",
                table: "MenuItemStats");

            migrationBuilder.DropColumn(
                name: "OrdersTotal",
                table: "MenuItemStats");

            migrationBuilder.DropColumn(
                name: "ViewCount",
                table: "MenuItemStats");

            migrationBuilder.DropColumn(
                name: "Strength",
                table: "MenuItemPairs");
        }
    }
}
