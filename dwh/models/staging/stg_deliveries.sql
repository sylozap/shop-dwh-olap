select
    delivery_id,
    order_id,
    courier_id,
    toDateTime(shipped_at)    as shipped_at,
    toDateTime(promised_at)   as promised_at,
    toDateTime(delivered_at)  as delivered_at,
    transform(status, ['in_transit', 'delivered', 'failed'], ['В пути', 'Доставлено', 'Не доставлено'], 'Прочее') as delivery_status,
    toFloat64(distance_km)    as distance_km,
    customer_rating
from {{ source('shop', 'deliveries') }}
