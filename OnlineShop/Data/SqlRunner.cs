using System.Data;
using Microsoft.EntityFrameworkCore;
using Npgsql;

namespace OnlineShop.Data;

// Виконання «сирого» SQL через те саме з'єднання, що й EF Core:
// виклики збережених процедур (CALL ...) та аналітичні звіти.
// Значення завжди передаються параметрами (@name), а не склеюванням рядків,
// що захищає від SQL-ін'єкцій.
public class SqlRunner(ShopDbContext db)
{
    private async Task<NpgsqlCommand> CreateCommandAsync(string sql, NpgsqlParameter[] parameters)
    {
        var connection = (NpgsqlConnection)db.Database.GetDbConnection();
        if (connection.State != ConnectionState.Open)
            await connection.OpenAsync();

        var command = new NpgsqlCommand(sql, connection);
        command.Parameters.AddRange(parameters);
        return command;
    }

    // Повертає результат запиту як список рядків «назва стовпця -> значення»
    public async Task<List<Dictionary<string, object?>>> QueryAsync(string sql, params NpgsqlParameter[] parameters)
    {
        await using var command = await CreateCommandAsync(sql, parameters);
        await using var reader = await command.ExecuteReaderAsync();

        var rows = new List<Dictionary<string, object?>>();
        while (await reader.ReadAsync())
        {
            var row = new Dictionary<string, object?>();
            for (var i = 0; i < reader.FieldCount; i++)
                row[reader.GetName(i)] = reader.IsDBNull(i) ? null : reader.GetValue(i);
            rows.Add(row);
        }
        return rows;
    }

    // Перше значення першого рядка (наприклад, INOUT-параметр процедури)
    public async Task<object?> ScalarAsync(string sql, params NpgsqlParameter[] parameters)
    {
        await using var command = await CreateCommandAsync(sql, parameters);
        return await command.ExecuteScalarAsync();
    }

    public async Task ExecuteAsync(string sql, params NpgsqlParameter[] parameters)
    {
        await using var command = await CreateCommandAsync(sql, parameters);
        await command.ExecuteNonQueryAsync();
    }
}
