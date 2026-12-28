{{ config(engine='MergeTree()', order_by='courier_key') }}
-- Ключ 0 — «Не назначен» (заказ отменён до передачи в доставку)
select
    toUInt32(courier_id)     as courier_key,
    full_name,
    delivery_company,
    if(is_own_company, 'Собственная', 'Партнёрская') as company_type,
    transport_type,
    toUInt16(warehouse_id)   as warehouse_key,
    hired_date
from {{ ref('stg_couriers') }}
union all
select 0, 'Не назначен', 'Не назначен', 'Не назначен', 'Не назначен', 0, toDate('1970-01-01')
