using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Npgsql;
using OnlineShop.Data;
using OnlineShop.Dtos;
using OnlineShop.Infrastructure;

namespace OnlineShop.Controllers;

// Замовлення покупця
[ApiController]
[Authorize]
[Route("api/orders")]
public class OrdersController(ShopDbContext db, SqlRunner sql) : ControllerBase
{
    // Оформлення: уся логіка в процедурі sp_place_order (одна транзакція):
    // створення замовлення, перенесення товарів з кошика, списання складу (тригер),
    // підрахунок суми (тригер), створення оплати, очищення кошика
    [HttpPost]
    public async Task<IActionResult> Place(PlaceOrderDto dto)
    {
        var orderId = await sql.ScalarAsync(
            "CALL sp_place_order(@user_id, @address_id, @method, NULL)",
            new NpgsqlParameter("user_id", User.GetUserId()),
            new NpgsqlParameter("address_id", dto.AddressId),
            new NpgsqlParameter("method", dto.PaymentMethod));

        return Ok(new { orderId });
    }

    [HttpGet("my")]
    public async Task<IActionResult> My()
    {
        var userId = User.GetUserId();
        return Ok(await db.Orders
            .Where(o => o.UserId == userId)
            .OrderByDescending(o => o.CreatedAt)
            .Select(o => new
            {
                o.OrderId,
                o.CreatedAt,
                o.Status,
                o.TotalAmount,
                ItemsCount = o.Items.Sum(i => i.Quantity),
                PaymentMethod = o.Payment == null ? null : o.Payment.Method,
                PaymentStatus = o.Payment == null ? null : o.Payment.Status,
                Carrier = o.Shipment == null ? null : o.Shipment.Carrier,
                TrackingNumber = o.Shipment == null ? null : o.Shipment.TrackingNumber
            })
            .ToListAsync());
    }

    [HttpGet("{id:int}")]
    public async Task<IActionResult> Details(int id)
    {
        var order = await db.Orders
            .Where(o => o.OrderId == id)
            .Select(o => new
            {
                o.OrderId,
                o.UserId,
                Customer = o.User.FirstName + " " + o.User.LastName,
                o.User.Email,
                o.CreatedAt,
                o.UpdatedAt,
                o.Status,
                o.TotalAmount,
                Address = o.Address.City + ", " + o.Address.Street,
                Payment = o.Payment == null ? null : new { o.Payment.Method, o.Payment.Status, o.Payment.Amount, o.Payment.PaidAt },
                Shipment = o.Shipment == null ? null : new { o.Shipment.Carrier, o.Shipment.TrackingNumber, o.Shipment.ShippedAt, o.Shipment.DeliveredAt },
                Items = o.Items.Select(i => new
                {
                    i.ProductId,
                    i.Product.Name,
                    i.Quantity,
                    i.UnitPrice,
                    Subtotal = i.Quantity * i.UnitPrice
                }).ToList()
            })
            .FirstOrDefaultAsync();

        if (order is null) return NotFound(new { error = "Замовлення не знайдено" });
        if (order.UserId != User.GetUserId() && !User.IsAdmin()) return Forbid();
        return Ok(order);
    }

    // Скасування: тригер на orders перевірить допустимість переходу,
    // поверне товари на склад і оформить повернення коштів
    [HttpPost("{id:int}/cancel")]
    public async Task<IActionResult> Cancel(int id)
    {
        var order = await db.Orders.FindAsync(id);
        if (order is null) return NotFound(new { error = "Замовлення не знайдено" });
        if (order.UserId != User.GetUserId() && !User.IsAdmin()) return Forbid();

        order.Status = "cancelled";
        await db.SaveChangesAsync();
        return NoContent();
    }
}
