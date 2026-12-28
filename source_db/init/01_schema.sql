-- OLTP-база интернет-магазина с доставкой (источник для хранилища данных).
-- Нормализованная схема (3НФ), PostgreSQL 18.

CREATE SCHEMA IF NOT EXISTS shop;
SET search_path TO shop;

-- Справочник географии: федеральный округ -> регион -> город
CREATE TABLE regions (
    region_id        SMALLINT PRIMARY KEY,
    name             TEXT        NOT NULL UNIQUE,
    iso_code         VARCHAR(6)  NOT NULL UNIQUE,   -- ISO 3166-2, напр. RU-KYA
    federal_district TEXT        NOT NULL
);

CREATE TABLE cities (
    city_id    INTEGER PRIMARY KEY,
    region_id  SMALLINT NOT NULL REFERENCES regions,
    name       TEXT     NOT NULL,
    population INTEGER  NOT NULL CHECK (population > 0),
    UNIQUE (region_id, name)
);

CREATE TABLE customers (
    customer_id   INTEGER PRIMARY KEY,
    full_name     TEXT        NOT NULL,
    email         TEXT        NOT NULL UNIQUE,
    phone         VARCHAR(20) NOT NULL,
    gender        CHAR(1)     NOT NULL CHECK (gender IN ('M', 'F')),
    birth_date    DATE        NOT NULL,
    city_id       INTEGER     NOT NULL REFERENCES cities,
    registered_at TIMESTAMP   NOT NULL
);

-- Двухуровневый каталог: корневые категории и подкатегории
CREATE TABLE categories (
    category_id SMALLINT PRIMARY KEY,
    parent_id   SMALLINT REFERENCES categories,
    name        TEXT NOT NULL
);

CREATE TABLE brands (
    brand_id SMALLINT PRIMARY KEY,
    name     TEXT NOT NULL UNIQUE,
    country  TEXT NOT NULL
);

CREATE TABLE products (
    product_id  INTEGER PRIMARY KEY,
    sku         VARCHAR(16)   NOT NULL UNIQUE,
    name        TEXT          NOT NULL,
    category_id SMALLINT      NOT NULL REFERENCES categories,
    brand_id    SMALLINT      NOT NULL REFERENCES brands,
    price       NUMERIC(12,2) NOT NULL CHECK (price > 0),
    cost        NUMERIC(12,2) NOT NULL CHECK (cost > 0),
    weight_kg   NUMERIC(7,3)  NOT NULL,
    is_active   BOOLEAN       NOT NULL DEFAULT TRUE,
    created_at  TIMESTAMP     NOT NULL
);

CREATE TABLE warehouses (
    warehouse_id SMALLINT PRIMARY KEY,
    name         TEXT    NOT NULL UNIQUE,
    city_id      INTEGER NOT NULL REFERENCES cities,
    capacity_m3  INTEGER NOT NULL
);

CREATE TABLE delivery_companies (
    company_id SMALLINT PRIMARY KEY,
    name       TEXT NOT NULL UNIQUE,
    is_own     BOOLEAN NOT NULL          -- собственная курьерская служба или партнёр
);

CREATE TABLE couriers (
    courier_id     INTEGER PRIMARY KEY,
    full_name      TEXT     NOT NULL,
    company_id     SMALLINT NOT NULL REFERENCES delivery_companies,
    warehouse_id   SMALLINT NOT NULL REFERENCES warehouses,
    transport_type TEXT     NOT NULL CHECK (transport_type IN ('foot', 'bike', 'car', 'truck')),
    hired_at       DATE     NOT NULL
);

CREATE TABLE promo_codes (
    promo_id     INTEGER PRIMARY KEY,
    code         VARCHAR(20)  NOT NULL UNIQUE,
    discount_pct NUMERIC(4,1) NOT NULL CHECK (discount_pct BETWEEN 0 AND 50),
    valid_from   DATE NOT NULL,
    valid_to     DATE NOT NULL
);

CREATE TABLE orders (
    order_id         BIGINT PRIMARY KEY,
    customer_id      INTEGER   NOT NULL REFERENCES customers,
    created_at       TIMESTAMP NOT NULL,
    status           TEXT      NOT NULL CHECK (status IN ('created', 'paid', 'shipped', 'delivered', 'cancelled', 'returned')),
    channel          TEXT      NOT NULL CHECK (channel IN ('web', 'mobile_app', 'marketplace')),
    payment_method   TEXT      NOT NULL CHECK (payment_method IN ('card', 'sbp', 'cash_on_delivery', 'installments')),
    delivery_type    TEXT      NOT NULL CHECK (delivery_type IN ('courier', 'pickup_point', 'post')),
    delivery_city_id INTEGER   NOT NULL REFERENCES cities,
    warehouse_id     SMALLINT  NOT NULL REFERENCES warehouses,
    promo_id         INTEGER   REFERENCES promo_codes,
    delivery_cost    NUMERIC(10,2) NOT NULL DEFAULT 0
);

CREATE TABLE order_items (
    order_item_id BIGINT PRIMARY KEY,
    order_id      BIGINT        NOT NULL REFERENCES orders ON DELETE CASCADE,
    product_id    INTEGER       NOT NULL REFERENCES products,
    quantity      SMALLINT      NOT NULL CHECK (quantity > 0),
    unit_price    NUMERIC(12,2) NOT NULL,
    unit_cost     NUMERIC(12,2) NOT NULL,
    discount      NUMERIC(12,2) NOT NULL DEFAULT 0
);

CREATE TABLE payments (
    payment_id BIGINT PRIMARY KEY,
    order_id   BIGINT        NOT NULL REFERENCES orders ON DELETE CASCADE,
    paid_at    TIMESTAMP     NOT NULL,
    amount     NUMERIC(12,2) NOT NULL,
    status     TEXT          NOT NULL CHECK (status IN ('success', 'refunded'))
);

CREATE TABLE deliveries (
    delivery_id     BIGINT PRIMARY KEY,
    order_id        BIGINT    NOT NULL UNIQUE REFERENCES orders ON DELETE CASCADE,
    courier_id      INTEGER   REFERENCES couriers,
    shipped_at      TIMESTAMP NOT NULL,
    promised_at     TIMESTAMP NOT NULL,
    delivered_at    TIMESTAMP,
    status          TEXT      NOT NULL CHECK (status IN ('in_transit', 'delivered', 'failed')),
    distance_km     NUMERIC(7,1) NOT NULL,
    customer_rating SMALLINT  CHECK (customer_rating BETWEEN 1 AND 5)
);

CREATE TABLE returns (
    return_id     BIGINT PRIMARY KEY,
    order_item_id BIGINT        NOT NULL REFERENCES order_items ON DELETE CASCADE,
    returned_at   TIMESTAMP     NOT NULL,
    quantity      SMALLINT      NOT NULL,
    reason        TEXT          NOT NULL,
    refund_amount NUMERIC(12,2) NOT NULL
);

CREATE INDEX ON orders (customer_id);
CREATE INDEX ON orders (created_at);
CREATE INDEX ON order_items (order_id);
CREATE INDEX ON order_items (product_id);
CREATE INDEX ON payments (order_id);
CREATE INDEX ON returns (order_item_id);
