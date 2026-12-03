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
