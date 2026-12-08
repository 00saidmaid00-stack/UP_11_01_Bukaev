-- =====================================================================
-- tests/02_roles_check.sql — проверка прав прикладных ролей (A10, A11).
-- Выполняется ОТДЕЛЬНЫМИ подключениями под каждой ролью:
--   psql -h localhost -U bukaev_operator -d service_center_bukaev -e -f tests/02_roles_check.sql
--   psql -h localhost -U bukaev_observer -d service_center_bukaev -e -f tests/02_roles_check.sql
-- Разрешённые изменения выполняются внутри BEGIN … ROLLBACK, поэтому
-- данные не меняются. Запрещённые операции должны завершаться ошибкой
-- «permission denied» (нет доступа).
-- =====================================================================

SET search_path TO service_center;

SELECT current_user, session_user;

-- Права PUBLIC в собственной базе и схеме (ожидается f во всех столбцах)
SELECT has_database_privilege('public', 'service_center_bukaev', 'CONNECT')   AS public_connect,
       has_database_privilege('public', 'service_center_bukaev', 'TEMPORARY') AS public_temp,
       has_schema_privilege('public', 'service_center', 'USAGE')              AS public_usage,
       has_table_privilege('public', 'service_center.orders', 'SELECT')       AS public_select_orders;

-- Сводка прав текущей роли на таблицы схемы
SELECT c.relname AS table_name,
       has_table_privilege(c.oid, 'SELECT') AS sel,
       has_table_privilege(c.oid, 'INSERT') AS ins,
       has_table_privilege(c.oid, 'UPDATE') AS upd,
       has_table_privilege(c.oid, 'DELETE') AS del,
       pg_get_userbyid(c.relowner)          AS owner
FROM pg_class c
JOIN pg_namespace n ON n.oid = c.relnamespace
WHERE n.nspname = 'service_center' AND c.relkind = 'r'
ORDER BY c.relname;

-- ---------- Ожидается УСПЕХ для обеих ролей ----------
-- R1. Чтение рабочих таблиц
SELECT COUNT(*) AS orders_visible FROM orders;
SELECT COUNT(*) AS clients_visible FROM clients;

-- ---------- Ожидается УСПЕХ для оператора, ОТКАЗ для наблюдателя ----------
-- R2. Создание заказа (откатывается)
BEGIN;
INSERT INTO orders (device_id, employee_id, planned_end_date, status)
VALUES (1, 1, CURRENT_DATE + 5, 'принят')
RETURNING order_id, status;
ROLLBACK;

-- R3. Добавление позиции в существующий заказ (откатывается)
BEGIN;
INSERT INTO order_items (order_id, service_id, quantity, fixed_price)
VALUES (50, 4, 1, 1500.00)
RETURNING order_item_id, order_id, service_id;
ROLLBACK;

-- R4. Изменение статуса заказа (откатывается)
BEGIN;
UPDATE orders SET status = 'выполняется' WHERE order_id = 50 RETURNING order_id, status;
ROLLBACK;

-- R5. Изменение позиции заказа (откатывается)
BEGIN;
UPDATE order_items SET quantity = quantity + 1 WHERE order_item_id = 1 RETURNING order_item_id, quantity;
ROLLBACK;

-- ---------- Ожидается ОТКАЗ для обеих ролей ----------
-- R6. Удаление записей
DELETE FROM order_items WHERE order_item_id = 1;
DELETE FROM orders WHERE order_id = 1;
TRUNCATE order_items;
-- R7. Изменение справочников
INSERT INTO clients (full_name, phone) VALUES ('Проверка прав', '+70000000077');
UPDATE services SET current_price = 1 WHERE service_id = 1;
DELETE FROM employees WHERE employee_id = 5;
-- R8. Изменение структуры (DDL)
CREATE TABLE service_center.roles_check (id int);
CREATE TABLE public.roles_check (id int);
ALTER TABLE orders ADD COLUMN roles_check int;
DROP TABLE order_items;
-- R9. Управление ролями
CREATE ROLE bukaev_roles_check;
