-- Pivot (поворот): категории в строках, кварталы в столбцах, мера — выручка, млн руб.
SELECT
    category AS `Категория`,
    round(sumIf(net_amount, year_quarter = '2025-Q1') / 1e6, 1) AS `2025-Q1`,
    round(sumIf(net_amount, year_quarter = '2025-Q2') / 1e6, 1) AS `2025-Q2`,
    round(sumIf(net_amount, year_quarter = '2025-Q3') / 1e6, 1) AS `2025-Q3`,
    round(sumIf(net_amount, year_quarter = '2025-Q4') / 1e6, 1) AS `2025-Q4`,
    round(sumIf(net_amount, year = 2025) / 1e6, 1)              AS `Итого 2025`,
    round(sumIf(net_amount, year = 2025) / sumIf(net_amount, year = 2024) * 100 - 100, 1) AS `Рост к 2024, %`
FROM marts.mart_sales_cube
WHERE NOT is_cancelled
GROUP BY category
ORDER BY `Итого 2025` DESC
