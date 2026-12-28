-- Первая успешная оплата заказа
select
    order_id,
    min(toDateTime(paid_at)) as paid_at,
    sum(toFloat64(amount))   as paid_amount
from {{ source('shop', 'payments') }}
where status = 'success'
group by order_id
