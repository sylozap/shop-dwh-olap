"""Генератор синтетических данных OLTP-базы интернет-магазина.

Данные детерминированы (фиксированный seed), поэтому результат воспроизводим.
Запуск: uv run python generator/generate.py [--dsn postgresql://...]
"""

from __future__ import annotations

import argparse
import bisect
import math
import os
import random
import time
from datetime import date, datetime, timedelta
from itertools import accumulate

import psycopg
from faker import Faker

from reference import (BRANDS, CATEGORIES, DELIVERY_COMPANIES, DISTRICT_ACTIVITY,
                       KRASNOYARSK_WAREHOUSE_OPENED, REGIONS, RETURN_REASONS, WAREHOUSES)

SEED = 20260913
PERIOD_START = date(2023, 7, 1)
PERIOD_END = date(2026, 6, 30)
N_CUSTOMERS = 40_000
N_COURIERS = 420
PRODUCTS_PER_SUBCATEGORY = 60
BASE_DAILY_ORDERS = 95        # в начале периода
YEARLY_GROWTH = 0.27          # рост числа заказов в год
INFLATION = 0.08              # годовой рост цен

PG_DSN = os.getenv("PG_DSN", "postgresql://shop:shop@localhost:15432/shop")

rnd = random.Random(SEED)
fake = Faker("ru_RU")
fake.seed_instance(SEED)

WEEKDAY_FACTOR = [0.95, 0.97, 1.0, 1.0, 1.05, 1.08, 0.95]
HOUR_WEIGHTS = [0.3, 0.2, 0.1, 0.1, 0.1, 0.2, 0.5, 1.0, 1.6, 2.0, 2.3, 2.6,
                3.0, 3.1, 2.8, 2.6, 2.6, 2.8, 3.2, 3.8, 4.2, 4.0, 3.0, 1.4]
MONTH_FACTOR = [0.92, 0.85, 0.95, 0.93, 0.97, 0.9, 0.9, 0.95, 1.0, 1.05, 1.25, 1.45]


def weighted(items, weights):
    return rnd.choices(items, weights=weights, k=1)[0]


def years_since_start(d: date) -> float:
    return (d - PERIOD_START).days / 365.25


def daily_order_count(d: date) -> int:
    mean = BASE_DAILY_ORDERS * (1 + YEARLY_GROWTH) ** years_since_start(d)
    mean *= WEEKDAY_FACTOR[d.weekday()] * MONTH_FACTOR[d.month - 1]
    # «Чёрная пятница» — последняя пятница ноября и выходные после неё
    last_friday = max(date(d.year, 11, day) for day in range(22, 31) if date(d.year, 11, day).weekday() == 4)
    if 0 <= (d - last_friday).days <= 3:
        mean *= 2.6
    if d.month == 12 and 20 <= d.day <= 29:
        mean *= 1.35
    if (d.month, d.day) in {(1, 1), (1, 2)}:
        mean *= 0.5
    return max(0, int(rnd.gauss(mean, mean * 0.08)))


def copy_rows(cur, table: str, columns: list[str], rows: list[tuple]) -> None:
    with cur.copy(f"COPY shop.{table} ({', '.join(columns)}) FROM STDIN") as cp:
        for row in rows:
            cp.write_row(row)
    print(f"  {table:<20} {len(rows):>9,} строк")


