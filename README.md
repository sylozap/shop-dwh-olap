# Хранилище данных интернет-магазина

Портфолио-проект по аналитической инженерии. PostgreSQL хранит заказы, оплаты, доставки и возвраты интернет-магазина. dbt преобразует данные в ClickHouse, а пять OLAP-запросов показывают, как анализировать продажи и логистику по готовым витринам.

## Результаты

В синтетических данных за 2025 год выручка составила **1 188,4 млн ₽** по **55 580 заказам**, а маржа — **24,4%**. Итоги по стране, федеральным округам и регионам можно посмотреть в выгрузке `ROLLUP`.

| Аналитическая задача | SQL | Результат |
| --- | --- | --- |
| Сравнить выручку и маржу по округам и регионам | [ROLLUP](olap/01_rollup_drilldown.sql) | [CSV](olap/results/01_rollup_drilldown.csv) |
| Найти лидирующие категории товаров и каналы продаж | [CUBE](olap/02_cube_category_channel.sql) | [CSV](olap/results/02_cube_category_channel.csv) |
| Сравнить квартальную выручку по категориям и рост год к году | [Pivot](olap/03_pivot_category_quarter.sql) | [CSV](olap/results/03_pivot_category_quarter.csv) |
| Сравнить сроки доставки в Сибирском ФО в октябре и декабре | [Slice & dice](olap/04_slice_dice_delivery.sql) | [CSV](olap/results/04_slice_dice_delivery.csv) |
| Проследить сроки доставки в Восточной Сибири до и после открытия склада в Красноярске | [Сравнение по кварталам](olap/05_warehouse_krasnoyarsk.sql) | [CSV](olap/results/05_warehouse_krasnoyarsk.csv) |

## Архитектура

```mermaid
flowchart LR
    generator[Python и Faker] --> postgres[PostgreSQL · 15 таблиц]
    postgres --> source[ClickHouse · src_shop]
    source --> staging[dbt · stg]
    staging --> core[dbt · dwh]
    core --> marts[dbt · marts]
    marts --> olap[OLAP · SQL и CSV]
```

- [Генератор](generator/) использует фиксированный seed и создаёт 40 000 синтетических покупателей, 158 225 заказов и 305 094 позиции заказов за период с июля 2023 по июнь 2026 года.
- [Ядро хранилища](dwh/models/core/) моделирует продажи на уровне позиции заказа (`fact_sales`) и жизненный цикл доставки на уровне заказа (`fact_orders`). Общие измерения включают дату, географию, товар, покупателя и склад.
- [Витрины](dwh/models/marts/) покрывают месячные KPI, продажи, логистику, RFM-сегментацию, ABC/XYZ-анализ ассортимента и когортное удержание.
- dbt строит 25 моделей и запускает 34 теста. Среди них [проверки ключей и связей](dwh/models/core/_core.yml) и [сверка сумм продаж с PostgreSQL](dwh/tests/assert_sales_reconcile_with_source.sql).

## Локальный запуск

Понадобятся Docker с Compose v2 или новее и [uv](https://docs.astral.sh/uv/). Python 3.12 и зависимости устанавливает uv. В [Compose](docker-compose.yml) указаны версии PostgreSQL и ClickHouse, а в [uv.lock](uv.lock) зафиксированы версии Python-зависимостей.

```bash
./run_all.sh
```

Скрипт запускает базы, наполняет PostgreSQL синтетическими данными, запускает `dbt build` и сохраняет результаты запросов в [`olap/results/`](olap/results/). Повторный запуск перезаполняет таблицы схемы `shop` тестовыми данными.

| Сервис | Адрес | База | Локальные учётные данные |
| --- | --- | --- | --- |
| PostgreSQL | `127.0.0.1:15432` | `shop` | `shop` / `shop` |
| ClickHouse HTTP | `127.0.0.1:18123` | `marts` | `dwh` / `dwh` |

Остановить контейнеры можно командой `docker compose down`.
