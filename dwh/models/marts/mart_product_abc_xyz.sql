{{ config(engine='MergeTree()', order_by='product_key') }}
-- ABC-XYZ-анализ ассортимента за последние 12 месяцев отчётного периода.
-- ABC: вклад в выручку (A — первые 80 %, B — следующие 15 %, C — остальные 5 %).
-- XYZ: коэффициент вариации ежемесячных продаж в штуках (X ≤ 25 %, Y ≤ 50 %, Z — выше; шкала для товаров с сезонным спросом).
with toDate('{{ var("report_date") }}') as report_date,
monthly as (
    select product_key, toStartOfMonth(order_datetime) as month_start,
           sum(quantity) as qty, sum(net_amount) as revenue
    from {{ ref('fact_sales') }}
    where not is_cancelled
      and toDate(order_datetime) > addMonths(report_date, -12) and toDate(order_datetime) <= report_date
    group by product_key, month_start
),
per_product as (
    -- месяцы без продаж учитываются как нули: делим на 12
    select
        p.product_key                                            as product_key,
        coalesce(sum(m.revenue), 0)                              as revenue_12m,
        coalesce(sum(m.qty), 0)                                  as qty_12m,
        qty_12m / 12                                             as avg_qty,
        sqrt(greatest(coalesce(sum(m.qty * m.qty), 0) / 12 - avg_qty * avg_qty, 0)) / nullIf(avg_qty, 0) as cv
    from {{ ref('dim_product') }} p
    left join monthly m on m.product_key = p.product_key
    group by p.product_key
),
ranked as (
    select *,
        revenue_12m / sum(revenue_12m) over ()                  as revenue_share,
        sum(revenue_12m) over (order by revenue_12m desc, product_key rows between unbounded preceding and current row)
            / sum(revenue_12m) over ()                          as cumulative_share
    from per_product
)
select
    r.product_key                                        as product_key,
    p.sku                                                as sku,
    p.product_name                                       as product_name,
    p.brand                                              as brand,
    cat.category                                         as category,
    cat.subcategory                                      as subcategory,
    p.price_segment                                      as price_segment,
    round(r.revenue_12m, 2)                              as revenue_12m,
    r.qty_12m                                            as qty_12m,
    round(r.revenue_share, 6)                            as revenue_share,
    round(r.cumulative_share, 6)                         as cumulative_share,
    round(r.cv, 4)                                       as variation_coef,
    multiIf(r.cumulative_share - r.revenue_share < 0.80, 'A',
            r.cumulative_share - r.revenue_share < 0.95, 'B', 'C') as abc_class,
    multiIf(r.cv is null, 'Z', r.cv <= 0.25, 'X', r.cv <= 0.50, 'Y', 'Z') as xyz_class,
    concat(abc_class, xyz_class)                         as abc_xyz_class
from ranked r
inner join {{ ref('dim_product') }} p on p.product_key = r.product_key
inner join {{ ref('dim_category') }} cat on cat.category_key = p.category_key
