{{ config(engine='MergeTree()', order_by='(date_key, product_key, order_id)',
          partition_by='toYear(order_datetime)') }}
-- Факт «Продажи». Зерно: позиция заказа.
select
    i.order_item_id                                            as order_item_id,
    i.order_id                                                 as order_id,              -- вырожденное измерение
    toUInt32(toYYYYMMDD(o.created_at))                         as date_key,
    o.created_at                                               as order_datetime,
    toUInt32(o.customer_id)                                    as customer_key,
    toUInt32(i.product_id)                                     as product_key,
    toUInt32(o.delivery_city_id)                               as geography_key,
    toUInt16(o.warehouse_id)                                   as warehouse_key,
    toUInt32(cityHash64(o.channel, o.payment_method, o.delivery_type,
        toUInt8(o.promo_code is not null)) % 4294967295) as order_profile_key,
    o.order_status                                             as order_status,
    o.promo_code                                               as promo_code,
    o.order_status = 'Отменён'                                 as is_cancelled,
    -- меры
    i.quantity                                                 as quantity,
    round(i.quantity * i.unit_price, 2)                        as gross_amount,
    i.discount                                                 as discount_amount,
    round(i.quantity * i.unit_price - i.discount, 2)           as net_amount,
    round(i.quantity * i.unit_cost, 2)                         as cost_amount,
    round(i.quantity * (i.unit_price - i.unit_cost) - i.discount, 2) as margin_amount,
    i.returned_quantity                                        as returned_quantity,
    i.refund_amount                                            as refund_amount
from {{ ref('stg_order_items') }} i
inner join {{ ref('stg_orders') }} o on o.order_id = i.order_id
