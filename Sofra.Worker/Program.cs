using DotNetEnv;
using Microsoft.EntityFrameworkCore;
using Serilog;
using Sofra.Worker.Data;
using Sofra.Worker.Messaging;
using Sofra.Worker.Messaging.Consumers;
using Sofra.Worker.Options;
using Sofra.Worker.Services;
using Sofra.Worker.Services.Interfaces;

try
{
    Env.TraversePath().Load();
}
catch (FileNotFoundException)
{
    // U Docker kontejneru .env fajl ne postoji — varijable su već postavljene kroz docker-compose.
}

var builder = Host.CreateApplicationBuilder(args);

builder.Services.AddSerilog((_, loggerConfiguration) => loggerConfiguration
    .MinimumLevel.Information()
    .Enrich.FromLogContext()
    .WriteTo.Console()
    .WriteTo.File("logs/sofra-worker-.log", rollingInterval: RollingInterval.Day));

builder.Services.AddOptions<RabbitMqOptions>()
    .Bind(builder.Configuration.GetSection(RabbitMqOptions.SectionName))
    .ValidateDataAnnotations()
    .ValidateOnStart();
builder.Services.AddOptions<RestaurantOptions>()
    .Bind(builder.Configuration.GetSection(RestaurantOptions.SectionName))
    .ValidateDataAnnotations()
    .Validate(
        options => TimeZoneInfo.TryFindSystemTimeZoneById(options.TimeZone, out _),
        "Restaurant__TimeZone nije poznata vremenska zona (npr. Europe/Sarajevo).")
    .ValidateOnStart();
builder.Services.AddOptions<RecommenderOptions>()
    .Bind(builder.Configuration.GetSection(RecommenderOptions.SectionName))
    .ValidateDataAnnotations()
    .ValidateOnStart();
builder.Services.AddOptions<SmtpOptions>()
    .Bind(builder.Configuration.GetSection(SmtpOptions.SectionName))
    .ValidateDataAnnotations()
    .ValidateOnStart();

builder.Services.AddDbContext<WorkerDbContext>(options =>
    options.UseSqlServer(builder.Configuration.GetConnectionString("Default")));

builder.Services.AddSingleton<RabbitMqConnectionService>();
builder.Services.AddHostedService(sp => sp.GetRequiredService<RabbitMqConnectionService>());

builder.Services.AddSingleton<RestaurantTime>();
builder.Services.AddSingleton<WorkerEventPublisher>();
builder.Services.AddScoped<RecommenderCalculator>();
builder.Services.AddScoped<IEmailSender, EmailSender>();

builder.Services.AddHostedService<OrderStatusChangedConsumer>();
builder.Services.AddHostedService<ReservationProcessedConsumer>();
builder.Services.AddHostedService<PasswordResetRequestedConsumer>();
builder.Services.AddHostedService<LowStockDetectedConsumer>();
builder.Services.AddHostedService<PaymentSucceededConsumer>();
builder.Services.AddHostedService<NewsPublishedConsumer>();
builder.Services.AddHostedService<PromotionActivatedConsumer>();
builder.Services.AddHostedService<ReviewRepliedConsumer>();
builder.Services.AddHostedService<RecommenderRecalculateConsumer>();

var host = builder.Build();
host.Run();
