-- =====================================================================
-- 06_benchmark_data.sql — дополнительный нагрузочный набор для проверки
-- индексов. Выполнять ПОСЛЕ 03_seed.sql (и, при демонстрации, после
-- 04/05), до 07_indexes.sql:
--   psql -h localhost -U <роль_владельца> -d service_center_bukaev -f sql/06_benchmark_data.sql
--
-- Добавляет: 2 000 клиентов, 3 000 устройств, 10 000 заказов (итого
-- 10 050) и около 20 000 позиций. Генерация через generate_series;
-- значения вычисляются детерминированными формулами (без random()),
-- поэтому повторный запуск на чистой базе даёт тот же набор.
-- Все зависимости корректны: устройства ссылаются на новых клиентов,
-- заказы — на новые устройства и существующих сотрудников 1–4
-- (стажёр, id 5, по-прежнему без заказов), позиции — на новые заказы.
-- Даты приёма — с 01.01.2023 по 01.12.2026 (~7 заказов в день).
-- =====================================================================

BEGIN;

SET search_path TO service_center;

-- 1. Нагрузочные клиенты: телефоны +7999XXXXXXX не пересекаются с основным набором
INSERT INTO clients (full_name, phone)
SELECT 'Нагрузочный клиент ' || lpad(g::text, 4, '0'),
       '+7999' || lpad(g::text, 7, '0')
FROM generate_series(1, 2000) AS g;

-- 2. Нагрузочные устройства: у половины клиентов по два устройства
INSERT INTO devices (client_id, device_type, brand_model, serial_number)
SELECT c.client_id,
       (ARRAY['Смартфон', 'Ноутбук', 'Планшет', 'Телевизор',
              'Игровая приставка', 'Принтер'])[1 + g % 6],
       (ARRAY['Samsung', 'Apple', 'Xiaomi', 'Lenovo', 'ASUS',
              'HP', 'Huawei', 'Acer', 'LG', 'Sony'])[1 + (g * 7) % 10]
           || ' Model ' || (100 + g % 900),
       'LD-' || lpad(g::text, 6, '0')
FROM generate_series(1, 3000) AS g
JOIN clients AS c
  ON c.phone = '+7999' || lpad((1 + (g - 1) % 2000)::text, 7, '0');

-- 3. Нагрузочные заказы (10 000).
--    Заказы старше 01.10.2026 закрыты (95 % завершены, 5 % отменены);
--    более поздние распределены по всем четырём статусам.
INSERT INTO orders (device_id, employee_id, accepted_date,
                    planned_end_date, actual_end_date, status)
SELECT d.device_id,
       1 + g % 4,
       x.acc,
       CASE WHEN g % 10 = 0 THEN NULL                 -- плановая дата неизвестна
            ELSE x.acc + (3 + g % 12) END,
       CASE WHEN x.st = 'завершён' THEN x.acc + (1 + g % 14) END,
       x.st
FROM generate_series(1, 10000) AS g
CROSS JOIN LATERAL (
    SELECT acc,
           CASE
               WHEN acc < DATE '2026-10-01' THEN
                   CASE WHEN g % 20 = 0 THEN 'отменён' ELSE 'завершён' END
               ELSE (ARRAY['принят', 'выполняется', 'завершён', 'отменён'])[1 + g % 4]
           END AS st
    FROM (SELECT DATE '2023-01-01' + (g * 97) % 1431 AS acc) AS a
) AS x
JOIN devices AS d
  ON d.serial_number = 'LD-' || lpad((1 + (g * 37) % 3000)::text, 6, '0');

-- 4. Позиции нагрузочных заказов: от 1 до 3 разных услуг в заказе.
--    Цена — текущая цена прайса; для заказов до 2025 года — на 10 % ниже
--    (имитация исторической цены на момент оформления).
INSERT INTO order_items (order_id, service_id, quantity, fixed_price)
SELECT o.order_id,
       s.service_id,
       1 + ((o.order_id + n) % 5 = 0)::int,
       CASE WHEN o.accepted_date < DATE '2025-01-01'
            THEN ROUND(s.current_price * 0.90, 2)
            ELSE s.current_price END
FROM orders  AS o
JOIN devices AS d ON d.device_id = o.device_id
CROSS JOIN LATERAL generate_series(1, 1 + o.order_id % 3) AS n
JOIN services AS s ON s.service_id = 1 + (o.order_id * 3 + n * 7) % 10
WHERE d.serial_number LIKE 'LD-%';

COMMIT;

-- Обновление статистики планировщика после массовой загрузки
ANALYZE clients, devices, employees, services, orders, order_items;

-- Контроль объёмов
SELECT 'clients' AS table_name, COUNT(*) AS rows FROM clients
UNION ALL SELECT 'devices',     COUNT(*) FROM devices
UNION ALL SELECT 'employees',   COUNT(*) FROM employees
UNION ALL SELECT 'services',    COUNT(*) FROM services
UNION ALL SELECT 'orders',      COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items;

SELECT status, COUNT(*) AS orders, MIN(accepted_date) AS first_date, MAX(accepted_date) AS last_date
FROM orders
GROUP BY status
ORDER BY status;