def build_reference():
    regions, cities = [], []
    city_id = 0
    for region_id, name, iso, district, region_cities in REGIONS:
        regions.append((region_id, name, iso, district))
        for city_name, population in region_cities:
            city_id += 1
            cities.append({"city_id": city_id, "region_id": region_id, "name": city_name,
                           "population": population, "district": district})
    city_by_name = {c["name"]: c for c in cities}

    warehouses = [(wid, name, city_by_name[city]["city_id"], cap) for wid, name, city, cap, _ in WAREHOUSES]

    categories, subcategories = [], []
    cat_id = 0
    for root_name, subs in CATEGORIES.items():
        cat_id += 1
        root_id = cat_id
        categories.append((root_id, None, root_name))
        for sub in subs:
            cat_id += 1
            categories.append((cat_id, root_id, sub[0]))
            subcategories.append((cat_id, *sub))

    brands = [(i + 1, name, country) for i, (name, country) in enumerate(BRANDS)]

    products = []
    product_meta = []  # (product_id, popularity weight, sub tuple)
    pid = 0
    for sub in subcategories:
        sub_id, sub_name, pmin, pmax, margin, ret_rate, weight, popularity, seasonality, brand_idx = sub
        for rank in range(1, PRODUCTS_PER_SUBCATEGORY + 1):
            pid += 1
            brand = brands[rnd.choice(brand_idx)]
            # логнормальная цена внутри диапазона
            price = math.exp(rnd.uniform(math.log(pmin), math.log(pmax)))
            price = round(price / 10) * 10 - 1 if price > 100 else round(price, 0)
            cost = round(price * (1 - margin * rnd.uniform(0.7, 1.3)), 2)
            model = f"{fake.lexify('??').upper()}-{rnd.randint(100, 999)}"
            created = datetime.combine(PERIOD_START, datetime.min.time()) + timedelta(
                days=rnd.randint(-400, (PERIOD_END - PERIOD_START).days - 60))
            created = min(created, datetime.combine(PERIOD_START, datetime.min.time())) if rank <= 40 else created
            is_active = rnd.random() > 0.07
            products.append((pid, f"SKU{pid:07d}", f"{sub_name[:-1] if sub_name.endswith('ы') else sub_name} {brand[1]} {model}",
                             sub_id, brand[0], price, cost, round(weight * rnd.uniform(0.5, 1.6), 3), is_active, created))
            # закон Ципфа: небольшое число товаров даёт основную выручку
            product_meta.append({"product_id": pid, "price": price, "cost": cost, "created": created,
                                 "pop": popularity / rank ** 1.05, "sub_id": sub_id, "ret_rate": ret_rate,
                                 "seasonality": seasonality, "sub_name": sub_name})
    return regions, cities, warehouses, categories, brands, products, product_meta


def build_customers(cities):
    city_weights = [c["population"] * DISTRICT_ACTIVITY[c["district"]] for c in cities]
    customers, meta = [], []
    reg_start = datetime(2022, 1, 1)
    total_days = (datetime.combine(PERIOD_END, datetime.min.time()) - reg_start).days
    for cid in range(1, N_CUSTOMERS + 1):
        gender = "F" if rnd.random() < 0.57 else "M"
        name = fake.name_female() if gender == "F" else fake.name_male()
        city = weighted(cities, city_weights)
        # регистрации ускоряются со временем
        registered = reg_start + timedelta(days=int(total_days * rnd.random() ** 0.75), seconds=rnd.randint(0, 86399))
        age = max(18, min(75, int(rnd.gauss(36, 11))))
        birth = date(2026 - age, rnd.randint(1, 12), rnd.randint(1, 28))
        email = f"{fake.user_name()}{cid}@{rnd.choice(['mail.ru', 'yandex.ru', 'gmail.com', 'bk.ru'])}"
        phone = f"+7 9{rnd.randint(10, 99)} {rnd.randint(100, 999)}-{rnd.randint(10, 99)}-{rnd.randint(10, 99)}"
        customers.append((cid, name, email, phone, gender, birth, city["city_id"], registered))
        # склонность к покупкам и «время жизни» клиента
        meta.append({"customer_id": cid, "city": city, "registered": registered, "age": age,
                     "propensity": rnd.lognormvariate(0, 0.9),
                     "active_until": registered + timedelta(days=int(rnd.expovariate(1 / 520)))})
    meta.sort(key=lambda m: m["registered"])
    return customers, meta


def build_couriers(warehouses):
    couriers = []
    by_wh_company: dict[tuple[int, int], list[int]] = {}
    for courier_id in range(1, N_COURIERS + 1):
        wh = rnd.choices(warehouses, weights=[w[3] for w in warehouses])[0]
        company = rnd.choices(DELIVERY_COMPANIES, weights=[45, 25, 20, 10])[0]
        transport = rnd.choices(["foot", "bike", "car", "truck"], weights=[15, 25, 50, 10])[0]
        hired = PERIOD_START - timedelta(days=rnd.randint(0, 900)) + timedelta(days=rnd.randint(0, 900))
        couriers.append((courier_id, fake.name_male() if rnd.random() < 0.85 else fake.name_female(),
                         company[0], wh[0], transport, hired))
        by_wh_company.setdefault((wh[0], company[0]), []).append(courier_id)
    return couriers, by_wh_company


