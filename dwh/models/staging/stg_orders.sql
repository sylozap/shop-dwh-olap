-- Заказ: коды статусов и справочных значений переведены в бизнес-термины
select
    o.order_id                                   as order_id,
    o.customer_id                                as customer_id,
    toDateTime(o.created_at)                     as created_at,
    transform(o.status,
        ['created', 'paid', 'shipped', 'delivered', 'cancelled', 'returned'],
        ['Создан', 'Оплачен', 'В доставке', 'Доставлен', 'Отменён', 'Возвращён'], 'Неизвестно')
                                                 as order_status,
    transform(o.channel, ['web', 'mobile_app', 'marketplace'], ['Сайт', 'Мобильное приложение', 'Маркетплейс'], 'Прочее')
                                                 as channel,
    transform(o.payment_method, ['card', 'sbp', 'cash_on_delivery', 'installments'],
        ['Банковская карта', 'СБП', 'При получении', 'Рассрочка'], 'Прочее')
                                                 as payment_method,
    transform(o.delivery_type, ['courier', 'pickup_point', 'post'], ['Курьер', 'Пункт выдачи', 'Почта'], 'Прочее')
                                                 as delivery_type,
    o.delivery_city_id                           as delivery_city_id,
    o.warehouse_id                               as warehouse_id,
    p.code                                       as promo_code,
    toFloat64(coalesce(p.discount_pct, 0))       as promo_discount_pct,
    toFloat64(o.delivery_cost)                   as delivery_cost
from {{ source('shop', 'orders') }} o
left join {{ source('shop', 'promo_codes') }} p on p.promo_id = o.promo_id
