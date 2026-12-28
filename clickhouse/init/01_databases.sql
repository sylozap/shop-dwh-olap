-- Слой извлечения: база-прокси к OLTP-источнику PostgreSQL (схема shop)
CREATE DATABASE IF NOT EXISTS src_shop
ENGINE = PostgreSQL('postgres:5432', 'shop', 'shop', 'shop', 'shop');

-- Слои хранилища, наполняемые dbt
CREATE DATABASE IF NOT EXISTS stg;    -- staging: очищенные копии таблиц источника
CREATE DATABASE IF NOT EXISTS dwh;    -- ядро: измерения и факты (звезда/снежинка)
CREATE DATABASE IF NOT EXISTS marts;  -- витрины для аналитической отчётности
