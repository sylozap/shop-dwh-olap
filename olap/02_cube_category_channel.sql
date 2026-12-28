-- CUBE: выручка во всех комбинациях измерений «Категория» и «Канал продаж» (2025 год)
SELECT
    if(grouping(category) = 1, 'Все категории', category) AS `Категория`,
    if(grouping(channel) = 1, 'Все каналы', channel)     AS `Канал`,
    round(sum(net_amount) / 1e6, 1)                      AS `Выручка, млн руб.`
FROM marts.mart_sales_cube
WHERE year = 2025 AND NOT is_cancelled
GROUP BY CUBE(category, channel)
ORDER BY grouping(category), category, grouping(channel), `Выручка, млн руб.` DESC
