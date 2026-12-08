-- =====================================================================
-- tests/03_restore_check.sql — сверка исходной и восстановленной базы (A12).
-- Выполняется в обеих базах, выводы сравниваются (должны совпасть):
--   psql ... -d service_center_bukaev         -f tests/03_restore_check.sql > orig.txt
--   psql ... -d service_center_bukaev_restore -f tests/03_restore_check.sql > restored.txt
-- =====================================================================

SET search_path TO service_center;

-- 1. Таблицы и количество записей
SELECT 'clients' AS table_name, COUNT(*) AS rows FROM clients
UNION ALL SELECT 'devices',     COUNT(*) FROM devices
UNION ALL SELECT 'employees',   COUNT(*) FROM employees
UNION ALL SELECT 'services',    COUNT(*) FROM services
UNION ALL SELECT 'orders',      COUNT(*) FROM orders
UNION ALL SELECT 'order_items', COUNT(*) FROM order_items;

-- 2. Ограничения (PK, FK, UNIQUE, CHECK)
SELECT conrelid::regclass AS table_name, conname, contype
FROM pg_constraint
WHERE connamespace = 'service_center'::regnamespace
ORDER BY 1, 2;

-- 3. Индексы, включая дополнительные I01–I03
SELECT tablename, indexname
FROM pg_indexes
WHERE schemaname = 'service_center'
ORDER BY tablename, indexname;

-- 4. Контрольные суммы данных
SELECT SUM(quantity * fixed_price) AS items_total_sum FROM order_items;
SELECT md5(string_agg(o::text, ';' ORDER BY o.order_id)) AS orders_md5 FROM orders AS o;

-- 5. Права прикладных ролей восстановлены
SELECT grantee, table_name,
       string_agg(privilege_type, ', ' ORDER BY privilege_type) AS privileges
FROM information_schema.role_table_grants
WHERE table_schema = 'service_center'
  AND grantee IN ('bukaev_operator', 'bukaev_observer')
GROUP BY grantee, table_name
ORDER BY grantee, table_name;
