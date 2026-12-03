-- =====================================================================
-- Скрипт 2. Бізнес-логіка на рівні БД: функції, тригери, процедури, представлення
-- =====================================================================

-- =====================================================================
-- ТРИГЕРИ
-- =====================================================================

-- 1. Контроль і списання складських залишків при зміні позицій замовлення
CREATE OR REPLACE FUNCTION trg_order_items_stock() RETURNS TRIGGER AS $$
DECLARE
    v_available INTEGER;
    v_delta     INTEGER;
    v_status    VARCHAR(12);
BEGIN
    IF TG_OP = 'DELETE' THEN
        SELECT status INTO v_status FROM orders WHERE order_id = OLD.order_id;
        -- при скасуванні залишки вже повернуто тригером на orders
        IF v_status IS DISTINCT FROM 'cancelled' THEN
            UPDATE inventory SET quantity = quantity + OLD.quantity WHERE product_id = OLD.product_id;
        END IF;
        RETURN OLD;
    END IF;

    -- ціна фіксується автоматично, якщо не передана явно
    IF NEW.unit_price IS NULL THEN
        SELECT price INTO NEW.unit_price FROM products WHERE product_id = NEW.product_id;
    END IF;

    v_delta := NEW.quantity - CASE WHEN TG_OP = 'UPDATE' THEN OLD.quantity ELSE 0 END;

    -- блокування рядка складу, щоб паралельні замовлення не продали один товар двічі
    SELECT quantity INTO v_available FROM inventory WHERE product_id = NEW.product_id FOR UPDATE;

    IF v_available IS NULL THEN
        RAISE EXCEPTION 'Товар % відсутній на складі', NEW.product_id;
    ELSIF v_available < v_delta THEN
        RAISE EXCEPTION 'Недостатньо товару % на складі: доступно %, потрібно %',
                        NEW.product_id, v_available, v_delta;
    END IF;

    UPDATE inventory SET quantity = quantity - v_delta WHERE product_id = NEW.product_id;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER order_items_stock_trg
    BEFORE INSERT OR UPDATE OF quantity OR DELETE ON order_items
    FOR EACH ROW EXECUTE FUNCTION trg_order_items_stock();


-- 2. Автоматичний перерахунок суми замовлення
CREATE OR REPLACE FUNCTION trg_order_items_total() RETURNS TRIGGER AS $$
DECLARE
    v_order_id INTEGER := COALESCE(NEW.order_id, OLD.order_id);
BEGIN
    UPDATE orders
       SET total_amount = (SELECT COALESCE(SUM(quantity * unit_price), 0)
                             FROM order_items WHERE order_id = v_order_id),
           updated_at   = CURRENT_TIMESTAMP
     WHERE order_id = v_order_id;
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER order_items_total_trg
    AFTER INSERT OR UPDATE OR DELETE ON order_items
    FOR EACH ROW EXECUTE FUNCTION trg_order_items_total();


-- 3. Контроль життєвого циклу замовлення
--    new -> paid | cancelled;  paid -> shipped | cancelled;  shipped -> delivered
CREATE OR REPLACE FUNCTION trg_orders_status() RETURNS TRIGGER AS $$
BEGIN
    IF NEW.status = OLD.status THEN
        RETURN NEW;
    END IF;

    IF NOT (   (OLD.status = 'new'     AND NEW.status IN ('paid', 'cancelled'))
            OR (OLD.status = 'paid'    AND NEW.status IN ('shipped', 'cancelled'))
            OR (OLD.status = 'shipped' AND NEW.status = 'delivered')) THEN
        RAISE EXCEPTION 'Недопустима зміна статусу замовлення %: % -> %',
                        OLD.order_id, OLD.status, NEW.status;
    END IF;

    IF NEW.status = 'cancelled' THEN
        -- повернення товарів на склад
        UPDATE inventory i
           SET quantity = i.quantity + oi.quantity
          FROM order_items oi
         WHERE oi.order_id = OLD.order_id AND i.product_id = oi.product_id;
        -- повернення коштів, якщо оплата пройшла
        UPDATE payments SET status = 'refunded'
         WHERE order_id = OLD.order_id AND status = 'success';
        UPDATE payments SET status = 'failed'
         WHERE order_id = OLD.order_id AND status = 'pending';
    END IF;

    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER orders_status_trg
    BEFORE UPDATE OF status ON orders
    FOR EACH ROW EXECUTE FUNCTION trg_orders_status();


