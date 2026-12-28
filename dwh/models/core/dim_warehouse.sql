{{ config(engine='MergeTree()', order_by='warehouse_key') }}
select
    toUInt16(warehouse_id) as warehouse_key,
    warehouse,
    toUInt32(city_id)      as geography_key,
    capacity_m3
from {{ ref('stg_warehouses') }}
