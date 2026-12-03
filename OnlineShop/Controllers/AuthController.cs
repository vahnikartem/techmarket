using System.Security.Claims;
using Microsoft.AspNetCore.Authentication;
using Microsoft.AspNetCore.Authentication.Cookies;
using Microsoft.AspNetCore.Mvc;
using Microsoft.EntityFrameworkCore;
using OnlineShop.Data;
using OnlineShop.Dtos;
using OnlineShop.Models;

namespace OnlineShop.Controllers;

[ApiController]
[Route("api/auth")]
public class AuthController(ShopDbContext db) : ControllerBase
{
    // Пароль перевіряє сама БД: crypt(введений_пароль, збережений_хеш) = збережений_хеш (bcrypt, pgcrypto)
    [HttpPost("login")]
    public async Task<IActionResult> Login(LoginDto dto)
    {
        var user = await db.Users
            .FromSql($"SELECT * FROM users WHERE email = {dto.Email.Trim().ToLower()} AND password_hash = crypt({dto.Password}, password_hash)")
            .FirstOrDefaultAsync();

        if (user is null)
            return BadRequest(new { error = "Невірний email або пароль" });

        await SignInAsync(user);
        return Ok(ToProfile(user));
    }

    [HttpPost("register")]
    public async Task<IActionResult> Register(RegisterDto dto)
    {
        var email = dto.Email.Trim().ToLower();
        if (await db.Users.AnyAsync(u => u.Email == email))
            return BadRequest(new { error = "Користувач з таким email уже зареєстрований" });

        var phone = string.IsNullOrWhiteSpace(dto.Phone) ? null : dto.Phone.Trim();

        // хеш пароля обчислює PostgreSQL (bcrypt із випадковою «сіллю»)
        await db.Database.ExecuteSqlAsync($"""
            INSERT INTO users(email, password_hash, first_name, last_name, phone)
            VALUES ({email}, crypt({dto.Password}, gen_salt('bf', 10)), {dto.FirstName.Trim()}, {dto.LastName.Trim()}, {phone})
            """);

        var user = await db.Users.FirstAsync(u => u.Email == email);
        await SignInAsync(user);
        return Ok(ToProfile(user));
    }

    [HttpPost("logout")]
    public async Task<IActionResult> Logout()
    {
        await HttpContext.SignOutAsync(CookieAuthenticationDefaults.AuthenticationScheme);
        return NoContent();
    }

    [HttpGet("me")]
    public IActionResult Me()
    {
        if (User.Identity?.IsAuthenticated != true)
            return Ok(new { authenticated = false });

        return Ok(new
        {
            authenticated = true,
            userId = int.Parse(User.FindFirstValue(ClaimTypes.NameIdentifier)!),
            name = User.FindFirstValue(ClaimTypes.Name),
            email = User.FindFirstValue(ClaimTypes.Email),
            role = User.FindFirstValue(ClaimTypes.Role)
        });
    }

    private async Task SignInAsync(User user)
    {
        var claims = new List<Claim>
        {
            new(ClaimTypes.NameIdentifier, user.UserId.ToString()),
            new(ClaimTypes.Name, $"{user.FirstName} {user.LastName}"),
            new(ClaimTypes.Email, user.Email),
            new(ClaimTypes.Role, user.Role)
        };
        var identity = new ClaimsIdentity(claims, CookieAuthenticationDefaults.AuthenticationScheme);
        await HttpContext.SignInAsync(CookieAuthenticationDefaults.AuthenticationScheme, new ClaimsPrincipal(identity));
    }

    private static object ToProfile(User user) => new
    {
        authenticated = true,
        userId = user.UserId,
        name = $"{user.FirstName} {user.LastName}",
        email = user.Email,
        role = user.Role
    };
}
