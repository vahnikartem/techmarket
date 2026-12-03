# TechMarket — інформаційна система онлайн-магазину

Курсова робота з дисципліни «Організація баз даних та знань».
Виконав: Вахник Артем Олександрович, група ІПЗ-31. Викладач: Ананченко Олексій Євгенович.

## Технології

| Рівень | Технологія |
|---|---|
| СУБД | PostgreSQL 16 (тригери, процедури, представлення, індекси, pg_trgm, pgcrypto) |
| Сервер | ASP.NET Core 9 Web API, Entity Framework Core 9 + Npgsql |
| Клієнт | HTML5, CSS3, JavaScript, Bootstrap 5.3 |
| Розгортання | Docker, Docker Compose (2 контейнери: `db` і `app`) |

## Структура

```
OnlineShop/
├── docker-compose.yml        # опис двох контейнерів
├── db/
│   ├── 01_schema.sql         # таблиці, обмеження, індекси
│   ├── 02_logic.sql          # тригери, функції, процедури, представлення
│   ├── 03_seed.sql           # тестові дані
│   ├── 04_queries.sql        # інформаційно-пошукові запити (розділ 4.3.3)
│   ├── 05_tests.sql          # перевірка бізнес-правил
│   ├── init.sql              # 01+02+03 разом — виконується Docker при першому запуску
│   └── schema.dbml           # ER-діаграма для dbdiagram.io
└── OnlineShop/               # веб-застосунок
    ├── Dockerfile
    ├── Program.cs
    ├── Models/Entities.cs    # сутності EF Core
    ├── Data/                 # DbContext і виконання SQL (процедури, звіти)
    ├── Controllers/          # REST API
    ├── Dtos/                 # моделі запитів із валідацією
    └── wwwroot/              # інтерфейс (index.html, app.js, styles.css)
```

## Запуск у Docker (основний спосіб)

Потрібен запущений Docker Desktop. У терміналі в папці з `docker-compose.yml`:

```
docker compose up -d --build
docker compose ps
```

Перший запуск триває кілька хвилин (завантаження образів і збирання застосунку).
Після цього відкрийте http://localhost:8080

Тестові облікові записи (пароль `password123`):
- `admin@shop.ua` — адміністратор;
- `o.kovalenko@gmail.com` — покупець.

Зупинка: `docker compose down`.
Повне перестворення БД з тестовими даними: `docker compose down -v`, потім знову `up -d --build`.

## Запуск із Visual Studio (для розробки)

1. Запустити лише базу: `docker compose up -d db` (порт 5433).
2. Відкрити `OnlineShop.sln`, запустити проєкт — відкриється http://localhost:5090

## Фото товарів

- Для всіх тестових товарів задано посилання на вільні фото з Wikimedia Commons (стовпці `image_url`, `image_credit`; джерело й ліцензія показуються в картці товару).
- Адміністратор може завантажити власне фото (JPEG, PNG, WebP, GIF до 2 МБ) у формі редагування товару — файл зберігається в БД у таблиці `product_images` (BYTEA) і має пріоритет над посиланням.
- Якщо фото немає або воно недоступне (наприклад, без інтернету), показується значок категорії.

## Підключення до БД (DBeaver / pgAdmin)

Host `localhost`, Port `5433`, Database `online_shop`, User `postgres`, Password `postgres`.

## API

| Метод | Адреса | Призначення |
|---|---|---|
| POST | /api/auth/login, /register, /logout; GET /api/auth/me | автентифікація |
| GET | /api/categories, /api/brands | довідники |
| GET | /api/products?q=&categoryId=&brandId=&minPrice=&maxPrice=&inStock=&sort= | пошук товарів |
| GET | /api/products/{id} | картка товару, відгуки, історія ціни |
| GET | /api/products/{id}/image | фото товару з БД |
| POST/DELETE | /api/admin/products/{id}/image | завантаження / видалення фото (адміністратор) |
| POST | /api/products/{id}/reviews | відгук |
| GET/POST/PUT/DELETE | /api/cart | кошик |
| GET/POST | /api/addresses | адреси доставки |
| POST | /api/orders | оформлення (процедура `sp_place_order`) |
| GET | /api/orders/my, /api/orders/{id} | мої замовлення |
| POST | /api/orders/{id}/cancel | скасування |
| GET/POST/PUT/DELETE | /api/admin/products | товари (адміністратор) |
| POST | /api/admin/products/{id}/restock | поповнення складу |
| GET | /api/admin/orders?status= | замовлення |
| POST | /api/admin/orders/{id}/pay, /ship, /deliver | обробка замовлення |
| GET | /api/admin/reports/{summary, monthly, top-products, categories, customers, low-stock, payments, carriers, never-sold} | звіти |
