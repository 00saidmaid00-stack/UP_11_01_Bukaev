-- =====================================================================
-- tests/01_constraints_check.sql — негативные проверки ограничений
-- (критерии A03, A04, A07, а также ON DELETE RESTRICT).
-- Хранятся отдельно от сценария развёртывания. Каждая проверка —
-- отдельная команда, которая ДОЛЖНА завершиться ошибкой; данные при этом
-- не изменяются. Запуск без ON_ERROR_STOP, с выводом команд:
--   psql -h localhost -U <роль_владельца> -d service_center_bukaev -e \
--        -f tests/01_constraints_check.sql > evidence/constraints_check.txt 2>&1
-- =====================================================================

SET search_path TO service_center;

-- Состояние до проверок
SELECT (SELECT COUNT(*) FROM clients) AS clients, (SELECT COUNT(*) FROM devices) AS devices,
       (SELECT COUNT(*) FROM orders)  AS orders,  (SELECT COUNT(*) FROM order_items) AS items;

-- ---------- A03. Несуществующий обязательный внешний ключ ----------
-- A03.1 устройство несуществующего клиента
INSERT INTO devices (client_id, device_type, brand_model, serial_number)
VALUES (999999, 'Смартфон', 'Проверка FK', 'CHK-FK-1');
-- A03.2 заказ на несуществующее устройство
INSERT INTO orders (device_id, employee_id, status) VALUES (999999, 1, 'принят');
-- A03.3 заказ с несуществующим сотрудником
INSERT INTO orders (device_id, employee_id, status) VALUES (1, 999999, 'принят');
-- A03.4 позиция несуществующего заказа
INSERT INTO order_items (order_id, service_id, quantity, fixed_price) VALUES (999999, 1, 1, 500);
-- A03.5 позиция с несуществующей услугой
INSERT INTO order_items (order_id, service_id, quantity, fixed_price) VALUES (1, 999999, 1, 500);

-- ---------- A04. UNIQUE, CHECK, NOT NULL ----------
-- A04.1 дубликат телефона клиента (UNIQUE)
INSERT INTO clients (full_name, phone)
SELECT 'Дубликат телефона', phone FROM clients WHERE client_id = 1;
-- A04.2 дубликат серийного номера устройства (UNIQUE)
INSERT INTO devices (client_id, device_type, brand_model, serial_number)
SELECT 1, 'Смартфон', 'Дубликат', serial_number FROM devices WHERE device_id = 1;
-- A04.3 дубликат наименования услуги (UNIQUE)
INSERT INTO services (name, current_price) VALUES ('Диагностика', 100);
-- A04.4 недопустимый статус заказа (CHECK)
INSERT INTO orders (device_id, employee_id, status) VALUES (1, 1, 'потерян');
-- A04.5 нулевое количество в позиции (CHECK)
INSERT INTO order_items (order_id, service_id, quantity, fixed_price) VALUES (1, 1, 0, 500);
-- A04.6 отрицательная цена позиции (CHECK)
INSERT INTO order_items (order_id, service_id, quantity, fixed_price) VALUES (1, 1, 1, -1);
-- A04.7 отрицательная цена в прайсе (CHECK)
UPDATE services SET current_price = -100 WHERE service_id = 1;
-- A04.8 завершённый заказ без фактической даты (CHECK бизнес-правила)
UPDATE orders SET status = 'завершён', actual_end_date = NULL WHERE order_id = 50;
-- A04.9 фактическая дата у незавершённого заказа (CHECK бизнес-правила)
UPDATE orders SET actual_end_date = accepted_date WHERE order_id = 50;
-- A04.10 плановая дата раньше даты приёма (CHECK)
UPDATE orders SET planned_end_date = accepted_date - 1 WHERE order_id = 49;
-- A04.11 обязательное поле не заполнено (NOT NULL): ФИО клиента
INSERT INTO clients (full_name, phone) VALUES (NULL, '+70000000099');
-- A04.12 обязательное поле не заполнено (NOT NULL): цена позиции
INSERT INTO order_items (order_id, service_id, quantity, fixed_price) VALUES (1, 1, 1, NULL);

-- ---------- Ссылочная целостность при удалении (ON DELETE RESTRICT) ----------
-- R.1 клиент с устройствами, по которым есть заказы
DELETE FROM clients WHERE client_id = 1;
-- R.2 сотрудник, назначенный на заказы
DELETE FROM employees WHERE employee_id = 1;
-- R.3 услуга, входящая в заказы
DELETE FROM services WHERE service_id = 1;

-- ---------- A07. Атомарность создания заказа с позициями ----------
-- Заказ вставляется, вторая команда (позиция с несуществующей услугой)
-- падает — транзакция откатывается целиком, заказ не сохраняется.
BEGIN;
INSERT INTO orders (device_id, employee_id, status) VALUES (1, 1, 'принят');
INSERT INTO order_items (order_id, service_id, quantity, fixed_price)
VALUES (currval(pg_get_serial_sequence('service_center.orders', 'order_id')), 999999, 1, 500);
ROLLBACK;

-- Состояние после проверок: должно совпадать с исходным
SELECT (SELECT COUNT(*) FROM clients) AS clients, (SELECT COUNT(*) FROM devices) AS devices,
       (SELECT COUNT(*) FROM orders)  AS orders,  (SELECT COUNT(*) FROM order_items) AS items;
