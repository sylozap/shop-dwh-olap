-- Город с полной географической иерархией (город -> регион -> федеральный округ)
select
    c.city_id                          as city_id,
    trim(c.name)                       as city,
    c.population                       as population,
    r.region_id                        as region_id,
    trim(r.name)                       as region,
    upper(r.iso_code)                  as region_iso,
    concat(r.federal_district, ' ФО')  as federal_district
from {{ source('shop', 'cities') }} c
inner join {{ source('shop', 'regions') }} r on r.region_id = c.region_id
