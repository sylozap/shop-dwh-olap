-- Позиции заказа, дополненные возвратами (агрегированы на уровень позиции)
with returns as (
    select
        order_item_id,
        sum(quantity)                 as returned_quantity,
        sum(toFloat64(refund_amount)) as refund_amount,
        min(toDateTime(returned_at))  as first_returned_at
    from {{ source('shop', 'returns') }}
    group by order_item_id
)
select
    i.order_item_id                           as order_item_id,
    i.order_id                                as order_id,
    i.product_id                              as product_id,
    toUInt16(i.quantity)                      as quantity,
    toFloat64(i.unit_price)                   as unit_price,
    toFloat64(i.unit_cost)                    as unit_cost,
    toFloat64(i.discount)                     as discount,
    toUInt16(coalesce(r.returned_quantity, 0)) as returned_quantity,
    coalesce(r.refund_amount, 0)              as refund_amount,
    r.first_returned_at                       as returned_at
from {{ source('shop', 'order_items') }} i
left join returns r on r.order_item_id = i.order_item_id
