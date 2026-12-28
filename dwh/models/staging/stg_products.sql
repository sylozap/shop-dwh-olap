-- Товар с подкатегорией, корневой категорией и брендом
select
    p.product_id                  as product_id,
    p.sku                         as sku,
    p.name                        as product_name,
    p.category_id                 as subcategory_id,
    sub.name                      as subcategory,
    root.category_id              as category_id,
    root.name                     as category,
    b.name                        as brand,
    b.country                     as brand_country,
    toFloat64(p.price)            as list_price,
    toFloat64(p.cost)             as list_cost,
    toFloat64(p.weight_kg)        as weight_kg,
    p.is_active                   as is_active,
    toDate(p.created_at)          as created_date
from {{ source('shop', 'products') }} p
inner join {{ source('shop', 'categories') }} sub on sub.category_id = p.category_id
inner join {{ source('shop', 'categories') }} root on root.category_id = sub.parent_id
inner join {{ source('shop', 'brands') }} b on b.brand_id = p.brand_id
