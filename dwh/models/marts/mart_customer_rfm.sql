{{ config(engine='MergeTree()', order_by='customer_key') }}
-- RFM-сегментация клиентов на отчётную дату (Recency, Frequency, Monetary — квинтили 1..5)
with toDate('{{ var("report_date") }}') as report_date,
base as (
    select
        customer_key,
        dateDiff('day', max(toDate(created_at)), report_date) as recency_days,
        count()                                               as frequency,
        sum(goods_amount)                                     as monetary,
        min(toDate(created_at))                               as first_order_date
    from {{ ref('fact_orders') }}
    where order_status != 'Отменён'
    group by customer_key
),
scored as (
    select *,
        6 - ntile(5) over (order by recency_days)             as r_score,
        ntile(5) over (order by frequency, monetary)          as f_score,
        ntile(5) over (order by monetary)                     as m_score
    from base
)
select
    s.customer_key as customer_key, c.gender as gender, c.age_group as age_group, g.federal_district as federal_district, g.city as city,
    s.first_order_date, s.recency_days, s.frequency, round(s.monetary, 2) as monetary,
    s.r_score, s.f_score, s.m_score,
    concat(toString(r_score), toString(f_score), toString(m_score)) as rfm_code,
    multiIf(
        r_score >= 4 and f_score >= 4,                 'Чемпионы',
        r_score >= 3 and f_score >= 3,                 'Лояльные',
        r_score >= 4 and f_score <= 2,                 'Новички',
        r_score = 3 and f_score <= 2,                  'Перспективные',
        r_score <= 2 and f_score >= 4,                 'Нельзя потерять',
        r_score <= 2 and f_score = 3,                  'В зоне риска',
        'Спящие / ушедшие')                            as segment
from scored s
inner join {{ ref('dim_customer') }} c on c.customer_key = s.customer_key
inner join {{ ref('dim_geography') }} g on g.geography_key = c.geography_key
