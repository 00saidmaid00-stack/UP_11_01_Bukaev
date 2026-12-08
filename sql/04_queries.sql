-- =====================================================================
-- 04_queries.sql — обязательные запросы выборки Q01–Q10.
-- Выполнять в целевой базе после 03_seed.sql:
--   psql -h localhost -U <роль> -d service_center_bukaev -f sql/04_queries.sql
-- Параметры (период, месяц, порог, строка поиска) заданы литералами
-- в начале каждого запроса и помечены комментарием «параметр».
-- Запросы только читают данные — их может выполнять и наблюдатель.
-- =====================================================================

SET search_path TO service_center;

-- ---------------------------------------------------------------------
-- Q01. Активные заказы (принят / выполняется) за заданный период,
--      отсортированные по дате приёма.  Средства: WHERE, ORDER BY.
-- ---------------------------------------------------------------------
SELECT o.order_id,
       o.accepted_date,
       o.planned_end_date,
       o.status,
       o.device_id,
       o.employee_id
FROM orders AS o
WHERE o.status IN ('принят', 'выполняется')
  AND o.accepted_date BETWEEN DATE '2026-11-15' AND DATE '2026-12-31'  -- параметр: период
ORDER BY o.accepted_date, o.order_id;

-- ---------------------------------------------------------------------
-- Q02. Поиск клиента или устройства по части имени / наименования
--      (без учёта регистра).  Средства: ILIKE.
-- ---------------------------------------------------------------------
SELECT c.client_id,
       c.full_name,
       c.phone,
       d.device_id,
       d.device_type,
       d.brand_model
FROM clients AS c
LEFT JOIN devices AS d ON d.client_id = c.client_id
WHERE c.full_name   ILIKE '%' || 'galaxy' || '%'   -- параметр: строка поиска
   OR d.brand_model ILIKE '%' || 'galaxy' || '%'
ORDER BY c.full_name, d.device_id;

-- ---------------------------------------------------------------------
-- Q03. Заказы с данными клиента, устройства и ответственного сотрудника.
--      Средства: JOIN четырёх таблиц.
-- ---------------------------------------------------------------------
SELECT o.order_id,
       o.accepted_date,
       o.status,
       c.full_name   AS client,
       c.phone       AS client_phone,
       d.device_type,
       d.brand_model,
       e.full_name   AS employee
FROM orders    AS o
JOIN devices   AS d ON d.device_id   = o.device_id
JOIN clients   AS c ON c.client_id   = d.client_id
JOIN employees AS e ON e.employee_id = o.employee_id
ORDER BY o.order_id;

-- ---------------------------------------------------------------------
-- Q04. Все клиенты, включая тех, у кого нет заказов, с количеством заказов.
--      Средства: LEFT JOIN, COUNT, GROUP BY.
-- ---------------------------------------------------------------------
SELECT c.client_id,
       c.full_name,
       COUNT(DISTINCT d.device_id) AS devices_count,
       COUNT(o.order_id)           AS orders_count
FROM clients AS c
LEFT JOIN devices AS d ON d.client_id = c.client_id
LEFT JOIN orders  AS o ON o.device_id = d.device_id
GROUP BY c.client_id, c.full_name
ORDER BY orders_count DESC, c.full_name;

-- ---------------------------------------------------------------------
-- Q05. Стоимость каждого заказа: сумма (количество × цена) по позициям.
--      Средства: SUM, GROUP BY.
-- ---------------------------------------------------------------------
SELECT o.order_id,
       o.status,
       COUNT(oi.order_item_id)              AS items_count,
       SUM(oi.quantity * oi.fixed_price)    AS order_total
FROM orders AS o
JOIN order_items AS oi ON oi.order_id = o.order_id
GROUP BY o.order_id, o.status
ORDER BY o.order_id;

