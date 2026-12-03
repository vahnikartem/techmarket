-- =====================================================================
-- Скрипт 4. Інформаційно-пошукові запити (розділ 4.3.3)
-- =====================================================================

-- 1. Пошук у каталозі: смартфони (з підкатегоріями) від 10 000 до 30 000 грн, лише в наявності
SELECT * FROM fn_search_products(p_category_id => 4, p_min_price => 10000, p_max_price => 30000, p_in_stock => TRUE);

-- 2. Повнотекстовий пошук за частиною назви (використовує GIN-індекс pg_trgm)
SELECT product_id, name, price FROM products WHERE name ILIKE '%galaxy%' AND is_active;

-- 3. Усі товари розділу «Електроніка» разом з підкатегоріями (рекурсивний запит)
WITH RECURSIVE tree AS (
    SELECT category_id, name, 1 AS level FROM categories WHERE name = 'Електроніка'
    UNION ALL
    SELECT c.category_id, c.name, t.level + 1 FROM categories c JOIN tree t ON c.parent_id = t.category_id
)
SELECT t.name AS category, COUNT(p.product_id) AS products, MIN(p.price) AS min_price, MAX(p.price) AS max_price
  FROM tree t LEFT JOIN products p ON p.category_id = t.category_id AND p.is_active
 GROUP BY t.name, t.level
 ORDER BY t.level, t.name;

-- 4. Історія замовлень конкретного клієнта
SELECT o.order_id, o.created_at::date AS date, o.status, o.total_amount,
       COUNT(oi.product_id) AS positions
  FROM orders o JOIN order_items oi ON oi.order_id = o.order_id
 WHERE o.user_id = (SELECT user_id FROM users WHERE email = 'o.kovalenko@gmail.com')
 GROUP BY o.order_id
 ORDER BY o.created_at DESC;

-- 5. Склад конкретного замовлення (чек)
SELECT p.name, oi.quantity, oi.unit_price, oi.quantity * oi.unit_price AS subtotal
  FROM order_items oi JOIN products p ON p.product_id = oi.product_id
 WHERE oi.order_id = 1;

-- 6. Топ-5 товарів за виручкою (скасовані замовлення не враховуються)
SELECT p.name, SUM(oi.quantity) AS sold, SUM(oi.quantity * oi.unit_price) AS revenue
  FROM order_items oi
  JOIN orders o   ON o.order_id = oi.order_id
  JOIN products p ON p.product_id = oi.product_id
 WHERE o.status <> 'cancelled'
 GROUP BY p.product_id, p.name
 ORDER BY revenue DESC
 LIMIT 5;

-- 7. Динаміка продажів за місяцями: кількість замовлень, виручка, середній чек
SELECT to_char(date_trunc('month', created_at), 'YYYY-MM') AS month,
       COUNT(*)                     AS orders,
       SUM(total_amount)            AS revenue,
       ROUND(AVG(total_amount), 2)  AS avg_check
  FROM orders
 WHERE status <> 'cancelled'
 GROUP BY 1
 ORDER BY 1;

-- 8. Продажі за розділами каталогу з проміжними підсумками (ROLLUP)
SELECT COALESCE(pc.name, 'УСЬОГО')           AS section,
       COALESCE(c.name, '— разом по розділу') AS category,
       SUM(oi.quantity * oi.unit_price)        AS revenue
  FROM order_items oi
  JOIN orders o       ON o.order_id = oi.order_id AND o.status <> 'cancelled'
  JOIN products p     ON p.product_id = oi.product_id
  JOIN categories c   ON c.category_id = p.category_id
  JOIN categories pc  ON pc.category_id = c.parent_id
 GROUP BY ROLLUP (pc.name, c.name)
 ORDER BY pc.name NULLS LAST, c.name NULLS LAST;

-- 9. Рейтинг клієнтів за сумою покупок (віконна функція RANK)
SELECT RANK() OVER (ORDER BY SUM(o.total_amount) DESC) AS place,
       u.first_name || ' ' || u.last_name             AS customer,
       COUNT(o.order_id)                              AS orders,
       SUM(o.total_amount)                            AS spent
  FROM users u JOIN orders o ON o.user_id = u.user_id
 WHERE o.status <> 'cancelled'
 GROUP BY u.user_id
 ORDER BY place
 LIMIT 10;

-- 10. Товари, що закінчуються на складі (менше 10 шт.)
SELECT p.sku, p.name, i.quantity, i.updated_at
  FROM inventory i JOIN products p ON p.product_id = i.product_id
 WHERE i.quantity < 10 AND p.is_active
 ORDER BY i.quantity;

-- 11. Найкраще оцінені товари (щонайменше 3 відгуки)
SELECT name, brand, rating, reviews_count
  FROM v_catalog
 WHERE reviews_count >= 3
 ORDER BY rating DESC, reviews_count DESC
 LIMIT 10;

-- 12. Товари, які жодного разу не купували
SELECT p.sku, p.name, p.price
  FROM products p
 WHERE p.is_active
   AND NOT EXISTS (SELECT 1 FROM order_items oi WHERE oi.product_id = p.product_id);

-- 13. Оплачені замовлення, які не відправлені понад 2 доби (контроль роботи складу)
SELECT order_id, customer, created_at, total_amount
  FROM v_order_details
 WHERE status = 'paid' AND created_at < now() - interval '2 days';

-- 14. Популярність способів оплати та служб доставки
SELECT method, COUNT(*) AS payments, SUM(amount) AS amount
  FROM payments WHERE status = 'success'
 GROUP BY method ORDER BY payments DESC;

SELECT carrier, COUNT(*) AS shipments,
       ROUND(AVG(EXTRACT(EPOCH FROM delivered_at - shipped_at) / 86400), 1) AS avg_days
  FROM shipments GROUP BY carrier ORDER BY shipments DESC;

-- 15. Історія змін цін товару
SELECT p.name, h.old_price, h.new_price,
       ROUND((h.new_price - h.old_price) / h.old_price * 100, 1) AS change_pct,
       h.changed_at::date
  FROM price_history h JOIN products p ON p.product_id = h.product_id
 ORDER BY h.changed_at DESC;
