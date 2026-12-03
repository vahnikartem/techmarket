-- =====================================================================
-- Курсова робота: Інформаційна система «Онлайн-магазин»
-- Скрипт 1. Фізична модель бази даних (PostgreSQL 16)
-- Автор: Вахник Артем Олександрович, ІПЗ-31
-- =====================================================================

CREATE EXTENSION IF NOT EXISTS pg_trgm;    -- пошук товарів за частиною назви
CREATE EXTENSION IF NOT EXISTS pgcrypto;   -- хешування паролів (bcrypt)

-- ---------------------------------------------------------------------
-- 1. Користувачі (клієнти та адміністратори)
-- ---------------------------------------------------------------------
CREATE TABLE users (
    user_id        SERIAL       CONSTRAINT users_pk PRIMARY KEY,
    email          VARCHAR(100) NOT NULL CONSTRAINT users_email_uq UNIQUE,
    password_hash  VARCHAR(255) NOT NULL,
    first_name     VARCHAR(50)  NOT NULL,
    last_name      VARCHAR(50)  NOT NULL,
    phone          VARCHAR(20)  CONSTRAINT users_phone_uq UNIQUE,
    role           VARCHAR(10)  NOT NULL DEFAULT 'customer'
                   CONSTRAINT users_role_chk CHECK (role IN ('customer', 'admin')),
    created_at     TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT users_email_chk CHECK (email LIKE '%_@_%._%')
);

-- ---------------------------------------------------------------------
-- 2. Адреси доставки (у користувача може бути кілька адрес)
-- ---------------------------------------------------------------------
CREATE TABLE addresses (
    address_id   SERIAL       CONSTRAINT addresses_pk PRIMARY KEY,
    user_id      INTEGER      NOT NULL
                 CONSTRAINT addresses_user_fk REFERENCES users(user_id) ON DELETE CASCADE,
    city         VARCHAR(60)  NOT NULL,
    street       VARCHAR(120) NOT NULL,
    postal_code  VARCHAR(10),
    is_default   BOOLEAN      NOT NULL DEFAULT FALSE
);
-- у кожного користувача не більше однієї адреси за замовчуванням
CREATE UNIQUE INDEX addresses_one_default_uq ON addresses(user_id) WHERE is_default;

-- ---------------------------------------------------------------------
-- 3. Категорії товарів (ієрархія: категорія -> підкатегорія)
-- ---------------------------------------------------------------------
CREATE TABLE categories (
    category_id  SERIAL      CONSTRAINT categories_pk PRIMARY KEY,
    name         VARCHAR(60) NOT NULL CONSTRAINT categories_name_uq UNIQUE,
    parent_id    INTEGER
                 CONSTRAINT categories_parent_fk REFERENCES categories(category_id) ON DELETE RESTRICT,
    CONSTRAINT categories_not_self_chk CHECK (parent_id IS NULL OR parent_id <> category_id)
);

-- ---------------------------------------------------------------------
-- 4. Бренди (виробники)
-- ---------------------------------------------------------------------
CREATE TABLE brands (
    brand_id  SERIAL      CONSTRAINT brands_pk PRIMARY KEY,
    name      VARCHAR(60) NOT NULL CONSTRAINT brands_name_uq UNIQUE,
    country   VARCHAR(60)
);

