-- =====================================================================
-- Скрипт 5. Перевірка бізнес-правил (тригерів і процедур)
-- Кожен тест виконується у транзакції, яка наприкінці відкочується,
-- тому дані в базі не змінюються.
-- =====================================================================
\set ON_ERROR_STOP off

-- Тест 1. Оформлення замовлення списує залишки і рахує суму
BEGIN;
SELECT quantity AS "Залишок AirPods до" FROM inventory WHERE product_id = 12;
INSERT INTO cart_items(user_id, product_id, quantity) VALUES (3, 12, 2), (3, 14, 1);
CALL sp_place_order(3, 3, 'card', NULL);
SELECT quantity AS "Залишок AirPods після" FROM inventory WHERE product_id = 12;
SELECT order_id, status, total_amount FROM orders ORDER BY order_id DESC LIMIT 1;
SELECT COUNT(*) AS "Позицій у кошику після оформлення" FROM cart_items WHERE user_id = 3;
ROLLBACK;

-- Тест 2. Продаж більшої кількості, ніж є на складі -> помилка, замовлення не створюється
BEGIN;
UPDATE inventory SET quantity = 1 WHERE product_id = 11;
INSERT INTO cart_items(user_id, product_id, quantity) VALUES (4, 11, 3);
CALL sp_place_order(4, 4, 'card', NULL);
ROLLBACK;

-- Тест 3. Скасування замовлення повертає товар на склад і оформлює повернення коштів
BEGIN;
SELECT o.order_id, o.status, oi.product_id, oi.quantity, i.quantity AS stock_before
  FROM orders o JOIN order_items oi USING (order_id) JOIN inventory i USING (product_id)
 WHERE o.status = 'paid' ORDER BY o.order_id LIMIT 1 \gset
UPDATE orders SET status = 'cancelled' WHERE order_id = :order_id;
SELECT :stock_before AS "Залишок до", quantity AS "Залишок після" FROM inventory WHERE product_id = :product_id;
SELECT status AS "Статус оплати" FROM payments WHERE order_id = :order_id;
ROLLBACK;

-- Тест 4. Недопустима зміна статусу (доставлене -> нове)
BEGIN;
UPDATE orders SET status = 'new' WHERE order_id = (SELECT MIN(order_id) FROM orders WHERE status = 'delivered');
ROLLBACK;

-- Тест 5. Відгук від користувача, який не купував товар
BEGIN;
INSERT INTO reviews(product_id, user_id, rating, comment) VALUES (31, 2, 5, 'Чудово!');
ROLLBACK;

-- Тест 6. Оформлення порожнього кошика
BEGIN;
CALL sp_place_order(12, 12, 'card', NULL);
ROLLBACK;

-- Тест 7. Зміна ціни фіксується в історії
BEGIN;
UPDATE products SET price = price * 0.9 WHERE sku = 'NB-001';
SELECT old_price, new_price FROM price_history ORDER BY history_id DESC LIMIT 1;
ROLLBACK;

-- Тест 8. Обмеження CHECK: від'ємна ціна та некоректна кількість у кошику
INSERT INTO products(sku, name, price, category_id) VALUES ('X-1', 'Тест', -5, 4);
INSERT INTO cart_items(user_id, product_id, quantity) VALUES (5, 1, 0);
