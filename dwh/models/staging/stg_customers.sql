select
    customer_id,
    trim(full_name)                       as full_name,
    lower(trim(email))                    as email,
    if(gender = 'F', 'Женский', 'Мужской') as gender,
    birth_date,
    city_id,
    toDateTime(registered_at)             as registered_at
from {{ source('shop', 'customers') }}