-- ---------------------------------------------------------------------
-- 5. Товари
-- ---------------------------------------------------------------------
CREATE TABLE products (
    product_id   SERIAL         CONSTRAINT products_pk PRIMARY KEY,
    sku          VARCHAR(20)    NOT NULL CONSTRAINT products_sku_uq UNIQUE,
    name         VARCHAR(150)   NOT NULL,
    description  TEXT,
    price        NUMERIC(10,2)  NOT NULL CONSTRAINT products_price_chk CHECK (price > 0),
    category_id  INTEGER        NOT NULL
                 CONSTRAINT products_category_fk REFERENCES categories(category_id) ON DELETE RESTRICT,
    brand_id     INTEGER
                 CONSTRAINT products_brand_fk REFERENCES brands(brand_id) ON DELETE SET NULL,
    is_active    BOOLEAN        NOT NULL DEFAULT TRUE,
    image_url    VARCHAR(500),                -- посилання на зовнішнє фото
    image_credit VARCHAR(200),                -- джерело та ліцензія фото
    created_at   TIMESTAMP      NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------------------
-- 6. Складські залишки (зв'язок 1:1 з товаром)
-- ---------------------------------------------------------------------
CREATE TABLE inventory (
    product_id  INTEGER    CONSTRAINT inventory_pk PRIMARY KEY
                CONSTRAINT inventory_product_fk REFERENCES products(product_id) ON DELETE CASCADE,
    quantity    INTEGER    NOT NULL DEFAULT 0 CONSTRAINT inventory_qty_chk CHECK (quantity >= 0),
    updated_at  TIMESTAMP  NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------------------
-- 6а. Фото товару, завантажене адміністратором (зберігається в БД, 1:1 з товаром)
-- ---------------------------------------------------------------------
CREATE TABLE product_images (
    product_id    INTEGER      CONSTRAINT product_images_pk PRIMARY KEY
                  CONSTRAINT product_images_product_fk REFERENCES products(product_id) ON DELETE CASCADE,
    content_type  VARCHAR(50)  NOT NULL
                  CONSTRAINT product_images_type_chk CHECK (content_type IN ('image/jpeg', 'image/png', 'image/webp', 'image/gif')),
    data          BYTEA        NOT NULL
                  CONSTRAINT product_images_size_chk CHECK (octet_length(data) BETWEEN 1 AND 2097152),   -- до 2 МБ
    uploaded_at   TIMESTAMP    NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------------------
-- 7. Кошик (асоціативна таблиця користувач <-> товар)
-- ---------------------------------------------------------------------
CREATE TABLE cart_items (
    user_id     INTEGER   NOT NULL
                CONSTRAINT cart_user_fk REFERENCES users(user_id) ON DELETE CASCADE,
    product_id  INTEGER   NOT NULL
                CONSTRAINT cart_product_fk REFERENCES products(product_id) ON DELETE CASCADE,
    quantity    INTEGER   NOT NULL CONSTRAINT cart_qty_chk CHECK (quantity BETWEEN 1 AND 99),
    added_at    TIMESTAMP NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT cart_items_pk PRIMARY KEY (user_id, product_id)
);

-- ---------------------------------------------------------------------
-- 8. Замовлення
-- ---------------------------------------------------------------------
CREATE TABLE orders (
    order_id      SERIAL         CONSTRAINT orders_pk PRIMARY KEY,
    user_id       INTEGER        NOT NULL
                  CONSTRAINT orders_user_fk REFERENCES users(user_id) ON DELETE RESTRICT,
    address_id    INTEGER        NOT NULL
                  CONSTRAINT orders_address_fk REFERENCES addresses(address_id) ON DELETE RESTRICT,
    status        VARCHAR(12)    NOT NULL DEFAULT 'new'
                  CONSTRAINT orders_status_chk
                  CHECK (status IN ('new', 'paid', 'shipped', 'delivered', 'cancelled')),
    total_amount  NUMERIC(12,2)  NOT NULL DEFAULT 0 CONSTRAINT orders_total_chk CHECK (total_amount >= 0),
    created_at    TIMESTAMP      NOT NULL DEFAULT CURRENT_TIMESTAMP,
    updated_at    TIMESTAMP      NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------------------
-- 9. Позиції замовлення (ціна фіксується на момент покупки)
-- ---------------------------------------------------------------------
CREATE TABLE order_items (
    order_id    INTEGER        NOT NULL
                CONSTRAINT order_items_order_fk REFERENCES orders(order_id) ON DELETE CASCADE,
    product_id  INTEGER        NOT NULL
                CONSTRAINT order_items_product_fk REFERENCES products(product_id) ON DELETE RESTRICT,
    quantity    INTEGER        NOT NULL CONSTRAINT order_items_qty_chk CHECK (quantity > 0),
    unit_price  NUMERIC(10,2)  NOT NULL CONSTRAINT order_items_price_chk CHECK (unit_price > 0),
    CONSTRAINT order_items_pk PRIMARY KEY (order_id, product_id)
);

-- ---------------------------------------------------------------------
-- 10. Оплати (одне замовлення -> одна оплата)
-- ---------------------------------------------------------------------
CREATE TABLE payments (
    payment_id  SERIAL         CONSTRAINT payments_pk PRIMARY KEY,
    order_id    INTEGER        NOT NULL CONSTRAINT payments_order_uq UNIQUE
                CONSTRAINT payments_order_fk REFERENCES orders(order_id) ON DELETE CASCADE,
    amount      NUMERIC(12,2)  NOT NULL CONSTRAINT payments_amount_chk CHECK (amount >= 0),
    method      VARCHAR(12)    NOT NULL
                CONSTRAINT payments_method_chk CHECK (method IN ('card', 'cash', 'google_pay', 'apple_pay')),
    status      VARCHAR(10)    NOT NULL DEFAULT 'pending'
                CONSTRAINT payments_status_chk CHECK (status IN ('pending', 'success', 'failed', 'refunded')),
    paid_at     TIMESTAMP,
    CONSTRAINT payments_paid_at_chk CHECK (status <> 'success' OR paid_at IS NOT NULL)
);

-- ---------------------------------------------------------------------
-- 11. Доставки
-- ---------------------------------------------------------------------
CREATE TABLE shipments (
    shipment_id      SERIAL      CONSTRAINT shipments_pk PRIMARY KEY,
    order_id         INTEGER     NOT NULL CONSTRAINT shipments_order_uq UNIQUE
                     CONSTRAINT shipments_order_fk REFERENCES orders(order_id) ON DELETE CASCADE,
    carrier          VARCHAR(30) NOT NULL
                     CONSTRAINT shipments_carrier_chk CHECK (carrier IN ('Нова пошта', 'Укрпошта', 'Meest')),
    tracking_number  VARCHAR(30) CONSTRAINT shipments_tracking_uq UNIQUE,
    shipped_at       TIMESTAMP   NOT NULL DEFAULT CURRENT_TIMESTAMP,
    delivered_at     TIMESTAMP,
    CONSTRAINT shipments_dates_chk CHECK (delivered_at IS NULL OR delivered_at >= shipped_at)
);

-- ---------------------------------------------------------------------
-- 12. Відгуки (один відгук користувача на один товар)
-- ---------------------------------------------------------------------
CREATE TABLE reviews (
    review_id   SERIAL     CONSTRAINT reviews_pk PRIMARY KEY,
    product_id  INTEGER    NOT NULL
                CONSTRAINT reviews_product_fk REFERENCES products(product_id) ON DELETE CASCADE,
    user_id     INTEGER    NOT NULL
                CONSTRAINT reviews_user_fk REFERENCES users(user_id) ON DELETE CASCADE,
    rating      SMALLINT   NOT NULL CONSTRAINT reviews_rating_chk CHECK (rating BETWEEN 1 AND 5),
    comment     TEXT,
    created_at  TIMESTAMP  NOT NULL DEFAULT CURRENT_TIMESTAMP,
    CONSTRAINT reviews_user_product_uq UNIQUE (product_id, user_id)
);

-- ---------------------------------------------------------------------
-- 13. Історія змін цін (заповнюється тригером)
-- ---------------------------------------------------------------------
CREATE TABLE price_history (
    history_id  SERIAL         CONSTRAINT price_history_pk PRIMARY KEY,
    product_id  INTEGER        NOT NULL
                CONSTRAINT price_history_product_fk REFERENCES products(product_id) ON DELETE CASCADE,
    old_price   NUMERIC(10,2)  NOT NULL,
    new_price   NUMERIC(10,2)  NOT NULL,
    changed_at  TIMESTAMP      NOT NULL DEFAULT CURRENT_TIMESTAMP
);

-- ---------------------------------------------------------------------
-- Індекси для типових запитів
-- ---------------------------------------------------------------------
CREATE INDEX products_category_idx    ON products(category_id);
CREATE INDEX products_brand_idx       ON products(brand_id);
CREATE INDEX products_price_idx       ON products(price) WHERE is_active;          -- частковий: лише активні
CREATE INDEX products_name_trgm_idx   ON products USING GIN (name gin_trgm_ops);   -- пошук ILIKE '%...%'
CREATE INDEX orders_user_created_idx  ON orders(user_id, created_at DESC);         -- історія замовлень клієнта
CREATE INDEX orders_open_idx          ON orders(status) WHERE status IN ('new', 'paid');
CREATE INDEX order_items_product_idx  ON order_items(product_id);                  -- статистика продажів
CREATE INDEX reviews_product_idx      ON reviews(product_id);
CREATE INDEX addresses_user_idx       ON addresses(user_id);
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
-- =====================================================================
-- Скрипт 3. Тестові дані
-- Замовлення створюються через процедури (кошик -> sp_place_order -> оплата -> доставка),
-- тому всі тригери спрацьовують так само, як у реальній роботі системи.
-- =====================================================================

-- ---------------------------------------------------------------------
-- Категорії (2 рівні)
-- ---------------------------------------------------------------------
INSERT INTO categories(name, parent_id) VALUES
    ('Електроніка', NULL),          -- 1
    ('Побутова техніка', NULL),     -- 2
    ('Спорт і відпочинок', NULL),   -- 3
    ('Смартфони', 1),               -- 4
    ('Ноутбуки', 1),                -- 5
    ('Навушники', 1),               -- 6
    ('Кавоварки', 2),               -- 7
    ('Пилососи', 2),                -- 8
    ('Фітнес', 3),                  -- 9
    ('Туризм', 3);                  -- 10

-- ---------------------------------------------------------------------
-- Бренди
-- ---------------------------------------------------------------------
INSERT INTO brands(name, country) VALUES
    ('Apple', 'США'), ('Samsung', 'Південна Корея'), ('Xiaomi', 'Китай'),
    ('Lenovo', 'Китай'), ('ASUS', 'Тайвань'), ('Sony', 'Японія'),
    ('JBL', 'США'), ('De''Longhi', 'Італія'), ('Philips', 'Нідерланди'),
    ('Dyson', 'Велика Британія'), ('Decathlon', 'Франція'), ('Tramp', 'Україна');

-- ---------------------------------------------------------------------
-- Товари
-- ---------------------------------------------------------------------
INSERT INTO products(sku, name, description, price, category_id, brand_id) VALUES
    ('PH-001', 'Apple iPhone 15 128GB Black',          'Смартфон 6.1", A16 Bionic, камера 48 Мп',            37999.00, 4, 1),
    ('PH-002', 'Apple iPhone 15 Pro 256GB Titanium',    'Смартфон 6.1", A17 Pro, титановий корпус',           54999.00, 4, 1),
    ('PH-003', 'Samsung Galaxy S24 8/256GB',            'Смартфон 6.2", Exynos 2400, AMOLED 120 Гц',          35999.00, 4, 2),
    ('PH-004', 'Samsung Galaxy A55 8/128GB',            'Смартфон 6.6", Super AMOLED, 5000 мА·год',           16499.00, 4, 2),
    ('PH-005', 'Xiaomi Redmi Note 13 Pro 8/256GB',      'Смартфон 6.67", камера 200 Мп',                      12999.00, 4, 3),
    ('PH-006', 'Xiaomi 14T 12/256GB',                   'Смартфон 6.67", Dimensity 8300-Ultra',               21999.00, 4, 3),
    ('NB-001', 'Apple MacBook Air 13 M3 8/256GB',       'Ноутбук 13.6", Apple M3, 18 год автономності',       49999.00, 5, 1),
    ('NB-002', 'Lenovo IdeaPad Slim 5 16 Ryzen 7',      'Ноутбук 16", Ryzen 7 7730U, 16 ГБ, SSD 512 ГБ',      31999.00, 5, 4),
    ('NB-003', 'Lenovo Legion 5 RTX 4060',              'Ігровий ноутбук 15.6", 165 Гц, RTX 4060',            54999.00, 5, 4),
    ('NB-004', 'ASUS Vivobook 15 i5',                   'Ноутбук 15.6", Core i5-1235U, 16 ГБ',                22999.00, 5, 5),
    ('NB-005', 'ASUS ROG Strix G16',                    'Ігровий ноутбук 16", Core i7, RTX 4070',             69999.00, 5, 5),
    ('HP-001', 'Apple AirPods Pro 2',                   'Бездротові навушники з активним шумозаглушенням',     9999.00, 6, 1),
    ('HP-002', 'Sony WH-1000XM5',                       'Повнорозмірні навушники, ANC, 30 год роботи',        13999.00, 6, 6),
    ('HP-003', 'JBL Tune 520BT',                        'Накладні бездротові навушники',                       1999.00, 6, 7),
    ('HP-004', 'Samsung Galaxy Buds2 Pro',              'TWS-навушники з ANC',                                 6499.00, 6, 2),
    ('HP-005', 'Xiaomi Redmi Buds 5',                   'TWS-навушники, 40 год з кейсом',                      1299.00, 6, 3),
    ('CM-001', 'De''Longhi Magnifica S ECAM 22.110',    'Автоматична кавомашина, капучинатор',                14999.00, 7, 8),
    ('CM-002', 'De''Longhi Dedica EC 685',              'Ріжкова кавоварка, 15 бар',                           8499.00, 7, 8),
    ('CM-003', 'Philips EP2231/40 LatteGo',             'Автоматична кавомашина, система LatteGo',            17999.00, 7, 9),
    ('VC-001', 'Dyson V15 Detect Absolute',             'Бездротовий пилосос з лазерним підсвічуванням',      32999.00, 8, 10),
    ('VC-002', 'Xiaomi Robot Vacuum S10',               'Робот-пилосос з вологим прибиранням',                 8999.00, 8, 3),
    ('VC-003', 'Philips 3000 Series XC3133',            'Бездротовий вертикальний пилосос',                    6999.00, 8, 9),
    ('FT-001', 'Килимок для йоги Decathlon 8 мм',       'Килимок 185x61 см, не ковзає',                         899.00, 9, 11),
    ('FT-002', 'Гантелі розбірні 2x10 кг',              'Набір розбірних гантелей у кейсі',                    2499.00, 9, 11),
    ('FT-003', 'Фітнес-браслет Xiaomi Smart Band 9',    'AMOLED 1.62", пульсометр, SpO2',                      1899.00, 9, 3),
    ('FT-004', 'Смарт-годинник Samsung Galaxy Watch 7', 'Смарт-годинник 44 мм, GPS',                          11999.00, 9, 2),
    ('TR-001', 'Намет Tramp Lite Camp 3',               'Тримісний туристичний намет',                         4599.00, 10, 12),
    ('TR-002', 'Спальник Tramp Oimiakon Regular',       'Спальний мішок до -15 °C',                            3299.00, 10, 12),
    ('TR-003', 'Рюкзак Decathlon MH500 40 л',           'Туристичний рюкзак 40 л',                              2799.00, 10, 11),
    ('TR-004', 'Термос Tramp 1 л',                      'Сталевий термос, тримає тепло 24 год',                 899.00, 10, 12);

-- Неактивний (знятий з продажу) товар
INSERT INTO products(sku, name, price, category_id, brand_id, is_active)
VALUES ('PH-000', 'Apple iPhone 13 128GB (знято з продажу)', 24999.00, 4, 1, FALSE);

-- ---------------------------------------------------------------------
-- Складські залишки
-- ---------------------------------------------------------------------
SELECT setseed(0.42);
INSERT INTO inventory(product_id, quantity)
SELECT product_id, 15 + floor(random() * 40)::int FROM products WHERE is_active;
UPDATE inventory SET quantity = 2 WHERE product_id = (SELECT product_id FROM products WHERE sku = 'NB-005');  -- майже закінчився

-- ---------------------------------------------------------------------
-- Користувачі (пароль усіх тестових облікових записів: password123)
-- ---------------------------------------------------------------------
INSERT INTO users(email, password_hash, first_name, last_name, phone, role) VALUES
    ('admin@shop.ua',         crypt('password123', gen_salt('bf', 10)), 'Артем',    'Вахник',      '+380501112233', 'admin'),
    ('o.kovalenko@gmail.com', crypt('password123', gen_salt('bf', 10)), 'Олена',    'Коваленко',   '+380671234501', 'customer'),
    ('i.shevchenko@ukr.net',  crypt('password123', gen_salt('bf', 10)), 'Іван',     'Шевченко',    '+380671234502', 'customer'),
    ('m.bondar@gmail.com',    crypt('password123', gen_salt('bf', 10)), 'Марія',    'Бондар',      '+380671234503', 'customer'),
    ('a.tkachenko@gmail.com', crypt('password123', gen_salt('bf', 10)), 'Андрій',   'Ткаченко',    '+380671234504', 'customer'),
    ('n.kravchuk@i.ua',       crypt('password123', gen_salt('bf', 10)), 'Наталія',  'Кравчук',     '+380671234505', 'customer'),
    ('d.melnyk@gmail.com',    crypt('password123', gen_salt('bf', 10)), 'Дмитро',   'Мельник',     '+380671234506', 'customer'),
    ('y.lysenko@gmail.com',   crypt('password123', gen_salt('bf', 10)), 'Юлія',     'Лисенко',     '+380671234507', 'customer'),
    ('s.marchenko@ukr.net',   crypt('password123', gen_salt('bf', 10)), 'Сергій',   'Марченко',    '+380671234508', 'customer'),
    ('k.savchenko@gmail.com', crypt('password123', gen_salt('bf', 10)), 'Катерина', 'Савченко',    '+380671234509', 'customer'),
    ('v.rudenko@gmail.com',   crypt('password123', gen_salt('bf', 10)), 'Віктор',   'Руденко',     '+380671234510', 'customer'),
    ('t.moroz@gmail.com',     crypt('password123', gen_salt('bf', 10)), 'Тетяна',   'Мороз',       NULL,            'customer');

-- ---------------------------------------------------------------------
-- Адреси
-- ---------------------------------------------------------------------
INSERT INTO addresses(user_id, city, street, postal_code, is_default) VALUES
    (2,  'Київ',          'вул. Хрещатик, 22, кв. 5',          '01001', TRUE),
    (2,  'Київ',          'просп. Перемоги, 37 (офіс)',         '03056', FALSE),
    (3,  'Львів',         'вул. Городоцька, 120, кв. 14',       '79022', TRUE),
    (4,  'Одеса',         'вул. Дерибасівська, 9, кв. 3',       '65026', TRUE),
    (5,  'Харків',        'просп. Науки, 14, кв. 81',           '61166', TRUE),
    (6,  'Дніпро',        'просп. Яворницького, 50, кв. 12',    '49000', TRUE),
    (7,  'Київ',          'вул. Антоновича, 100, кв. 44',       '03150', TRUE),
    (8,  'Вінниця',       'вул. Соборна, 64, кв. 7',            '21050', TRUE),
    (9,  'Запоріжжя',     'просп. Соборний, 160, кв. 25',       '69000', TRUE),
    (10, 'Івано-Франківськ', 'вул. Незалежності, 31, кв. 2',    '76018', TRUE),
    (11, 'Полтава',       'вул. Соборності, 45, кв. 19',        '36000', TRUE),
    (12, 'Чернігів',      'просп. Миру, 70, кв. 8',             '14000', TRUE);

-- ---------------------------------------------------------------------
-- Генерація історії замовлень за останні 6 місяців
-- ---------------------------------------------------------------------
DO $$
DECLARE
    v_user      INTEGER;
    v_address   INTEGER;
    v_order     INTEGER;
    v_items     INTEGER;
    v_roll      DOUBLE PRECISION;
    v_created   TIMESTAMP;
    v_methods   TEXT[] := ARRAY['card', 'card', 'card', 'google_pay', 'apple_pay', 'cash'];
    v_carriers  TEXT[] := ARRAY['Нова пошта', 'Нова пошта', 'Нова пошта', 'Укрпошта', 'Meest'];
BEGIN
    PERFORM setseed(0.42);
    FOR i IN 1..80 LOOP
        v_user := 2 + floor(random() * 11)::int;                 -- клієнти 2..12
        SELECT address_id INTO v_address FROM addresses
         WHERE user_id = v_user ORDER BY is_default DESC LIMIT 1;

        -- кошик: 1-3 різні товари по 1-2 шт.
        v_items := 1 + floor(random() * 3)::int;
        INSERT INTO cart_items(user_id, product_id, quantity)
        SELECT v_user, p.product_id, 1 + floor(random() * 2)::int
          FROM products p JOIN inventory inv ON inv.product_id = p.product_id
         WHERE p.is_active AND inv.quantity >= 2
         ORDER BY random() LIMIT v_items;

        CALL sp_place_order(v_user, v_address, v_methods[1 + floor(random() * 6)::int], v_order);

        -- дата замовлення: від 180 днів тому до сьогодні (старіші замовлення частіше доставлені)
        v_created := date_trunc('minute', now() - (180 - i * 2.2) * interval '1 day'
                                       - random() * interval '12 hours');
        v_roll := random();

        IF i > 72 AND v_roll < 0.5 THEN
            NULL;                                                   -- нове, ще не оплачене
        ELSIF v_roll < 0.07 THEN
            UPDATE orders SET status = 'cancelled' WHERE order_id = v_order;
        ELSE
            CALL sp_pay_order(v_order);
            IF i <= 74 OR v_roll < 0.6 THEN
                CALL sp_ship_order(v_order, v_carriers[1 + floor(random() * 5)::int],
                                   '204500' || lpad(v_order::text, 8, '0'));
                IF i <= 70 THEN
                    CALL sp_deliver_order(v_order);
                END IF;
            END IF;
        END IF;

        -- перенесення дат у минуле (для звітів за місяцями)
        UPDATE orders    SET created_at = v_created, updated_at = v_created + interval '3 days'
         WHERE order_id = v_order;
        UPDATE payments  SET paid_at = v_created + interval '15 minutes'
         WHERE order_id = v_order AND paid_at IS NOT NULL;
        UPDATE shipments SET shipped_at = v_created + interval '1 day',
                             delivered_at = CASE WHEN delivered_at IS NOT NULL
                                                 THEN v_created + (2 + floor(random() * 4)) * interval '1 day'
                                                                + random() * interval '8 hours' END
         WHERE order_id = v_order;
    END LOOP;
END $$;

-- ---------------------------------------------------------------------
-- Відгуки (тригер пропускає лише підтверджені покупки)
-- ---------------------------------------------------------------------
SELECT setseed(0.42);
WITH purchases AS (
    SELECT DISTINCT ON (oi.product_id, o.user_id)
           oi.product_id, o.user_id, o.created_at,
           (ARRAY[2, 3, 4, 4, 5, 5, 5, 5])[1 + floor(random() * 8)::int] AS rating
      FROM orders o
      JOIN order_items oi ON oi.order_id = o.order_id
     WHERE o.status = 'delivered'
     ORDER BY oi.product_id, o.user_id, o.created_at
)
INSERT INTO reviews(product_id, user_id, rating, comment, created_at)
SELECT product_id, user_id, rating,
       (ARRAY['Не сподобалось, повернув би.',
              'Є недоліки, але за свої гроші нормально.',
              'Нормальний товар, відповідає опису.',
              'Добрий товар, доставка швидка.',
              'Чудова якість, рекомендую!'])[rating],
       created_at + interval '5 days'
  FROM purchases
 WHERE random() < 0.6;

-- ---------------------------------------------------------------------
-- Зміни цін (тригер запише історію)
-- ---------------------------------------------------------------------
UPDATE products SET price = 35999.00 WHERE sku = 'PH-001';   -- знижка на iPhone 15
UPDATE products SET price = 33999.00 WHERE sku = 'PH-001';
UPDATE products SET price = 12499.00 WHERE sku = 'HP-002';   -- знижка на Sony
UPDATE products SET price = 1099.00  WHERE sku = 'FT-001';   -- подорожчання килимка
UPDATE price_history SET changed_at = changed_at - ((5 - history_id) * interval '9 days');

-- ---------------------------------------------------------------------
-- Новинки, які ще ніхто не купував
-- ---------------------------------------------------------------------
INSERT INTO products(sku, name, description, price, category_id, brand_id) VALUES
    ('HP-006', 'Sony WF-1000XM5', 'TWS-навушники з ANC, LDAC', 11999.00, 6, 6),
    ('CM-004', 'Philips Series 5400 EP5444/50', 'Автоматична кавомашина з LatteGo, 20 напоїв', 27999.00, 7, 9);
INSERT INTO inventory(product_id, quantity)
SELECT product_id, 10 FROM products WHERE sku IN ('HP-006', 'CM-004');

-- ---------------------------------------------------------------------
-- Наповнені кошики (ще не оформлені)
-- ---------------------------------------------------------------------
INSERT INTO cart_items(user_id, product_id, quantity) VALUES
    (2, (SELECT product_id FROM products WHERE sku = 'HP-001'), 1),
    (2, (SELECT product_id FROM products WHERE sku = 'FT-003'), 2),
    (7, (SELECT product_id FROM products WHERE sku = 'NB-002'), 1);

-- ---------------------------------------------------------------------
-- Фото товарів: вільні зображення з Wikimedia Commons (посилання + ліцензія)
-- Для деяких товарів використано фото аналогічного товару того самого типу.
-- ---------------------------------------------------------------------
UPDATE products p
   SET image_url = v.url, image_credit = v.credit
  FROM (VALUES
    ('CM-001', 'https://upload.wikimedia.org/wikipedia/commons/thumb/3/38/Automatic_espresso_machine_02.JPG/500px-Automatic_espresso_machine_02.JPG', 'Wikimedia Commons, Public domain'),
    ('CM-002', 'https://upload.wikimedia.org/wikipedia/commons/thumb/f/fc/De%27Longhi_espresso_machines.png/500px-De%27Longhi_espresso_machines.png', 'Wikimedia Commons, CC BY 2.0'),
    ('CM-003', 'https://upload.wikimedia.org/wikipedia/commons/thumb/2/21/Philips_HD8823-3021.jpg/500px-Philips_HD8823-3021.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('CM-004', 'https://upload.wikimedia.org/wikipedia/commons/thumb/2/2b/Philips_HD8823-3015.jpg/500px-Philips_HD8823-3015.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('FT-001', 'https://upload.wikimedia.org/wikipedia/commons/thumb/7/76/Yoga_mats.png/500px-Yoga_mats.png', 'Wikimedia Commons, CC0'),
    ('FT-002', 'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e3/TwoDumbbells.JPG/500px-TwoDumbbells.JPG', 'Wikimedia Commons, CC BY-SA 3.0'),
    ('FT-003', 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/85/Xiaomi_Smart_Band_7.jpg/500px-Xiaomi_Smart_Band_7.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('FT-004', 'https://upload.wikimedia.org/wikipedia/commons/thumb/0/08/SAMSUNG_Galaxy_Watch_%2810%29.jpg/500px-SAMSUNG_Galaxy_Watch_%2810%29.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('HP-001', 'https://upload.wikimedia.org/wikipedia/commons/thumb/2/2f/AirPods_Pro_%282nd_generation%29.jpg/500px-AirPods_Pro_%282nd_generation%29.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('HP-002', 'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0a/Bose_QuietComfort_25_Acoustic_Noise_Cancelling_Headphones_with_Carry_Case.jpg/500px-Bose_QuietComfort_25_Acoustic_Noise_Cancelling_Headphones_with_Carry_Case.jpg', 'Wikimedia Commons, CC BY-SA 3.0'),
    ('HP-003', 'https://upload.wikimedia.org/wikipedia/commons/thumb/c/c4/JBL_LIVE_650_BTNC_%28Over-Ear_Noise_Cancelling_Headphone%29._%2851127342181%29.jpg/500px-JBL_LIVE_650_BTNC_%28Over-Ear_Noise_Cancelling_Headphone%29._%2851127342181%29.jpg', 'Wikimedia Commons, CC BY 2.0'),
    ('HP-004', 'https://upload.wikimedia.org/wikipedia/commons/thumb/6/65/Samsung_Galaxy_Buds2_Pro_%28Graphite%29.jpg/500px-Samsung_Galaxy_Buds2_Pro_%28Graphite%29.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('HP-005', 'https://upload.wikimedia.org/wikipedia/commons/thumb/7/73/Yamaha_TW-E3A_Earbuds_Customize%2C_Japan%3B_April_2021_%2801%29.jpg/500px-Yamaha_TW-E3A_Earbuds_Customize%2C_Japan%3B_April_2021_%2801%29.jpg', 'Wikimedia Commons, CC BY 2.0'),
    ('HP-006', 'https://upload.wikimedia.org/wikipedia/commons/thumb/9/90/ActiveSound_wireless_earbuds_by_Hykker_%28POJM200483%29.jpg/500px-ActiveSound_wireless_earbuds_by_Hykker_%28POJM200483%29.jpg', 'Wikimedia Commons, Public domain'),
    ('NB-001', 'https://upload.wikimedia.org/wikipedia/commons/thumb/0/0f/MacBook_Air_black.jpg/500px-MacBook_Air_black.jpg', 'Wikimedia Commons, CC BY 2.0'),
    ('NB-002', 'https://upload.wikimedia.org/wikipedia/commons/thumb/3/32/Lenovo_IdeaPad_Flex14_laptop_%28Leftside%29.jpg/500px-Lenovo_IdeaPad_Flex14_laptop_%28Leftside%29.jpg', 'Wikimedia Commons, CC0'),
    ('NB-003', 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/8e/Lenovo_Legion_Y520_%281%29.jpg/500px-Lenovo_Legion_Y520_%281%29.jpg', 'Wikimedia Commons, CC BY-SA 2.0'),
    ('NB-004', 'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e9/ASUS_Vivobook_X556UQ.jpg/500px-ASUS_Vivobook_X556UQ.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('NB-005', 'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a3/Der_ASUS_ROG_Strix_Scar-Laptop_im_Hands-on_%28%E6%9E%81%E5%AE%A2%E6%B9%BEGeekerwan%29_06.png/500px-Der_ASUS_ROG_Strix_Scar-Laptop_im_Hands-on_%28%E6%9E%81%E5%AE%A2%E6%B9%BEGeekerwan%29_06.png', 'Wikimedia Commons, CC BY 3.0'),
    ('PH-000', 'https://upload.wikimedia.org/wikipedia/commons/thumb/9/91/Back_of_the_iPhone_13_Pro.jpg/500px-Back_of_the_iPhone_13_Pro.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('PH-001', 'https://upload.wikimedia.org/wikipedia/commons/thumb/d/de/IPhone_12_mini_black.jpg/500px-IPhone_12_mini_black.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('PH-002', 'https://upload.wikimedia.org/wikipedia/commons/thumb/6/60/Back_view_of_iPhone_15_Pro_Max_Natural_Titanium.jpg/500px-Back_view_of_iPhone_15_Pro_Max_Natural_Titanium.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('PH-003', 'https://upload.wikimedia.org/wikipedia/commons/thumb/4/46/Samsung_Galaxy_S24_%28webtekno%29_008.png/500px-Samsung_Galaxy_S24_%28webtekno%29_008.png', 'Wikimedia Commons, CC BY 3.0'),
    ('PH-004', 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/8b/Samsung_Galaxy_A55_5G_2024.jpg/500px-Samsung_Galaxy_A55_5G_2024.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('PH-005', 'https://upload.wikimedia.org/wikipedia/commons/thumb/f/f7/Redmi_Note_14_Pro%2B_%282%29.jpg/500px-Redmi_Note_14_Pro%2B_%282%29.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('PH-006', 'https://upload.wikimedia.org/wikipedia/commons/thumb/4/48/Xiaomi_14T_Pro.jpg/500px-Xiaomi_14T_Pro.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('TR-001', 'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e1/Dome_tent_in_the_BWCA_%28CDM11452CT%29.jpg/500px-Dome_tent_in_the_BWCA_%28CDM11452CT%29.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('TR-002', 'https://upload.wikimedia.org/wikipedia/commons/thumb/2/2e/Mummy_bag.jpg/500px-Mummy_bag.jpg', 'Wikimedia Commons, Public domain'),
    ('TR-003', 'https://upload.wikimedia.org/wikipedia/commons/thumb/a/a3/A_backpack_with_trekking_poles_and_shoes.jpg/500px-A_backpack_with_trekking_poles_and_shoes.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('TR-004', 'https://upload.wikimedia.org/wikipedia/commons/thumb/2/26/%D0%A2%D0%B5%D1%80%D0%BC%D0%BE%D1%81_%284%29.jpg/500px-%D0%A2%D0%B5%D1%80%D0%BC%D0%BE%D1%81_%284%29.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('VC-001', 'https://upload.wikimedia.org/wikipedia/commons/thumb/e/e8/A_Dyson_vacuum_cleaner.jpg/500px-A_Dyson_vacuum_cleaner.jpg', 'Wikimedia Commons, CC BY-SA 4.0'),
    ('VC-002', 'https://upload.wikimedia.org/wikipedia/commons/thumb/4/40/Robot_Vacuum_%26_Mop_Combo_by_Xiaomi_Lydsto_with_Self_Emptying_Dock_and_LIDAR_Radar_Navigation_%2851261190917%29.jpg/500px-Robot_Vacuum_%26_Mop_Combo_by_Xiaomi_Lydsto_with_Self_Emptying_Dock_and_LIDAR_Radar_Navigation_%2851261190917%29.jpg', 'Wikimedia Commons, CC BY 2.0'),
    ('VC-003', 'https://upload.wikimedia.org/wikipedia/commons/thumb/8/8a/Dyson_V6_cordless_stick_vacuum.jpg/500px-Dyson_V6_cordless_stick_vacuum.jpg', 'Wikimedia Commons, CC BY-SA 4.0')
  ) AS v(sku, url, credit)
 WHERE p.sku = v.sku;
