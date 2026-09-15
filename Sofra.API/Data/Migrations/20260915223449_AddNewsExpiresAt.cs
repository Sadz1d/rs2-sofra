using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Sofra.API.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddNewsExpiresAt : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTime>(
                name: "ExpiresAt",
                table: "News",
                type: "datetime2",
                nullable: true);
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "ExpiresAt",
                table: "News");
        }
    }
}