-- 4. Журнал змін цін
CREATE OR REPLACE FUNCTION trg_products_price_history() RETURNS TRIGGER AS $$
BEGIN
    INSERT INTO price_history(product_id, old_price, new_price)
    VALUES (OLD.product_id, OLD.price, NEW.price);
    RETURN NULL;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER products_price_history_trg
    AFTER UPDATE OF price ON products
    FOR EACH ROW WHEN (OLD.price IS DISTINCT FROM NEW.price)
    EXECUTE FUNCTION trg_products_price_history();


-- 5. Відгук може залишити лише покупець, який отримав товар
CREATE OR REPLACE FUNCTION trg_reviews_verified_purchase() RETURNS TRIGGER AS $$
BEGIN
    IF NOT EXISTS (SELECT 1
                     FROM orders o
                     JOIN order_items oi ON oi.order_id = o.order_id
                    WHERE o.user_id = NEW.user_id
                      AND oi.product_id = NEW.product_id
                      AND o.status = 'delivered') THEN
        RAISE EXCEPTION 'Користувач % не купував товар % або ще не отримав його',
                        NEW.user_id, NEW.product_id;
    END IF;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER reviews_verified_purchase_trg
    BEFORE INSERT ON reviews
    FOR EACH ROW EXECUTE FUNCTION trg_reviews_verified_purchase();


-- 6. Оновлення часу зміни залишків
CREATE OR REPLACE FUNCTION trg_touch_updated_at() RETURNS TRIGGER AS $$
BEGIN
    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$ LANGUAGE plpgsql;

CREATE TRIGGER inventory_touch_trg
    BEFORE UPDATE ON inventory
    FOR EACH ROW EXECUTE FUNCTION trg_touch_updated_at();


-- =====================================================================
-- ФУНКЦІЇ
-- =====================================================================

-- Середній рейтинг товару
CREATE OR REPLACE FUNCTION fn_product_rating(p_product_id INTEGER) RETURNS NUMERIC AS $$
    SELECT ROUND(AVG(rating), 2) FROM reviews WHERE product_id = p_product_id;
$$ LANGUAGE sql STABLE;


-- Пошук товарів у каталозі: текст + категорія (разом з підкатегоріями) + діапазон цін
CREATE OR REPLACE FUNCTION fn_search_products(
    p_query       TEXT    DEFAULT NULL,
    p_category_id INTEGER DEFAULT NULL,
    p_min_price   NUMERIC DEFAULT NULL,
    p_max_price   NUMERIC DEFAULT NULL,
    p_in_stock    BOOLEAN DEFAULT FALSE
) RETURNS TABLE (
    product_id INTEGER, name VARCHAR, category VARCHAR, brand VARCHAR,
    price NUMERIC, stock INTEGER, rating NUMERIC
) AS $$
    WITH RECURSIVE cat_tree AS (
        SELECT c.category_id FROM categories c WHERE c.category_id = p_category_id
        UNION ALL
        SELECT c.category_id FROM categories c JOIN cat_tree t ON c.parent_id = t.category_id
    )
    SELECT p.product_id, p.name, c.name, b.name, p.price, i.quantity, fn_product_rating(p.product_id)
      FROM products p
      JOIN categories c      ON c.category_id = p.category_id
      LEFT JOIN brands b     ON b.brand_id = p.brand_id
      LEFT JOIN inventory i  ON i.product_id = p.product_id
     WHERE p.is_active
       AND (p_query IS NULL OR p.name ILIKE '%' || p_query || '%')
       AND (p_category_id IS NULL OR p.category_id IN (SELECT category_id FROM cat_tree))
       AND (p_min_price IS NULL OR p.price >= p_min_price)
       AND (p_max_price IS NULL OR p.price <= p_max_price)
       AND (NOT p_in_stock OR COALESCE(i.quantity, 0) > 0)
     ORDER BY p.price;
$$ LANGUAGE sql STABLE;


-- =====================================================================
-- ПРОЦЕДУРИ (виконуються як одна транзакція)
-- =====================================================================

-- Оформлення замовлення з кошика
CREATE OR REPLACE PROCEDURE sp_place_order(
    p_user_id    INTEGER,
    p_address_id INTEGER,
    p_method     VARCHAR,
    INOUT p_order_id INTEGER DEFAULT NULL
) AS $$
BEGIN
    IF NOT EXISTS (SELECT 1 FROM cart_items WHERE user_id = p_user_id) THEN
        RAISE EXCEPTION 'Кошик користувача % порожній', p_user_id;
    END IF;

    IF NOT EXISTS (SELECT 1 FROM addresses WHERE address_id = p_address_id AND user_id = p_user_id) THEN
        RAISE EXCEPTION 'Адреса % не належить користувачу %', p_address_id, p_user_id;
    END IF;

    INSERT INTO orders(user_id, address_id) VALUES (p_user_id, p_address_id)
    RETURNING order_id INTO p_order_id;

    -- тригери перевірять наявність, спишуть залишки й порахують суму;
    -- якщо хоч одного товару не вистачить, відкотиться все замовлення
    INSERT INTO order_items(order_id, product_id, quantity, unit_price)
    SELECT p_order_id, c.product_id, c.quantity, p.price
      FROM cart_items c JOIN products p ON p.product_id = c.product_id
     WHERE c.user_id = p_user_id;

    INSERT INTO payments(order_id, amount, method)
    SELECT p_order_id, total_amount, p_method FROM orders WHERE order_id = p_order_id;

    DELETE FROM cart_items WHERE user_id = p_user_id;
