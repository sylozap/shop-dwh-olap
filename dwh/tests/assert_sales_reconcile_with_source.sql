-- Сверка хранилища с источником: выручка по позициям должна совпадать до копейки
select abs(dwh_total - src_total) as diff
from (
    select
        (select sum(net_amount) from {{ ref('fact_sales') }}) as dwh_total,
        (select sum(toFloat64(quantity) * toFloat64(unit_price) - toFloat64(discount)) from {{ source('shop', 'order_items') }}) as src_total
)
where diff > 1
