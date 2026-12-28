{{ config(engine='MergeTree()', order_by='date_key') }}
-- Календарное измерение с иерархией Год -> Квартал -> Месяц -> День
with toDate('2022-01-01') as start_date
select
    toUInt32(toYYYYMMDD(d))                         as date_key,
    d                                               as date,
    toYear(d)                                       as year,
    toQuarter(d)                                    as quarter,
    concat(toString(toYear(d)), '-Q', toString(toQuarter(d))) as year_quarter,
    toMonth(d)                                      as month,
    arrayElement(['Январь', 'Февраль', 'Март', 'Апрель', 'Май', 'Июнь', 'Июль', 'Август',
                  'Сентябрь', 'Октябрь', 'Ноябрь', 'Декабрь'], toMonth(d)) as month_name,
    formatDateTime(d, '%Y-%m')                      as year_month,
    toStartOfMonth(d)                               as month_start,
    toISOWeek(d)                                    as iso_week,
    toMonday(d)                                     as week_start,
    toDayOfWeek(d)                                  as day_of_week,
    arrayElement(['Пн', 'Вт', 'Ср', 'Чт', 'Пт', 'Сб', 'Вс'], toDayOfWeek(d)) as day_name,
    toDayOfWeek(d) >= 6                             as is_weekend,
    (toMonth(d) = 1 and toDayOfMonth(d) <= 8)
        or formatDateTime(d, '%m-%d') in ('02-23', '03-08', '05-01', '05-09', '06-12', '11-04') as is_holiday,
    multiIf(toMonth(d) in (12, 1, 2), 'Зима', toMonth(d) in (3, 4, 5), 'Весна',
            toMonth(d) in (6, 7, 8), 'Лето', 'Осень') as season
from (select start_date + number as d from numbers(dateDiff('day', start_date, toDate('2027-12-31')) + 1))
