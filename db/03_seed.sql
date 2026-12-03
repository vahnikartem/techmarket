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
