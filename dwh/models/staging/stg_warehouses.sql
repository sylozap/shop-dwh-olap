select warehouse_id, name as warehouse, city_id, capacity_m3
from {{ source('shop', 'warehouses') }}
