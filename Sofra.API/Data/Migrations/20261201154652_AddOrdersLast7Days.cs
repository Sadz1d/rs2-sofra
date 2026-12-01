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
