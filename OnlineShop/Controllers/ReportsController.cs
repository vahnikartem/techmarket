using Microsoft.AspNetCore.Authorization;
using Microsoft.AspNetCore.Mvc;
using OnlineShop.Data;

namespace OnlineShop.Controllers;

// Аналітичні (інформаційно-пошукові) запити для адміністратора.
// Запити складні (віконні функції, ROLLUP, підзапити), тому виконуються як SQL.
[ApiController]
[Authorize(Policy = "Admin")]
[Route("api/admin/reports")]
public class ReportsController(SqlRunner sql) : ControllerBase
{
    private static readonly Dictionary<string, string> Reports = new()
    {
        ["summary"] = """
            SELECT COUNT(*) FILTER (WHERE status <> 'cancelled')                         AS orders,
                   COALESCE(SUM(total_amount) FILTER (WHERE status <> 'cancelled'), 0)   AS revenue,
                   ROUND(AVG(total_amount) FILTER (WHERE status <> 'cancelled'), 2)      AS avg_check,
                   COUNT(*) FILTER (WHERE status IN ('new', 'paid'))                      AS to_process,
                   (SELECT COUNT(*) FROM users WHERE role = 'customer')                   AS customers
              FROM orders
            """,

        ["monthly"] = """
            SELECT to_char(date_trunc('month', created_at), 'YYYY-MM') AS month,
                   COUNT(*)                    AS orders,
                   SUM(total_amount)           AS revenue,
                   ROUND(AVG(total_amount), 2) AS avg_check
              FROM orders
             WHERE status <> 'cancelled'
             GROUP BY 1
             ORDER BY 1
            """,

        ["top-products"] = """
            SELECT p.name,
                   SUM(oi.quantity)                 AS sold,
                   SUM(oi.quantity * oi.unit_price) AS revenue
              FROM order_items oi
              JOIN orders o   ON o.order_id = oi.order_id
              JOIN products p ON p.product_id = oi.product_id
             WHERE o.status <> 'cancelled'
             GROUP BY p.product_id, p.name
             ORDER BY revenue DESC
             LIMIT 10
            """,

        ["categories"] = """
            SELECT COALESCE(pc.name, 'УСЬОГО')            AS section,
                   COALESCE(c.name, '— разом по розділу') AS category,
                   SUM(oi.quantity)                       AS sold,
                   SUM(oi.quantity * oi.unit_price)       AS revenue
              FROM order_items oi
              JOIN orders o      ON o.order_id = oi.order_id AND o.status <> 'cancelled'
              JOIN products p    ON p.product_id = oi.product_id
              JOIN categories c  ON c.category_id = p.category_id
              JOIN categories pc ON pc.category_id = c.parent_id
             GROUP BY ROLLUP (pc.name, c.name)
             ORDER BY pc.name NULLS LAST, c.name NULLS LAST
            """,

        ["customers"] = """
            SELECT RANK() OVER (ORDER BY SUM(o.total_amount) DESC) AS place,
                   u.first_name || ' ' || u.last_name             AS customer,
                   u.email,
                   COUNT(o.order_id)                              AS orders,
                   SUM(o.total_amount)                            AS spent,
                   MAX(o.created_at)::date                        AS last_order
              FROM users u
              JOIN orders o ON o.user_id = u.user_id
             WHERE o.status <> 'cancelled'
             GROUP BY u.user_id
             ORDER BY place
            """,

        ["low-stock"] = """
            SELECT p.sku, p.name, i.quantity, i.updated_at
              FROM inventory i
              JOIN products p ON p.product_id = i.product_id
             WHERE i.quantity < 10 AND p.is_active
             ORDER BY i.quantity
            """,

        ["payments"] = """
            SELECT method, COUNT(*) AS payments, SUM(amount) AS amount
              FROM payments
             WHERE status = 'success'
             GROUP BY method
             ORDER BY payments DESC
            """,

        ["carriers"] = """
            SELECT carrier,
                   COUNT(*) AS shipments,
                   ROUND(AVG(EXTRACT(EPOCH FROM delivered_at - shipped_at) / 86400), 1) AS avg_days
              FROM shipments
             GROUP BY carrier
             ORDER BY shipments DESC
            """,

        ["never-sold"] = """
            SELECT p.sku, p.name, p.price, p.created_at::date AS added
              FROM products p
             WHERE p.is_active
               AND NOT EXISTS (SELECT 1 FROM order_items oi WHERE oi.product_id = p.product_id)
            """
    };

    [HttpGet("{name}")]
    public async Task<IActionResult> Get(string name)
    {
        if (!Reports.TryGetValue(name, out var query))
            return NotFound(new { error = "Невідомий звіт" });

        return Ok(await sql.QueryAsync(query));
    }
}
