using System;
using Microsoft.EntityFrameworkCore.Migrations;

#nullable disable

namespace Sofra.API.Data.Migrations
{
    /// <inheritdoc />
    public partial class AddNewsPushSentAt : Migration
    {
        /// <inheritdoc />
        protected override void Up(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.AddColumn<DateTime>(
                name: "PushSentAt",
                table: "News",
                type: "datetime2",
                nullable: true);

            // Vec objavljene obavijesti su "obradjene" - bez ovoga bi ih pozadinski servis prvi put pokrenut
            // posmatrao kao nove i poslao notifikaciju svim gostima za svaku staru obavijest.
            migrationBuilder.Sql(
                "UPDATE News SET PushSentAt = PublishAt WHERE SendPush = 1 AND IsPublished = 1 AND PublishAt <= SYSUTCDATETIME()");
        }

        /// <inheritdoc />
        protected override void Down(MigrationBuilder migrationBuilder)
        {
            migrationBuilder.DropColumn(
                name: "PushSentAt",
                table: "News");
        }
    }
}
