-- =====================================================================
-- tests/explain_queries.sql — замер планов двух запросов на нагрузочном
-- наборе. Запускается дважды на одних и тех же данных:
--   до 07_indexes.sql  → вывод сохраняется в evidence/plans_before.txt
--   после 07_indexes.sql → evidence/plans_after.txt
-- Настройки планировщика не изменяются, последовательное сканирование
-- не отключается. Перед замером выполняется ANALYZE.
-- Для проверки совпадения результатов «до/после» по каждому запросу
-- выводятся число строк и контрольная сумма md5 результата.
-- =====================================================================

SET search_path TO service_center;

ANALYZE orders, order_items;

SELECT version();

-- Дополнительные индексы на момент замера
SELECT indexname FROM pg_indexes
WHERE schemaname = 'service_center' AND indexname LIKE 'idx\_%'
ORDER BY indexname;

-- ---------------------------------------------------------------------
-- План №1 — запрос Q01 на нагрузочном наборе:
-- активные заказы за ноябрь 2026 с сортировкой по дате (индекс I03).
-- ---------------------------------------------------------------------
EXPLAIN (ANALYZE, BUFFERS)
SELECT o.order_id, o.accepted_date, o.planned_end_date, o.status,
       o.device_id, o.employee_id
FROM orders AS o
WHERE o.status IN ('принят', 'выполняется')
  AND o.accepted_date BETWEEN DATE '2026-11-01' AND DATE '2026-11-30'
ORDER BY o.accepted_date, o.order_id;

SELECT COUNT(*) AS rows_q1,
       md5(string_agg(t::text, ';' ORDER BY t.accepted_date, t.order_id)) AS checksum_q1
FROM (
    SELECT o.order_id, o.accepted_date, o.planned_end_date, o.status,
           o.device_id, o.employee_id
    FROM orders AS o
    WHERE o.status IN ('принят', 'выполняется')
      AND o.accepted_date BETWEEN DATE '2026-11-01' AND DATE '2026-11-30'
) AS t;

-- ---------------------------------------------------------------------
-- План №2 — запрос Q05 за период: стоимость заказов, принятых
-- 01.03.2025–07.03.2025 (индексы I02 и I01).
-- ---------------------------------------------------------------------
EXPLAIN (ANALYZE, BUFFERS)
SELECT o.order_id, o.accepted_date,
       SUM(oi.quantity * oi.fixed_price) AS order_total
FROM orders AS o
JOIN order_items AS oi ON oi.order_id = o.order_id
WHERE o.accepted_date BETWEEN DATE '2025-03-01' AND DATE '2025-03-07'
GROUP BY o.order_id, o.accepted_date
ORDER BY o.accepted_date, o.order_id;

SELECT COUNT(*) AS rows_q2,
       md5(string_agg(t::text, ';' ORDER BY t.accepted_date, t.order_id)) AS checksum_q2
FROM (
    SELECT o.order_id, o.accepted_date,
           SUM(oi.quantity * oi.fixed_price) AS order_total
    FROM orders AS o
    JOIN order_items AS oi ON oi.order_id = o.order_id
    WHERE o.accepted_date BETWEEN DATE '2025-03-01' AND DATE '2025-03-07'
    GROUP BY o.order_id, o.accepted_date
) AS t;
