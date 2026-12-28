{{ config(engine='MergeTree()', order_by='category_key') }}
-- Измерение «Категория»: иерархия Категория -> Подкатегория
select distinct
    toUInt16(subcategory_id) as category_key,
    subcategory,
    category
from {{ ref('stg_products') }}
