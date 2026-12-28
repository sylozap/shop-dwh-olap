-- Slice & Dice: срез «Сибирский ФО, декабрь 2025» и сравнение служб доставки с «обычным» месяцем
SELECT
    delivery_company AS `Служба доставки`,
    countIf(month = 10)                                                      AS `Заказы, окт.`,
    round(avgIf(is_on_time, month = 10 AND delivery_status = 'Доставлено') * 100, 1) AS `В срок, окт., %`,
    countIf(month = 12)                                                      AS `Заказы, дек.`,
    round(avgIf(is_on_time, month = 12 AND delivery_status = 'Доставлено') * 100, 1) AS `В срок, дек., %`,
    round(avgIf(delivery_days, month = 12 AND delivery_status = 'Доставлено'), 1)     AS `Ср. срок, дек., дн.`
FROM marts.mart_orders_delivery
WHERE federal_district = 'Сибирский ФО' AND year = 2025 AND month IN (10, 12)
  AND delivery_company != 'Не назначен'
GROUP BY delivery_company
ORDER BY `В срок, дек., %` DESC
