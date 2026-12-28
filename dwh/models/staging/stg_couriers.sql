select
    c.courier_id      as courier_id,
    c.full_name       as full_name,
    d.name            as delivery_company,
    d.is_own          as is_own_company,
    transform(c.transport_type, ['foot', 'bike', 'car', 'truck'], ['Пеший', 'Велосипед', 'Легковой авто', 'Грузовик'], 'Прочее')
                      as transport_type,
    c.warehouse_id    as warehouse_id,
    c.hired_at        as hired_date
from {{ source('shop', 'couriers') }} c
inner join {{ source('shop', 'delivery_companies') }} d on d.company_id = c.company_id
