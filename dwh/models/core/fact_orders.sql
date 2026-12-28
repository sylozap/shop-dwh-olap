{{ config(engine='MergeTree()', order_by='(date_key, order_id)', partition_by='toYear(created_at)') }}
-- Факт «Заказы» (накопительный снимок): этапы жизненного цикла заказа и доставки. Зерно: заказ.
with items as (
    select order_id, count() as lines, sum(quantity) as items_quantity,
           sum(quantity * unit_price - discount) as goods_amount,
           sum(quantity * (unit_price - unit_cost) - discount) as margin_amount,
           sum(refund_amount) as refund_amount
    from {{ ref('stg_order_items') }}
    group by order_id
)
select
    o.order_id                                        as order_id,
    toUInt32(toYYYYMMDD(o.created_at))                as date_key,
    o.created_at                                      as created_at,
    p.paid_at                                         as paid_at,
    d.shipped_at                                      as shipped_at,
    d.promised_at                                     as promised_at,
    d.delivered_at                                    as delivered_at,
    toUInt32(o.customer_id)                           as customer_key,
    toUInt32(o.delivery_city_id)                      as geography_key,
    toUInt16(o.warehouse_id)                          as warehouse_key,
    toUInt32(coalesce(d.courier_id, 0))               as courier_key,
    toUInt32(cityHash64(o.channel, o.payment_method, o.delivery_type,
        toUInt8(o.promo_code is not null)) % 4294967295) as order_profile_key,
    o.order_status                                    as order_status,
    coalesce(d.delivery_status, 'Не передан в доставку') as delivery_status,
    -- меры
    i.lines                                           as lines,
    i.items_quantity                                  as items_quantity,
    round(i.goods_amount, 2)                          as goods_amount,
    o.delivery_cost                                   as delivery_cost,
    round(i.goods_amount + o.delivery_cost, 2)        as order_amount,
    round(i.margin_amount, 2)                         as margin_amount,
    round(i.refund_amount, 2)                         as refund_amount,
    d.distance_km                                     as distance_km,
    round(dateDiff('minute', o.created_at, d.shipped_at) / 60, 1)   as hours_to_ship,
    round(dateDiff('minute', d.shipped_at, d.delivered_at) / 1440, 2) as delivery_days,
    round(dateDiff('minute', d.promised_at, d.delivered_at) / 1440, 2) as delay_days,
    if(d.delivered_at is null, null, d.delivered_at <= d.promised_at) as is_on_time,
    d.customer_rating                                 as customer_rating
from {{ ref('stg_orders') }} o
inner join items i on i.order_id = o.order_id
left join {{ ref('stg_payments') }} p on p.order_id = o.order_id
left join {{ ref('stg_deliveries') }} d on d.order_id = o.order_id
