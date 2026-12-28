{{ config(engine='MergeTree()', order_by='geography_key') }}
-- Измерение «География»: иерархия Федеральный округ -> Регион -> Город
select
    toUInt32(city_id)  as geography_key,
    city,
    population,
    multiIf(population >= 1000000, 'Миллионник', population >= 500000, 'Крупный', population >= 250000, 'Большой', 'Средний')
                       as city_size,
    region,
    region_iso,
    federal_district
from {{ ref('stg_geography') }}
