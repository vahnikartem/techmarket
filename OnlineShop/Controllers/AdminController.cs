using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using Npgsql;
using OnlineShop.Data;
using OnlineShop.Dtos;
using OnlineShop.Models;

namespace OnlineShop.Controllers;

// Адміністрування: товари, склад, категорії, бренди, обробка замовлень
[ApiController]
[Authorize(Policy = "Admin")]
[Route("api/admin")]
public class AdminController(ShopDbContext db, SqlRunner sql) : ControllerBase
{
    // ---------------- Товари ----------------

    [HttpGet("products")]
    public async Task<IActionResult> Products(string? q) =>
        Ok(await db.Products
            .Where(p => q == null || EF.Functions.ILike(p.Name, "%" + q + "%") || EF.Functions.ILike(p.Sku, "%" + q + "%"))
            .OrderBy(p => p.Category.Name).ThenBy(p => p.Name)
            .Select(p => new
            {
                p.ProductId,
                p.Sku,
                p.Name,
                p.Description,
                p.Price,
                p.CategoryId,
                Category = p.Category.Name,
                p.BrandId,
                Brand = p.Brand == null ? null : p.Brand.Name,
                p.IsActive,
                p.ImageUrl,
                HasImage = db.ProductImages.Any(i => i.ProductId == p.ProductId),
                Stock = p.Inventory == null ? 0 : p.Inventory.Quantity
            })
            .ToListAsync());

    [HttpPost("products")]
    public async Task<IActionResult> CreateProduct(ProductSaveDto dto)
    {
        var product = new Product
        {
            Sku = dto.Sku.Trim().ToUpper(),
            Name = dto.Name.Trim(),
            Description = dto.Description,
            Price = dto.Price,
            CategoryId = dto.CategoryId,
            BrandId = dto.BrandId,
            IsActive = dto.IsActive,
            ImageUrl = string.IsNullOrWhiteSpace(dto.ImageUrl) ? null : dto.ImageUrl.Trim(),
            Inventory = new InventoryItem { Quantity = dto.InitialStock }
        };
        db.Products.Add(product);
        await db.SaveChangesAsync();
        return StatusCode(StatusCodes.Status201Created, new { product.ProductId });
    }

    // Зміна ціни автоматично потрапляє в price_history (тригер)
    [HttpPut("products/{id:int}")]
    public async Task<IActionResult> UpdateProduct(int id, ProductSaveDto dto)
    {
        var product = await db.Products.FindAsync(id);
        if (product is null) return NotFound(new { error = "Товар не знайдено" });

        product.Sku = dto.Sku.Trim().ToUpper();
        product.Name = dto.Name.Trim();
        product.Description = dto.Description;
        product.Price = dto.Price;
        product.CategoryId = dto.CategoryId;
        product.BrandId = dto.BrandId;
        product.IsActive = dto.IsActive;
        var newUrl = string.IsNullOrWhiteSpace(dto.ImageUrl) ? null : dto.ImageUrl.Trim();
        if (newUrl != product.ImageUrl)
        {
            product.ImageUrl = newUrl;
            product.ImageCredit = null;   // джерело невідоме для нового посилання
        }
        await db.SaveChangesAsync();
        return NoContent();
    }

    // Завантаження фото товару в БД (JPEG, PNG, WebP, GIF до 2 МБ)
    private static readonly string[] AllowedImageTypes = ["image/jpeg", "image/png", "image/webp", "image/gif"];

    [HttpPost("products/{id:int}/image")]
    [RequestSizeLimit(3 * 1024 * 1024)]
    public async Task<IActionResult> UploadImage(int id, IFormFile file)
    {
        if (!await db.Products.AnyAsync(p => p.ProductId == id))
            return NotFound(new { error = "Товар не знайдено" });
        if (file is null || file.Length == 0)
            return BadRequest(new { error = "Файл не передано" });
        if (!AllowedImageTypes.Contains(file.ContentType))
            return BadRequest(new { error = "Дозволені формати: JPEG, PNG, WebP, GIF" });
        if (file.Length > 2 * 1024 * 1024)
            return BadRequest(new { error = "Розмір фото не повинен перевищувати 2 МБ" });

        using var stream = new MemoryStream();
        await file.CopyToAsync(stream);

        var image = await db.ProductImages.FindAsync(id);
        if (image is null)
        {
            db.ProductImages.Add(new ProductImage { ProductId = id, ContentType = file.ContentType, Data = stream.ToArray() });
        }
        else
        {
            image.ContentType = file.ContentType;
            image.Data = stream.ToArray();
            image.UploadedAt = DateTime.Now;
        }
        await db.SaveChangesAsync();
        return NoContent();
    }

