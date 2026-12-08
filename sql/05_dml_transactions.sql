-- =====================================================================
-- 05_dml_transactions.sql — изменение данных и транзакции D01–D04.
-- Выполнять в целевой базе после 03_seed.sql:
--   psql -h localhost -U <роль_владельца> -d service_center_bukaev -f sql/05_dml_transactions.sql
-- Основной набор данных не разрушается: все изменения выполняются над
-- отдельной тестовой записью (клиент с телефоном +70000000001 и устройство
-- с серийным номером TEST-D01-0001), которая удаляется в D03.
-- После полного выполнения скрипта база возвращается к 50 заказам и
-- 100 позициям.
-- =====================================================================

SET search_path TO service_center;

-- ---------------------------------------------------------------------
-- D01. Создание заказа и его позиций в одной транзакции (COMMIT).
--      Цена позиций берётся из каталога на момент оформления.
-- ---------------------------------------------------------------------
BEGIN;

INSERT INTO clients (full_name, phone)
VALUES ('Тестов Тест Тестович (D01)', '+70000000001');

INSERT INTO devices (client_id, device_type, brand_model, serial_number)
SELECT client_id, 'Смартфон', 'Тестовая модель D01', 'TEST-D01-0001'
FROM clients
WHERE phone = '+70000000001';

INSERT INTO orders (device_id, employee_id, planned_end_date, status)
SELECT d.device_id, 2, CURRENT_DATE + 7, 'принят'   -- accepted_date = CURRENT_DATE по умолчанию
FROM devices AS d
WHERE d.serial_number = 'TEST-D01-0001';

INSERT INTO order_items (order_id, service_id, quantity, fixed_price)
SELECT o.order_id, s.service_id, 1, s.current_price
FROM orders   AS o
JOIN devices  AS d ON d.device_id = o.device_id
JOIN services AS s ON s.name IN ('Диагностика', 'Замена аккумулятора')
WHERE d.serial_number = 'TEST-D01-0001';

COMMIT;

-- Проверка D01: заказ и две позиции сохранены
SELECT o.order_id, o.accepted_date, o.planned_end_date, o.status,
       COUNT(oi.order_item_id)           AS items_count,
       SUM(oi.quantity * oi.fixed_price) AS order_total
FROM orders AS o
JOIN devices AS d ON d.device_id = o.device_id
LEFT JOIN order_items AS oi ON oi.order_id = o.order_id
WHERE d.serial_number = 'TEST-D01-0001'
GROUP BY o.order_id;

-- ---------------------------------------------------------------------
-- D02. Изменение статуса заказа и связанных с завершением полей:
--      тестовый заказ переводится в «завершён» с фактической датой.
-- ---------------------------------------------------------------------
BEGIN;

UPDATE orders AS o
SET status          = 'завершён',
    actual_end_date = CURRENT_DATE
FROM devices AS d
WHERE d.device_id = o.device_id
  AND d.serial_number = 'TEST-D01-0001';

COMMIT;

-- Проверка D02
SELECT o.order_id, o.status, o.accepted_date, o.actual_end_date
FROM orders AS o
JOIN devices AS d ON d.device_id = o.device_id
WHERE d.serial_number = 'TEST-D01-0001';

-- ---------------------------------------------------------------------
-- D03. Удаление специально добавленной тестовой записи с соблюдением
--      ссылочной целостности:
--      1) удаляется заказ — его позиции удаляются каскадно (ON DELETE CASCADE);
--      2) удаляется тестовый клиент — его устройство удаляется каскадно.
--      Удалить клиента раньше заказа нельзя: orders → devices ON DELETE RESTRICT
--      (эта негативная проверка зафиксирована в tests/01_constraints_check.sql).
-- ---------------------------------------------------------------------
BEGIN;

DELETE FROM orders AS o
USING devices AS d
WHERE d.device_id = o.device_id
  AND d.serial_number = 'TEST-D01-0001';

DELETE FROM clients
WHERE phone = '+70000000001';

COMMIT;

-- Проверка D03: тестовых записей не осталось, основной набор не изменён
SELECT (SELECT COUNT(*) FROM clients WHERE phone = '+70000000001')            AS test_clients,
       (SELECT COUNT(*) FROM devices WHERE serial_number = 'TEST-D01-0001')   AS test_devices,
       (SELECT COUNT(*) FROM orders)                                          AS orders_total,
       (SELECT COUNT(*) FROM order_items)                                     AS items_total;

-- ---------------------------------------------------------------------
-- D04. Изменение в транзакции с ROLLBACK: повышение всех цен прайса на 10 %
--      отменяется, исходные цены сохраняются.
-- ---------------------------------------------------------------------
SELECT SUM(current_price) AS price_sum_before FROM services;

BEGIN;

UPDATE services
SET current_price = ROUND(current_price * 1.10, 2);

SELECT SUM(current_price) AS price_sum_inside_transaction FROM services;

ROLLBACK;

SELECT SUM(current_price) AS price_sum_after_rollback FROM services;