def build_promos():
    promos = []
    pid = 0
    d = PERIOD_START
    while d <= PERIOD_END:
        pid += 1
        length = rnd.choice([7, 14, 30])
        promos.append((pid, f"SALE{pid:03d}{fake.lexify('??').upper()}", rnd.choice([5, 7, 10, 15]), d, d + timedelta(days=length)))
        d += timedelta(days=rnd.randint(10, 25))
    for year in (2023, 2024, 2025):
        pid += 1
        promos.append((pid, f"BLACKFRIDAY{year}", 20, date(year, 11, 20), date(year, 12, 2)))
    return promos


def warehouse_for(city, d: date) -> int:
    district = city["district"]
    if city["name"] in {"Красноярск", "Норильск", "Ачинск", "Иркутск"} and d >= date.fromisoformat(KRASNOYARSK_WAREHOUSE_OPENED):
        return 7
    for wid, _, _, _, districts in WAREHOUSES:
        if district in districts:
            return wid
    return 1


def delivery_days(city, wh_id: int, delivery_type: str) -> float:
    wh_city = next(w[2] for w in WAREHOUSES if w[0] == wh_id)
    if city["name"] == wh_city:
        base = 1.0
    elif any(city["district"] in w[4] for w in WAREHOUSES if w[0] == wh_id) or wh_id == 7:
        base = 2.5
    else:
        base = 5.0
    if city["district"] == "Дальневосточный":
        base += 1.5
    if city["name"] == "Норильск":
        base += 4
    return base + {"courier": 0, "pickup_point": 0.5, "post": 4}[delivery_type]


