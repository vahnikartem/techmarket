using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.EntityFrameworkCore;
using OnlineShop.Data;
using OnlineShop.Infrastructure;

var builder = WebApplication.CreateBuilder(args);

// Рядок підключення: локально — з appsettings.json / docker-compose,
// у хмарі (Render) — зі змінної DATABASE_URL у форматі postgresql://user:password@host:port/db
var connectionString = DbInitializer.ResolveConnectionString(builder.Configuration);

// Доступ до БД: EF Core + Npgsql, імена таблиць і стовпців у snake_case
builder.Services.AddDbContext<ShopDbContext>(options =>
    options.UseNpgsql(connectionString)
           .UseSnakeCaseNamingConvention());
builder.Services.AddScoped<SqlRunner>();

// Автентифікація за cookie; для API замість перенаправлення повертаємо 401/403
builder.Services.AddAuthentication(CookieAuthenticationDefaults.AuthenticationScheme)
    .AddCookie(options =>
    {
        options.Cookie.Name = "shop_auth";
        options.Cookie.HttpOnly = true;
        options.ExpireTimeSpan = TimeSpan.FromDays(7);
        options.Events.OnRedirectToLogin = ctx =>
        {
            ctx.Response.StatusCode = StatusCodes.Status401Unauthorized;
            return Task.CompletedTask;
        };
        options.Events.OnRedirectToAccessDenied = ctx =>
        {
            ctx.Response.StatusCode = StatusCodes.Status403Forbidden;
            return Task.CompletedTask;
        };
    });

builder.Services.AddAuthorizationBuilder()
    .AddPolicy("Admin", policy => policy.RequireRole("admin"));

builder.Services.AddControllers(options => options.Filters.Add<DbExceptionFilter>());

var app = builder.Build();

// Порожня база (перший запуск у хмарі) заповнюється скриптом init.sql
await DbInitializer.InitializeAsync(connectionString, app.Logger);

app.UseDefaultFiles();   // index.html за замовчуванням
app.UseStaticFiles();    // інтерфейс із папки wwwroot

app.UseAuthentication();
app.UseAuthorization();

app.MapControllers();

app.Run();
