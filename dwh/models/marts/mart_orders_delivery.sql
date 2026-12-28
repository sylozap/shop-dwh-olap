{{ config(engine='MergeTree()', order_by='(order_date, warehouse)') }}
-- Витрина заказов и логистики
select
    f.order_id, f.created_at, d.date as order_date, d.year, d.year_quarter, d.year_month, d.month_start, d.month,
    g.federal_district, g.region, g.region_iso, g.city,
    w.warehouse, cr.delivery_company, cr.company_type, cr.transport_type, cr.full_name as courier,
    op.channel, op.payment_method, op.delivery_type, op.promo_usage,
    f.order_status, f.delivery_status,
    f.lines, f.items_quantity, f.goods_amount, f.delivery_cost, f.order_amount, f.margin_amount, f.refund_amount,
    f.distance_km, f.hours_to_ship, f.delivery_days, f.delay_days, f.is_on_time, f.customer_rating
from {{ ref('fact_orders') }} f
inner join {{ ref('dim_date') }} d on d.date_key = f.date_key
inner join {{ ref('dim_geography') }} g on g.geography_key = f.geography_key
inner join {{ ref('dim_warehouse') }} w on w.warehouse_key = f.warehouse_key
inner join {{ ref('dim_courier') }} cr on cr.courier_key = f.courier_key
inner join {{ ref('dim_order_profile') }} op on op.order_profile_key = f.order_profile_key