def build_orders(customer_meta, product_meta, promos, couriers_by_wh_company):
    cum_weights = list(accumulate(m["propensity"] for m in customer_meta))
    reg_times = [m["registered"] for m in customer_meta]
    company_by_id = {c[0]: c for c in DELIVERY_COMPANIES}

    orders, items, payments, deliveries, returns = [], [], [], [], []
    order_id = item_id = payment_id = return_id = 0

    d = PERIOD_START
    while d <= PERIOD_END:
        t = years_since_start(d)
        # популярность товаров с учётом сезонности и даты появления в каталоге
        day_dt = datetime.combine(d, datetime.min.time())
        prod_pool = [p for p in product_meta if p["created"] <= day_dt]
        prod_weights = list(accumulate(p["pop"] * p["seasonality"][d.month - 1] for p in prod_pool))
        active_promos = [p for p in promos if p[3] <= d <= p[4]]
        infl = (1 + INFLATION) ** (t - 3.0)  # цены в справочнике — на конец периода
        day_end = datetime.combine(d, datetime.max.time())
        k = bisect.bisect_right(reg_times, day_end)
        if k == 0:
            d += timedelta(days=1)
            continue

        for _ in range(daily_order_count(d)):
            created = day_dt + timedelta(hours=rnd.choices(range(24), weights=HOUR_WEIGHTS)[0],
                                         minutes=rnd.randint(0, 59), seconds=rnd.randint(0, 59))
            for _attempt in range(6):
                cust = customer_meta[bisect.bisect_left(cum_weights, rnd.random() * cum_weights[k - 1])]
                if cust["registered"] <= created and created <= cust["active_until"]:
                    break
            if cust["registered"] > created:
                continue
            city = cust["city"]

            p_app = 0.33 + 0.08 * t
            p_market = 0.14 + 0.02 * t
            channel = weighted(["mobile_app", "marketplace", "web"], [p_app, p_market, 1 - p_app - p_market])
            n_lines = rnd.choices([1, 2, 3, 4, 5], weights=[48, 27, 13, 8, 4])[0]
            lines = []
            for _ in range(n_lines):
                prod = prod_pool[bisect.bisect_left(prod_weights, rnd.random() * prod_weights[-1])]
                cheap = prod["price"] < 1500
                qty = rnd.choices([1, 2, 3, 4], weights=[70, 18, 8, 4] if cheap else [93, 6, 1, 0])[0]
                lines.append((prod, qty))
            gross = sum(p["price"] * infl * q for p, q in lines)

            if gross > 40_000 and rnd.random() < 0.35:
                payment_method = "installments"
            else:
                payment_method = weighted(["card", "sbp", "cash_on_delivery", "installments"],
                                          [0.58 - 0.05 * t, 0.10 + 0.08 * t, 0.22 - 0.04 * t, 0.04])
            far = city["district"] in {"Дальневосточный", "Сибирский"}
            delivery_type = weighted(["courier", "pickup_point", "post"],
                                     [0.45, 0.43, 0.20 if far else 0.08])
            promo = rnd.choice(active_promos) if active_promos and rnd.random() < 0.16 else None
            promo_pct = promo[2] / 100 if promo else 0.0
            wh_id = warehouse_for(city, d)
            if gross >= 3000 and delivery_type != "post":
                delivery_cost = 0
            else:
                delivery_cost = {"courier": 249, "pickup_point": 99, "post": 349}[delivery_type]

            order_id += 1
            is_last_days = (PERIOD_END - d).days < 6
            cancel_p = 0.03 + (0.06 if payment_method == "cash_on_delivery" else 0)
            status = "cancelled" if rnd.random() < cancel_p else "delivered"

            order_items = []
            for prod, qty in lines:
                item_id += 1
                unit_price = round(prod["price"] * infl, 2)
                unit_cost = round(prod["cost"] * infl, 2)
                discount = round(unit_price * qty * promo_pct, 2)
                order_items.append((item_id, order_id, prod["product_id"], qty, unit_price, unit_cost, discount))
            items.extend(order_items)
            total = round(sum(i[3] * i[4] - i[6] for i in order_items) + delivery_cost, 2)

            if status == "cancelled":
                if payment_method in {"card", "sbp"} and rnd.random() < 0.6:
                    payment_id += 1
                    payments.append((payment_id, order_id, created + timedelta(minutes=rnd.randint(1, 10)), total, "refunded"))
                orders.append((order_id, cust["customer_id"], created, status, channel, payment_method,
                               delivery_type, city["city_id"], wh_id, promo[0] if promo else None, delivery_cost))
                continue

            # --- доставка ---
            candidates = [(cid, company_by_id[comp]) for comp in ((4,) if delivery_type == "post" else (1, 2, 3))
                          for cid in couriers_by_wh_company.get((wh_id, comp), [])]
            courier_id, company = rnd.choice(candidates) if candidates else (None, company_by_id[4])
            shipped = created + timedelta(hours=rnd.uniform(3, 30))
            promised_days = delivery_days(city, wh_id, delivery_type)
            promised = shipped + timedelta(days=promised_days)
            load = 1.25 if (d.month == 12 or (d.month == 11 and d.day >= 24)) else 1.0
            winter = 1.1 if d.month in (1, 2) and city["district"] in {"Сибирский", "Дальневосточный"} else 1.0
            factor = rnd.lognormvariate(math.log(company[3] * load * winter) - 0.2, 0.18)
            delivered = shipped + timedelta(days=promised_days * factor)
            distance = round(rnd.uniform(3, 45) if promised_days <= 1.5 else rnd.uniform(60, 5000), 1)
            if is_last_days and delivered > datetime.combine(PERIOD_END, datetime.max.time()):
                d_status, delivered_at, status = "in_transit", None, "shipped"
            elif rnd.random() < company[4]:
                d_status, delivered_at, status = "failed", None, "cancelled"
            else:
                d_status, delivered_at = "delivered", delivered
            rating = None
            if d_status == "delivered" and rnd.random() < 0.62:
                late_days = (delivered - promised).total_seconds() / 86400
                base_rating = 4.7 - max(0.0, late_days) * 0.6
                rating = max(1, min(5, round(rnd.gauss(base_rating, 0.6))))
            deliveries.append((order_id, order_id, courier_id, shipped, promised, delivered_at, d_status, distance, rating))

            if payment_method == "cash_on_delivery":
                if d_status == "delivered":
                    payment_id += 1
                    payments.append((payment_id, order_id, delivered_at, total, "success"))
            else:
                payment_id += 1
                payments.append((payment_id, order_id, created + timedelta(minutes=rnd.randint(1, 15)), total,
                                 "refunded" if d_status == "failed" else "success"))

            # --- возвраты ---
            if d_status == "delivered":
                any_return = False
                for it, (prod, qty) in zip(order_items, lines):
                    rate = prod["ret_rate"] * (1.3 if channel == "marketplace" else 1.0)
                    if rnd.random() < rate:
                        return_id += 1
                        ret_qty = rnd.randint(1, qty)
                        reason = weighted([r[0] for r in RETURN_REASONS], [r[1] for r in RETURN_REASONS])
                        if prod["sub_name"] in {"Мужская одежда", "Женская одежда", "Обувь"} and rnd.random() < 0.6:
                            reason = "Не подошёл размер"
                        refund = round((it[4] - it[6] / it[3]) * ret_qty, 2)
                        returns.append((return_id, it[0], delivered_at + timedelta(days=rnd.uniform(1, 14)), ret_qty, reason, refund))
                        any_return = True
                if any_return and len(order_items) == 1:
                    status = "returned"

            orders.append((order_id, cust["customer_id"], created, status, channel, payment_method,
                           delivery_type, city["city_id"], wh_id, promo[0] if promo else None, delivery_cost))
        d += timedelta(days=1)
    return orders, items, payments, deliveries, returns


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--dsn", default=PG_DSN)
    args = parser.parse_args()

    t0 = time.time()
    print("Генерация справочников...")
    regions, cities, warehouses, categories, brands, products, product_meta = build_reference()
    customers, customer_meta = build_customers(cities)
    couriers, couriers_by_wh_company = build_couriers(warehouses)
    promos = build_promos()
    print("Генерация заказов...")
    orders, items, payments, deliveries, returns = build_orders(customer_meta, product_meta, promos, couriers_by_wh_company)
    print(f"Сгенерировано за {time.time() - t0:.1f} с. Загрузка в PostgreSQL...")

    with psycopg.connect(args.dsn) as conn, conn.cursor() as cur:
        cur.execute("TRUNCATE shop.regions, shop.cities, shop.customers, shop.categories, shop.brands, shop.products, "
                    "shop.warehouses, shop.delivery_companies, shop.couriers, shop.promo_codes, shop.orders, "
                    "shop.order_items, shop.payments, shop.deliveries, shop.returns CASCADE")
        copy_rows(cur, "regions", ["region_id", "name", "iso_code", "federal_district"], regions)
        copy_rows(cur, "cities", ["city_id", "region_id", "name", "population"],
                  [(c["city_id"], c["region_id"], c["name"], c["population"]) for c in cities])
        copy_rows(cur, "customers", ["customer_id", "full_name", "email", "phone", "gender", "birth_date", "city_id", "registered_at"], customers)
        copy_rows(cur, "categories", ["category_id", "parent_id", "name"], categories)
        copy_rows(cur, "brands", ["brand_id", "name", "country"], brands)
        copy_rows(cur, "products", ["product_id", "sku", "name", "category_id", "brand_id", "price", "cost", "weight_kg", "is_active", "created_at"], products)
        copy_rows(cur, "warehouses", ["warehouse_id", "name", "city_id", "capacity_m3"], warehouses)
        copy_rows(cur, "delivery_companies", ["company_id", "name", "is_own"], [c[:3] for c in DELIVERY_COMPANIES])
        copy_rows(cur, "couriers", ["courier_id", "full_name", "company_id", "warehouse_id", "transport_type", "hired_at"], couriers)
        copy_rows(cur, "promo_codes", ["promo_id", "code", "discount_pct", "valid_from", "valid_to"], promos)
        copy_rows(cur, "orders", ["order_id", "customer_id", "created_at", "status", "channel", "payment_method", "delivery_type",
                                  "delivery_city_id", "warehouse_id", "promo_id", "delivery_cost"], orders)
        copy_rows(cur, "order_items", ["order_item_id", "order_id", "product_id", "quantity", "unit_price", "unit_cost", "discount"], items)
        copy_rows(cur, "payments", ["payment_id", "order_id", "paid_at", "amount", "status"], payments)
        copy_rows(cur, "deliveries", ["delivery_id", "order_id", "courier_id", "shipped_at", "promised_at", "delivered_at",
                                      "status", "distance_km", "customer_rating"], deliveries)
        copy_rows(cur, "returns", ["return_id", "order_item_id", "returned_at", "quantity", "reason", "refund_amount"], returns)
        cur.execute("ANALYZE")
    print(f"Готово за {time.time() - t0:.1f} с.")


if __name__ == "__main__":
    main()
