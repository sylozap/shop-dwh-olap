{{ config(engine='MergeTree()', order_by='customer_key') }}
-- Измерение «Клиент» (SCD тип 1). Ссылается на dim_geography (снежинка).
with toDate('{{ var("report_date") }}') as report_date
select
    toUInt32(c.customer_id)                             as customer_key,
    c.full_name                                         as full_name,
    c.gender                                            as gender,
    c.birth_date                                        as birth_date,
    dateDiff('year', c.birth_date, report_date)         as age,
    multiIf(age < 25, '18–24', age < 35, '25–34', age < 45, '35–44', age < 55, '45–54', '55+') as age_group,
    toUInt32(c.city_id)                                 as geography_key,
    toDate(c.registered_at)                             as registration_date,
    formatDateTime(c.registered_at, '%Y-%m')            as registration_cohort
from {{ ref('stg_customers') }} c
