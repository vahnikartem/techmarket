using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using OnlineShop.Data;
using OnlineShop.Dtos;
using OnlineShop.Infrastructure;
using OnlineShop.Models;

namespace OnlineShop.Controllers;

// Кошик і адреси доставки поточного користувача
[ApiController]
[Authorize]
[Route("api")]
public class CartController(ShopDbContext db) : ControllerBase
{
    [HttpGet("cart")]
    public async Task<IActionResult> Get()
    {
        var userId = User.GetUserId();
        var items = await db.CartItems
            .Where(c => c.UserId == userId)
            .OrderBy(c => c.AddedAt)
            .Select(c => new
            {
                c.ProductId,
                c.Product.Name,
                c.Product.Sku,
                c.Product.Price,
                c.Product.ImageUrl,
                HasImage = db.ProductImages.Any(i => i.ProductId == c.ProductId),
                c.Quantity,
                Stock = c.Product.Inventory == null ? 0 : c.Product.Inventory.Quantity,
                Subtotal = c.Product.Price * c.Quantity
            })
            .ToListAsync();

        return Ok(new { items, total = items.Sum(i => i.Subtotal), count = items.Sum(i => i.Quantity) });
    }

    [HttpPost("cart")]
    public async Task<IActionResult> Add(CartAddDto dto)
    {
        var userId = User.GetUserId();
        var product = await db.Products.FirstOrDefaultAsync(p => p.ProductId == dto.ProductId && p.IsActive);
        if (product is null) return NotFound(new { error = "Товар не знайдено" });

        var item = await db.CartItems.FindAsync(userId, dto.ProductId);
        if (item is null)
            db.CartItems.Add(new CartItem { UserId = userId, ProductId = dto.ProductId, Quantity = dto.Quantity });
        else
            item.Quantity = Math.Min(item.Quantity + dto.Quantity, 99);

        await db.SaveChangesAsync();
        return NoContent();
    }

    [HttpPut("cart/{productId:int}")]
    public async Task<IActionResult> Update(int productId, CartUpdateDto dto)
    {
        var item = await db.CartItems.FindAsync(User.GetUserId(), productId);
        if (item is null) return NotFound();
        item.Quantity = dto.Quantity;
        await db.SaveChangesAsync();
        return NoContent();
    }

    [HttpDelete("cart/{productId:int}")]
    public async Task<IActionResult> Remove(int productId)
    {
        var item = await db.CartItems.FindAsync(User.GetUserId(), productId);
        if (item is null) return NotFound();
        db.CartItems.Remove(item);
        await db.SaveChangesAsync();
        return NoContent();
    }

    [HttpGet("addresses")]
    public async Task<IActionResult> Addresses()
    {
        var userId = User.GetUserId();
        return Ok(await db.Addresses
            .Where(a => a.UserId == userId)
            .OrderByDescending(a => a.IsDefault)
            .Select(a => new { a.AddressId, a.City, a.Street, a.PostalCode, a.IsDefault })
            .ToListAsync());
    }

    [HttpPost("addresses")]
    public async Task<IActionResult> AddAddress(AddressDto dto)
    {
        var userId = User.GetUserId();
        var existing = await db.Addresses.Where(a => a.UserId == userId).ToListAsync();
        var makeDefault = dto.IsDefault || existing.Count == 0;

        // в БД діє унікальний індекс: лише одна адреса за замовчуванням
        if (makeDefault)
        {
            foreach (var a in existing.Where(a => a.IsDefault)) a.IsDefault = false;
            await db.SaveChangesAsync();
        }

        var address = new Address
        {
            UserId = userId,
            City = dto.City.Trim(),
            Street = dto.Street.Trim(),
            PostalCode = dto.PostalCode,
            IsDefault = makeDefault
        };
        db.Addresses.Add(address);
        await db.SaveChangesAsync();
        return Ok(new { address.AddressId });
    }
}
