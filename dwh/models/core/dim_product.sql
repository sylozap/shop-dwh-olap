{{ config(engine='MergeTree()', order_by='product_key') }}
-- Измерение «Товар». Ссылается на dim_category (снежинка).
select
    toUInt32(product_id)      as product_key,
    sku,
    product_name,
    brand,
    brand_country,
    toUInt16(subcategory_id)  as category_key,
    list_price,
    multiIf(list_price < 1000, 'Эконом (<1 тыс.)', list_price < 5000, 'Средний (1–5 тыс.)',
            list_price < 30000, 'Выше среднего (5–30 тыс.)', 'Премиум (>30 тыс.)') as price_segment,
    weight_kg,
    is_active,
    created_date
from {{ ref('stg_products') }}