    [HttpDelete("products/{id:int}/image")]
    public async Task<IActionResult> DeleteImage(int id)
    {
        var image = await db.ProductImages.FindAsync(id);
        if (image is null) return NotFound();
        db.ProductImages.Remove(image);
        await db.SaveChangesAsync();
        return NoContent();
    }

    // Товар, який уже продавали, не видаляється (історія замовлень), а знімається з продажу
    [HttpDelete("products/{id:int}")]
    public async Task<IActionResult> DeleteProduct(int id)
    {
        var product = await db.Products.FindAsync(id);
        if (product is null) return NotFound(new { error = "Товар не знайдено" });

        if (await db.OrderItems.AnyAsync(i => i.ProductId == id))
        {
            product.IsActive = false;
            await db.SaveChangesAsync();
            return Ok(new { deactivated = true, message = "Товар є в замовленнях, тому його знято з продажу" });
        }

        db.Products.Remove(product);
        await db.SaveChangesAsync();
        return Ok(new { deactivated = false, message = "Товар видалено" });
    }

    [HttpPost("products/{id:int}/restock")]
    public async Task<IActionResult> Restock(int id, RestockDto dto)
    {
        await sql.ExecuteAsync("CALL sp_restock(@product_id, @quantity)",
            new NpgsqlParameter("product_id", id),
            new NpgsqlParameter("quantity", dto.Quantity));
        return NoContent();
    }

    // ---------------- Довідники ----------------

    [HttpPost("categories")]
    public async Task<IActionResult> CreateCategory(CategoryDto dto)
    {
        var category = new Category { Name = dto.Name.Trim(), ParentId = dto.ParentId };
        db.Categories.Add(category);
        await db.SaveChangesAsync();
        return StatusCode(StatusCodes.Status201Created, new { category.CategoryId });
    }

    [HttpPost("brands")]
    public async Task<IActionResult> CreateBrand(BrandDto dto)
    {
        var brand = new Brand { Name = dto.Name.Trim(), Country = dto.Country };
        db.Brands.Add(brand);
        await db.SaveChangesAsync();
        return StatusCode(StatusCodes.Status201Created, new { brand.BrandId });
    }

    // ---------------- Замовлення ----------------

    [HttpGet("orders")]
    public async Task<IActionResult> Orders(string? status) =>
        Ok(await db.Orders
            .Where(o => status == null || o.Status == status)
            .OrderByDescending(o => o.CreatedAt)
            .Select(o => new
            {
                o.OrderId,
                o.CreatedAt,
                o.Status,
                o.TotalAmount,
                Customer = o.User.FirstName + " " + o.User.LastName,
                City = o.Address.City,
                ItemsCount = o.Items.Sum(i => i.Quantity),
                PaymentMethod = o.Payment == null ? null : o.Payment.Method,
                PaymentStatus = o.Payment == null ? null : o.Payment.Status,
                Carrier = o.Shipment == null ? null : o.Shipment.Carrier,
                TrackingNumber = o.Shipment == null ? null : o.Shipment.TrackingNumber
            })
            .ToListAsync());

    // Зміни статусу виконують процедури; недопустимі переходи відхиляє тригер
    [HttpPost("orders/{id:int}/pay")]
    public async Task<IActionResult> Pay(int id)
    {
        await sql.ExecuteAsync("CALL sp_pay_order(@id)", new NpgsqlParameter("id", id));
        return NoContent();
    }

    [HttpPost("orders/{id:int}/ship")]
    public async Task<IActionResult> Ship(int id, ShipDto dto)
    {
        var tracking = string.IsNullOrWhiteSpace(dto.TrackingNumber)
            ? $"2045{DateTime.Now:yyMMdd}{id:D6}"
            : dto.TrackingNumber.Trim();

        await sql.ExecuteAsync("CALL sp_ship_order(@id, @carrier, @tracking)",
            new NpgsqlParameter("id", id),
            new NpgsqlParameter("carrier", dto.Carrier),
            new NpgsqlParameter("tracking", tracking));
        return NoContent();
    }

    [HttpPost("orders/{id:int}/deliver")]
    public async Task<IActionResult> Deliver(int id)
    {
        await sql.ExecuteAsync("CALL sp_deliver_order(@id)", new NpgsqlParameter("id", id));
        return NoContent();
    }
}