END;
$$ LANGUAGE plpgsql;


-- Підтвердження оплати
CREATE OR REPLACE PROCEDURE sp_pay_order(p_order_id INTEGER) AS $$
BEGIN
    UPDATE payments SET status = 'success', paid_at = CURRENT_TIMESTAMP
     WHERE order_id = p_order_id AND status = 'pending';
    IF NOT FOUND THEN
        RAISE EXCEPTION 'Для замовлення % немає очікуваної оплати', p_order_id;
    END IF;
    UPDATE orders SET status = 'paid' WHERE order_id = p_order_id;
END;
$$ LANGUAGE plpgsql;


-- Відправлення замовлення
CREATE OR REPLACE PROCEDURE sp_ship_order(p_order_id INTEGER, p_carrier VARCHAR, p_tracking VARCHAR) AS $$
BEGIN
    UPDATE orders SET status = 'shipped' WHERE order_id = p_order_id;
    INSERT INTO shipments(order_id, carrier, tracking_number) VALUES (p_order_id, p_carrier, p_tracking);
END;
$$ LANGUAGE plpgsql;


-- Підтвердження доставки
CREATE OR REPLACE PROCEDURE sp_deliver_order(p_order_id INTEGER) AS $$
BEGIN
    UPDATE orders SET status = 'delivered' WHERE order_id = p_order_id;
    UPDATE shipments SET delivered_at = CURRENT_TIMESTAMP WHERE order_id = p_order_id;
END;
$$ LANGUAGE plpgsql;


-- Поповнення складу
CREATE OR REPLACE PROCEDURE sp_restock(p_product_id INTEGER, p_quantity INTEGER) AS $$
BEGIN
    IF p_quantity <= 0 THEN
        RAISE EXCEPTION 'Кількість поповнення має бути додатною';
    END IF;
    INSERT INTO inventory(product_id, quantity) VALUES (p_product_id, p_quantity)
    ON CONFLICT (product_id) DO UPDATE SET quantity = inventory.quantity + EXCLUDED.quantity;
END;
$$ LANGUAGE plpgsql;


-- =====================================================================
-- ПРЕДСТАВЛЕННЯ
-- =====================================================================

-- Каталог товарів для вітрини
CREATE OR REPLACE VIEW v_catalog AS
SELECT p.product_id,
       p.sku,
       p.name,
       p.description,
       p.category_id,
       c.parent_id                     AS parent_category_id,
       p.brand_id,
       p.created_at,
       c.name                          AS category,
       pc.name                         AS parent_category,
       b.name                          AS brand,
       p.price,
       COALESCE(i.quantity, 0)         AS stock,
       p.image_url,
       p.image_credit,
       EXISTS (SELECT 1 FROM product_images pi WHERE pi.product_id = p.product_id) AS has_image,
       ROUND(AVG(r.rating), 2)         AS rating,
       COUNT(r.review_id)              AS reviews_count
  FROM products p
  JOIN categories c       ON c.category_id = p.category_id
  LEFT JOIN categories pc ON pc.category_id = c.parent_id
  LEFT JOIN brands b      ON b.brand_id = p.brand_id
  LEFT JOIN inventory i   ON i.product_id = p.product_id
  LEFT JOIN reviews r     ON r.product_id = p.product_id
 WHERE p.is_active
 GROUP BY p.product_id, c.category_id, pc.name, b.name, i.quantity;


-- Деталі замовлень для адміністратора
CREATE OR REPLACE VIEW v_order_details AS
SELECT o.order_id,
       o.created_at,
       o.status,
       u.first_name || ' ' || u.last_name AS customer,
       u.email,
       a.city || ', ' || a.street         AS address,
       o.total_amount,
       pay.method                         AS payment_method,
       pay.status                         AS payment_status,
       s.carrier,
       s.tracking_number
  FROM orders o
  JOIN users u          ON u.user_id = o.user_id
  JOIN addresses a      ON a.address_id = o.address_id
  LEFT JOIN payments pay ON pay.order_id = o.order_id
  LEFT JOIN shipments s  ON s.order_id = o.order_id;
