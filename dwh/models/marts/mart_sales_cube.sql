{{ config(engine='MergeTree()', order_by='(order_date, category, subcategory)') }}
-- OLAP-куб продаж: денормализованная витрина «факт + все измерения» для сводных таблиц
select
    f.order_item_id, f.order_id, f.order_datetime,
    d.date as order_date, d.year, d.year_quarter, d.year_month, d.month_start, d.month_name, d.day_name, d.day_of_week, concat(toString(d.day_of_week), ' ', d.day_name) as weekday_label,
    d.is_weekend, d.season, toHour(f.order_datetime) as order_hour,
    g.federal_district, g.region, g.region_iso, g.city, g.city_size,
    c.gender, c.age_group, c.registration_cohort,
    cat.category, cat.subcategory, p.brand, p.brand_country, p.price_segment, p.sku, p.product_name,
    w.warehouse,
    op.channel, op.payment_method, op.delivery_type, op.promo_usage,
    f.order_status, f.is_cancelled,
    f.quantity, f.gross_amount, f.discount_amount, f.net_amount, f.cost_amount, f.margin_amount,
    f.returned_quantity, f.refund_amount
from {{ ref('fact_sales') }} f
inner join {{ ref('dim_date') }} d on d.date_key = f.date_key
inner join {{ ref('dim_geography') }} g on g.geography_key = f.geography_key
inner join {{ ref('dim_customer') }} c on c.customer_key = f.customer_key
inner join {{ ref('dim_product') }} p on p.product_key = f.product_key
inner join {{ ref('dim_category') }} cat on cat.category_key = p.category_key
inner join {{ ref('dim_warehouse') }} w on w.warehouse_key = f.warehouse_key
inner join {{ ref('dim_order_profile') }} op on op.order_profile_key = f.order_profile_key
