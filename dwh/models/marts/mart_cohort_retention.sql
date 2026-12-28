{{ config(engine='MergeTree()', order_by='(cohort_month, months_since_first)') }}
-- Когортный анализ удержания: когорта = месяц первой покупки
with orders as (
    select customer_key, toStartOfMonth(created_at) as order_month, goods_amount
    from {{ ref('fact_orders') }}
    where order_status != 'Отменён'
),
first_orders as (
    select customer_key, min(order_month) as cohort_month from orders group by customer_key
),
cohort_sizes as (
    select cohort_month, uniqExact(customer_key) as cohort_size from first_orders group by cohort_month
)
select
    f.cohort_month                                          as cohort_month,
    formatDateTime(f.cohort_month, '%Y-%m')                 as cohort,
    toUInt16(dateDiff('month', f.cohort_month, o.order_month)) as months_since_first,
    s.cohort_size                                           as cohort_size,
    uniqExact(o.customer_key)                               as active_customers,
    round(active_customers / s.cohort_size, 4)              as retention_rate,
    round(sum(o.goods_amount), 2)                           as revenue
from orders o
inner join first_orders f on f.customer_key = o.customer_key
inner join cohort_sizes s on s.cohort_month = f.cohort_month
group by f.cohort_month, cohort, months_since_first, s.cohort_size
