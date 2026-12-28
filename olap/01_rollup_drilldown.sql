-- Roll-up / Drill-down по иерархии «География»: федеральный округ -> регион
-- Выручка за 2025 год, промежуточные и общий итоги формирует GROUP BY ROLLUP
SELECT
    if(grouping(federal_district) = 1, 'ВСЕГО', federal_district)             AS `Федеральный округ`,
    if(grouping(region) = 1, if(grouping(federal_district) = 1, '', 'Итого по округу'), region) AS `Регион`,
    round(sum(net_amount) / 1e6, 1)                                           AS `Выручка, млн руб.`,
    uniqExact(order_id)                                                       AS `Заказы`,
    round(sum(margin_amount) / sum(net_amount) * 100, 1)                      AS `Маржа, %`
FROM marts.mart_sales_cube
WHERE year = 2025 AND NOT is_cancelled
GROUP BY ROLLUP(federal_district, region)
ORDER BY grouping(federal_district), federal_district, grouping(region), `Выручка, млн руб.` DESC