-- ---------------------------------------------------------------------
-- Q06. Сотрудники, завершившие не менее заданного количества заказов.
--      Средства: GROUP BY, HAVING.
-- ---------------------------------------------------------------------
SELECT e.employee_id,
       e.full_name,
       e.position,
       COUNT(*) AS completed_orders
FROM employees AS e
JOIN orders    AS o ON o.employee_id = e.employee_id
WHERE o.status = 'завершён'
GROUP BY e.employee_id, e.full_name, e.position
HAVING COUNT(*) >= 7                                   -- параметр: порог
ORDER BY completed_orders DESC, e.full_name;

-- ---------------------------------------------------------------------
-- Q07. Заказы, стоимость которых выше средней стоимости заказов с позициями.
--      Средства: CTE, агрегирование, подзапрос.
-- ---------------------------------------------------------------------
WITH order_totals AS (
    SELECT oi.order_id,
           SUM(oi.quantity * oi.fixed_price) AS order_total
    FROM order_items AS oi
    GROUP BY oi.order_id
)
SELECT ot.order_id,
       ot.order_total,
       ROUND((SELECT AVG(order_total) FROM order_totals), 2) AS avg_total
FROM order_totals AS ot
WHERE ot.order_total > (SELECT AVG(order_total) FROM order_totals)
ORDER BY ot.order_total DESC, ot.order_id;

-- ---------------------------------------------------------------------
-- Q08. Просроченные незавершённые заказы: плановая дата уже прошла,
--      а заказ всё ещё принят или выполняется.
--      Средства: сравнение дат, фильтрация по статусу.
-- ---------------------------------------------------------------------
SELECT o.order_id,
       o.accepted_date,
       o.planned_end_date,
       CURRENT_DATE - o.planned_end_date AS days_overdue,
       o.status,
       e.full_name AS employee
FROM orders    AS o
JOIN employees AS e ON e.employee_id = o.employee_id
WHERE o.status IN ('принят', 'выполняется')
  AND o.planned_end_date < CURRENT_DATE
ORDER BY days_overdue DESC, o.order_id;

-- ---------------------------------------------------------------------
-- Q09. Наиболее востребованные услуги (топ-5 по количеству оказаний).
--      Средства: JOIN, GROUP BY, ORDER BY, LIMIT.
-- ---------------------------------------------------------------------
SELECT s.service_id,
       s.name,
       COUNT(oi.order_item_id)           AS times_ordered,
       SUM(oi.quantity)                  AS total_quantity,
       SUM(oi.quantity * oi.fixed_price) AS revenue
FROM services    AS s
JOIN order_items AS oi ON oi.service_id = s.service_id
GROUP BY s.service_id, s.name
ORDER BY total_quantity DESC, revenue DESC
LIMIT 5;                                               -- параметр: размер топа

-- ---------------------------------------------------------------------
-- Q10. Сводка по заказам за выбранный месяц: количество по статусам
--      и стоимость завершённых заказов.  Средства: агрегирование, FILTER.
-- ---------------------------------------------------------------------
WITH month_orders AS (
    SELECT o.order_id,
           o.status,
           COALESCE(SUM(oi.quantity * oi.fixed_price), 0) AS order_total
    FROM orders AS o
    LEFT JOIN order_items AS oi ON oi.order_id = o.order_id
    WHERE o.accepted_date >= DATE '2026-11-01'           -- параметр: месяц
      AND o.accepted_date <  DATE '2026-11-01' + INTERVAL '1 month'
    GROUP BY o.order_id, o.status
)
SELECT COUNT(*)                                          AS total_orders,
       COUNT(*) FILTER (WHERE status = 'принят')         AS accepted,
       COUNT(*) FILTER (WHERE status = 'выполняется')    AS in_progress,
       COUNT(*) FILTER (WHERE status = 'завершён')       AS completed,
       COUNT(*) FILTER (WHERE status = 'отменён')        AS cancelled,
       COALESCE(SUM(order_total) FILTER (WHERE status = 'завершён'), 0) AS completed_revenue
FROM month_orders;
