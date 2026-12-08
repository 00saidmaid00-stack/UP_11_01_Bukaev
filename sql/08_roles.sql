-- =====================================================================
-- 08_roles.sql — разграничение доступа: роли оператора и наблюдателя.
-- Выполнять в целевой базе ролью-владельцем объектов, у которой есть
-- атрибут CREATEROLE (на общем сервере — с полномочиями, выданными
-- преподавателем):
--   psql -h localhost -U <роль_владельца> -d service_center_bukaev -f sql/08_roles.sql
--
-- Имена ролей уникальны для общего сервера (префикс bukaev_).
-- ПАРОЛИ В ЭТОМ ФАЙЛЕ НЕ ЗАДАЮТСЯ. После выполнения скрипта владелец
-- назначает их локально интерактивной командой psql (пароль вводится
-- с клавиатуры и передаётся серверу в виде хеша, в историю не попадает):
--   \password bukaev_operator
--   \password bukaev_observer
--
-- Матрица доступа:
--   Роль              | CONNECT | USAGE схемы | SELECT | INSERT/UPDATE          | DELETE | DDL
--   владелец          |    +    |      +      |   +    | все таблицы            |   +    |  +
--   bukaev_operator   |    +    |      +      |   +    | orders, order_items    |   -    |  -
--   bukaev_observer   |    +    |      +      |   +    | -                      |   -    |  -
-- =====================================================================

SET search_path TO service_center;

-- 1. Прикладные роли: только вход, без повышенных атрибутов и наследования
CREATE ROLE bukaev_operator
    LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOREPLICATION NOBYPASSRLS;
CREATE ROLE bukaev_observer
    LOGIN NOSUPERUSER NOCREATEDB NOCREATEROLE NOINHERIT NOREPLICATION NOBYPASSRLS;

COMMENT ON ROLE bukaev_operator IS 'УП 11.01 Букаев: оператор — чтение, создание и изменение заказов';
COMMENT ON ROLE bukaev_observer IS 'УП 11.01 Букаев: наблюдатель — только чтение';

-- 2. Снятие прав PUBLIC в пределах собственной базы и схемы
REVOKE ALL ON DATABASE service_center_bukaev FROM PUBLIC;           -- CONNECT, TEMPORARY
REVOKE ALL ON SCHEMA service_center FROM PUBLIC;
REVOKE CREATE ON SCHEMA public FROM PUBLIC;                         -- для версий < 15
REVOKE ALL ON ALL TABLES    IN SCHEMA service_center FROM PUBLIC;
REVOKE ALL ON ALL SEQUENCES IN SCHEMA service_center FROM PUBLIC;

-- 3. Подключение к базе и использование схемы
GRANT CONNECT ON DATABASE service_center_bukaev TO bukaev_operator, bukaev_observer;
GRANT USAGE   ON SCHEMA service_center          TO bukaev_operator, bukaev_observer;

-- 4. Наблюдатель: только чтение всех рабочих таблиц
GRANT SELECT ON ALL TABLES IN SCHEMA service_center TO bukaev_observer;

-- 5. Оператор: чтение всех рабочих таблиц, добавление и изменение
--    заказов и их позиций, доступ к последовательностям для вставки.
--    DELETE, TRUNCATE, изменение справочников и DDL не выдаются.
GRANT SELECT ON ALL TABLES IN SCHEMA service_center TO bukaev_operator;
GRANT INSERT, UPDATE ON orders, order_items          TO bukaev_operator;
GRANT USAGE ON SEQUENCE orders_order_id_seq,
                        order_items_order_item_id_seq TO bukaev_operator;

-- 6. Контроль: атрибуты ролей и выданные табличные права
SELECT rolname, rolsuper, rolcreatedb, rolcreaterole, rolinherit,
       rolcanlogin, rolreplication, rolbypassrls
FROM pg_roles
WHERE rolname IN ('bukaev_operator', 'bukaev_observer')
ORDER BY rolname;

SELECT grantee, table_name,
       string_agg(privilege_type, ', ' ORDER BY privilege_type) AS privileges
FROM information_schema.role_table_grants
WHERE table_schema = 'service_center'
  AND grantee IN ('bukaev_operator', 'bukaev_observer', 'PUBLIC')
GROUP BY grantee, table_name
ORDER BY grantee, table_name;
