using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using OnlineShop.Data;
using OnlineShop.Dtos;
using OnlineShop.Infrastructure;
using OnlineShop.Models;

namespace OnlineShop.Controllers;

// Вітрина: категорії, бренди, пошук товарів, картка товару, відгуки
[ApiController]
[Route("api")]
public class CatalogController(ShopDbContext db) : ControllerBase
{
    [HttpGet("categories")]
    public async Task<IActionResult> Categories() =>
        Ok(await db.Categories
            .OrderBy(c => c.ParentId)
            .ThenBy(c => c.Name)
            .Select(c => new { c.CategoryId, c.Name, c.ParentId })
            .ToListAsync());

    [HttpGet("brands")]
    public async Task<IActionResult> Brands() =>
        Ok(await db.Brands.OrderBy(b => b.Name)
            .Select(b => new { b.BrandId, b.Name, b.Country })
            .ToListAsync());

    // Пошук: текст, категорія (разом з підкатегоріями), бренд, діапазон цін, наявність, сортування
    [HttpGet("products")]
    public async Task<IActionResult> Search(
        string? q, int? categoryId, int? brandId, decimal? minPrice, decimal? maxPrice,
        bool inStock = false, string sort = "popular")
    {
        IQueryable<CatalogItem> query = db.Catalog;

        if (!string.IsNullOrWhiteSpace(q))
            query = query.Where(p => EF.Functions.ILike(p.Name, $"%{q.Trim()}%"));

        if (categoryId is int cid)
            query = query.Where(p => p.CategoryId == cid || p.ParentCategoryId == cid);

        if (brandId is int bid)
            query = query.Where(p => p.BrandId == bid);

        if (minPrice is decimal min) query = query.Where(p => p.Price >= min);
        if (maxPrice is decimal max) query = query.Where(p => p.Price <= max);
        if (inStock) query = query.Where(p => p.Stock > 0);

        query = sort switch
        {
            "price_asc"  => query.OrderBy(p => p.Price),
            "price_desc" => query.OrderByDescending(p => p.Price),
            "rating"     => query.OrderByDescending(p => p.Rating ?? 0).ThenByDescending(p => p.ReviewsCount),
            "new"        => query.OrderByDescending(p => p.CreatedAt),
            _            => query.OrderByDescending(p => p.ReviewsCount).ThenBy(p => p.Name)
        };

        return Ok(await query.ToListAsync());
    }

    [HttpGet("products/{id:int}")]
    public async Task<IActionResult> Details(int id)
    {
        var product = await db.Catalog.FirstOrDefaultAsync(p => p.ProductId == id);
        if (product is null) return NotFound(new { error = "Товар не знайдено" });

        var reviews = await db.Reviews
            .Where(r => r.ProductId == id)
            .OrderByDescending(r => r.CreatedAt)
            .Select(r => new
            {
                r.ReviewId,
                r.Rating,
                r.Comment,
                r.CreatedAt,
                Author = r.User.FirstName + " " + r.User.LastName.Substring(0, 1) + "."
            })
            .ToListAsync();

        var priceHistory = await db.PriceHistory
            .Where(h => h.ProductId == id)
            .OrderBy(h => h.ChangedAt)
            .Select(h => new { h.OldPrice, h.NewPrice, h.ChangedAt })
            .ToListAsync();

        return Ok(new { product, reviews, priceHistory });
    }

    // Фото, завантажене в БД адміністратором
    [HttpGet("products/{id:int}/image")]
    [ResponseCache(Duration = 3600)]
    public async Task<IActionResult> Image(int id)
    {
        var image = await db.ProductImages.AsNoTracking().FirstOrDefaultAsync(i => i.ProductId == id);
        return image is null ? NotFound() : File(image.Data, image.ContentType);
    }

    // Відгук: тригер у БД пропустить лише користувача, який отримав цей товар
    [Authorize]
    [HttpPost("products/{id:int}/reviews")]
    public async Task<IActionResult> AddReview(int id, ReviewDto dto)
    {
        db.Reviews.Add(new Review
        {
            ProductId = id,
            UserId = User.GetUserId(),
            Rating = dto.Rating,
            Comment = string.IsNullOrWhiteSpace(dto.Comment) ? null : dto.Comment.Trim()
        });
        await db.SaveChangesAsync();
        return StatusCode(StatusCodes.Status201Created);
    }
}
