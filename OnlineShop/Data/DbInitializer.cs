using Npgsql;

namespace OnlineShop.Data;

public static class DbInitializer
{
    // DATABASE_URL (Render) → рядок підключення Npgsql; інакше — ConnectionStrings:DefaultConnection
    public static string ResolveConnectionString(IConfiguration configuration)
    {
        var url = Environment.GetEnvironmentVariable("DATABASE_URL");
        if (string.IsNullOrWhiteSpace(url))
            return configuration.GetConnectionString("DefaultConnection")!;

        var uri = new Uri(url);
        var credentials = uri.UserInfo.Split(':', 2);
        return new NpgsqlConnectionStringBuilder
        {
            Host = uri.Host,
            Port = uri.Port > 0 ? uri.Port : 5432,
            Database = uri.AbsolutePath.TrimStart('/'),
            Username = Uri.UnescapeDataString(credentials[0]),
            Password = credentials.Length > 1 ? Uri.UnescapeDataString(credentials[1]) : null,
            SslMode = SslMode.Prefer
        }.ConnectionString;
    }

    // Якщо таблиць ще немає — виконує Data/init.sql (схема, логіка, тестові дані).
    // Наявну базу (локальний Docker) не змінює.
    public static async Task InitializeAsync(string connectionString, ILogger logger)
    {
        for (var attempt = 1; ; attempt++)
        {
            try
            {
                await using var connection = new NpgsqlConnection(connectionString);
                await connection.OpenAsync();

                await using (var check = new NpgsqlCommand("SELECT to_regclass('public.users') IS NOT NULL", connection))
                {
                    if ((bool)(await check.ExecuteScalarAsync())!)
                        return;
                }

                var path = Path.Combine(AppContext.BaseDirectory, "Data", "init.sql");
                if (!File.Exists(path))
                {
                    logger.LogWarning("База порожня, але файл {Path} не знайдено", path);
                    return;
                }

                logger.LogInformation("Порожня база даних: виконується init.sql");
                await using var init = new NpgsqlCommand(await File.ReadAllTextAsync(path), connection) { CommandTimeout = 600 };
                await init.ExecuteNonQueryAsync();
                logger.LogInformation("Базу даних створено й заповнено тестовими даними");
                return;
            }
            catch (NpgsqlException ex) when (attempt < 10)
            {
                logger.LogWarning("БД ще недоступна ({Message}), повтор через 5 с", ex.Message);
                await Task.Delay(TimeSpan.FromSeconds(5));
            }
        }
    }
}
