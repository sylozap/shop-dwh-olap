-- Drill-down во времени: эффект открытия склада в Красноярске (март 2025) для городов Восточной Сибири
SELECT
    year_quarter AS `Квартал`,
    warehouse AS `Склад`,
    count()                                                    AS `Заказы`,
    round(avgIf(delivery_days, delivery_status = 'Доставлено'), 2) AS `Ср. срок доставки, дн.`,
    round(avgIf(is_on_time, delivery_status = 'Доставлено') * 100, 1) AS `В срок, %`
FROM marts.mart_orders_delivery
WHERE city IN ('Красноярск', 'Норильск', 'Ачинск', 'Иркутск')
  AND year_quarter BETWEEN '2024-Q3' AND '2025-Q4'
GROUP BY year_quarter, warehouse
ORDER BY year_quarter, warehouse
