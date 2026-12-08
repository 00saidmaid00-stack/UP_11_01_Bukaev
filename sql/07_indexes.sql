-- =====================================================================
-- 07_indexes.sql — дополнительные индексы I01–I03.
-- Выполнять после 06_benchmark_data.sql и после сохранения планов «до»:
--   psql ... -d service_center_bukaev -f tests/explain_queries.sql > evidence/plans_before.txt
--   psql ... -d service_center_bukaev -f sql/07_indexes.sql
--   psql ... -d service_center_bukaev -f tests/explain_queries.sql > evidence/plans_after.txt
--
-- Индексы, создаваемые автоматически (не дублируются):
--   PK: pk_clients, pk_devices, pk_employees, pk_services, pk_orders, pk_order_items;
--   UNIQUE: uq_clients_phone, uq_devices_serial, uq_services_name.
-- Ни один из новых индексов не совпадает с ними по составу полей.
-- =====================================================================

SET search_path TO service_center;

-- I01. Индекс по внешнему ключу order_items.order_id.
--      Назначение: соединение заказов с позициями и поиск позиций заказа.
--      Связанные запросы: Q05, Q07, Q10, план №2 (стоимость заказов за период).
--      Также ускоряет каскадное удаление позиций при удалении заказа.
CREATE INDEX idx_order_items_order_id
    ON order_items (order_id);

-- I02. Индекс по дате приёма заказа orders.accepted_date.
--      Назначение: частый поиск заказов за период (селективное условие).
--      Связанные запросы: Q10, план №2.
CREATE INDEX idx_orders_accepted_date
    ON orders (accepted_date);

-- I03. Составной индекс (status, accepted_date).
--      Назначение: Q01 — активные заказы за период с сортировкой по дате:
--      равенство по status (ведущее поле) + диапазон и сортировка по
--      accepted_date (второе поле). Используется в плане №1.
--      Также пригоден для Q08 (фильтр по активным статусам).
CREATE INDEX idx_orders_status_accepted_date
    ON orders (status, accepted_date);

-- Обновление статистики после создания индексов
ANALYZE orders, order_items;

-- Список дополнительных индексов схемы
SELECT tablename, indexname, indexdef
FROM pg_indexes
WHERE schemaname = 'service_center'
  AND indexname LIKE 'idx\_%'
ORDER BY tablename, indexname;
