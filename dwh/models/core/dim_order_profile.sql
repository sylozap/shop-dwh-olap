{{ config(engine='MergeTree()', order_by='order_profile_key') }}
-- «Мусорное» (junk) измерение: все комбинации низкокардинальных атрибутов заказа
select
    toUInt32(cityHash64(channel, payment_method, delivery_type, toUInt8(has_promo)) % 4294967295) as order_profile_key,
    channel,
    payment_method,
    delivery_type,
    if(has_promo, 'С промокодом', 'Без промокода') as promo_usage
from (
    select *
    from (select arrayJoin(['Сайт', 'Мобильное приложение', 'Маркетплейс']) as channel) ch
    cross join (select arrayJoin(['Банковская карта', 'СБП', 'При получении', 'Рассрочка']) as payment_method) pm
    cross join (select arrayJoin(['Курьер', 'Пункт выдачи', 'Почта']) as delivery_type) dt
    cross join (select arrayJoin([1, 0]) as has_promo) hp
)
