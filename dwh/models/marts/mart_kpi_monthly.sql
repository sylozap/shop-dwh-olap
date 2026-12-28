{{ config(engine='MergeTree()', order_by='month_start') }}
-- Ключевые показатели по месяцам с динамикой к прошлому месяцу (MoM) и году (YoY)
with monthly as (
    select
        toStartOfMonth(created_at)                              as month_start,
        countIf(order_status != 'Отменён')                      as orders,
        uniqExactIf(customer_key, order_status != 'Отменён')    as buyers,
        sumIf(goods_amount, order_status != 'Отменён')          as revenue,
        sumIf(margin_amount, order_status != 'Отменён')         as margin,
        sumIf(refund_amount, order_status != 'Отменён')         as refunds,
        countIf(order_status = 'Отменён') / count()             as cancel_rate,
        avgIf(is_on_time, delivered_at is not null)             as on_time_rate,
        avg(customer_rating)                                    as avg_rating
    from {{ ref('fact_orders') }}
    group by month_start
)
select
    month_start,
    formatDateTime(month_start, '%Y-%m')                              as year_month,
    orders, buyers,
    round(revenue, 2)                                                 as revenue,
    round(margin, 2)                                                  as margin,
    round(margin / revenue, 4)                                        as margin_pct,
    round(revenue / orders, 2)                                        as avg_order_value,
    round(refunds / revenue, 4)                                       as refund_rate,
    round(cancel_rate, 4)                                             as cancel_rate,
    round(on_time_rate, 4)                                            as on_time_rate,
    round(avg_rating, 3)                                              as avg_rating,
    round(revenue / nullIf(lagInFrame(revenue, 1) over w, 0) - 1, 4)  as revenue_mom,
    round(revenue / nullIf(lagInFrame(revenue, 12) over w, 0) - 1, 4) as revenue_yoy
from monthly
window w as (order by month_start rows between unbounded preceding and current row)
