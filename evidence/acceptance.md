# Протокол проверок (критерии приёмки A01–A13)

**Проект:** УП 11.01 «Разработка, администрирование и защита баз данных» — база данных сервисного центра
**Студент:** Букаев Саид Юнусович, группа ИС 24/9-2
**СУБД:** PostgreSQL 16.15 · база `service_center_bukaev` · схема `service_center`
**Дата прогона:** 08.12.2026 — полный прогон всех скриптов на новой пустой базе

Все проверки выполнены SQL-скриптами из каталогов `sql/` и `tests/`; фактический вывод PostgreSQL сохранён в файлах `evidence/`. Проверки, вызывающие ошибки или изменения, выполнялись изолированно: после каждой из них количество записей совпадает с исходным.

## Сводная таблица

| Код | Действие | Ожидаемый результат | Фактический результат | Статус | Подтверждение |
| :-- | :-- | :-- | :-- | :-- | :-- |
| A01 | Сверка ER-диаграммы и словаря данных с фактической схемой | 6 таблиц, поля, ключи и связи совпадают | Таблицы `clients`, `devices`, `employees`, `services`, `orders`, `order_items`, все поля, PK/FK, связи 1:N и M:N совпадают с `design/` | Пройдено | `design/`, `sql/02_schema.sql`, `evidence/restore_check.txt` (список ограничений) |
| A02 | Создание базы и схемы скриптами с нуля | База, схема и 6 связанных таблиц создаются без ошибок | `CREATE DATABASE`, `CREATE SCHEMA`, 6 × `CREATE TABLE`, `COMMIT` | Пройдено | `evidence/deploy_log.txt` |
| A03 | Вставка записи с несуществующим внешним ключом (5 случаев) | Отказ по FK | 5 отказов: `violates foreign key constraint "fk_devices_client"`, `"fk_orders_device"`, `"fk_orders_employee"`, `"fk_order_items_order"`, `"fk_order_items_service"` | Пройдено | `evidence/constraints_check.txt` (A03.1–A03.5) |
| A04 | Дубликаты UNIQUE, нарушения CHECK, пустые обязательные поля (12 случаев) | Отказ по каждому ограничению | 3 × `duplicate key value violates unique constraint` (`uq_clients_phone`, `uq_devices_serial`, `uq_services_name`); 7 × `violates check constraint` (`chk_orders_status`, `chk_order_items_quantity`, `chk_order_items_price`, `chk_services_price`, `chk_orders_completed` ×2, `chk_orders_planned_date`); 2 × `null value in column ... violates not-null constraint` | Пройдено | `evidence/constraints_check.txt` (A04.1–A04.12) |
| A05 | Проверка объёмов основного и нагрузочного набора | Основной: 20/30/5/10/50/100; нагрузочный: ≥ 10 000 заказов | Основной: 20 клиентов, 30 устройств, 5 сотрудников, 10 услуг, 50 заказов, 100 позиций. После `06`: 2 020 клиентов, 3 030 устройств, **10 050 заказов**, 20 101 позиция; ограничения не нарушены | Пройдено | `evidence/deploy_log.txt` |
| A06 | Выполнение запросов Q01–Q10 | Каждый запрос возвращает корректный содержательный результат | Q01 — 16 строк; Q02 — 4; Q03 — 50; Q04 — 20 (включая клиента без заказов, 0); Q05 — 50; Q06 — 2 сотрудника (≥ 7 завершённых); Q07 — 28 заказов выше средней 3 840,00; Q08 — 5 просроченных; Q09 — топ-5 услуг; Q10 — ноябрь 2026: 20 заказов, 8 завершённых на 31 000,00 | Пройдено | `evidence/queries_output.txt` |
| A07 | D01: заказ с позициями в одной транзакции; D02: завершение заказа; D03: удаление тестовой записи; атомарность | Заказ и позиции сохраняются вместе; при ошибке в позиции не сохраняется ничего; D02/D03 корректны | D01: заказ с 2 позициями на 2 700,00 (`COMMIT`); D02: статус `завершён`, `actual_end_date` заполнена; D03: заказ удалён, позиции — каскадно, затем тестовый клиент и устройство; итог 50 заказов / 100 позиций. Негативный тест: вторая команда транзакции упала по FK → `ROLLBACK`, количество заказов не изменилось | Пройдено | `evidence/dml_transactions_output.txt`, `evidence/constraints_check.txt` (A07) |
| A08 | D04: изменение цен в транзакции с `ROLLBACK` | Исходные данные сохранены | Сумма прайса: до — 26 500,00; внутри транзакции — 29 150,00; после `ROLLBACK` — 26 500,00 | Пройдено | `evidence/dml_transactions_output.txt` |
| A09 | Создание индексов I01–I03 и сравнение двух планов до/после | 3 обоснованных индекса без дублей; 4 фактических плана; результаты совпадают | Созданы `idx_order_items_order_id`, `idx_orders_accepted_date`, `idx_orders_status_accepted_date`. План №1: Seq Scan 1,634 мс → Index Scan (I03) 0,171 мс. План №2: Hash Join + 2 × Seq Scan 5,309 мс → Nested Loop + Bitmap Index Scan (I02) + Index Scan (I01) 0,357 мс. Число строк и md5 результатов до/после совпадают | Пройдено | `evidence/plans_before.txt`, `evidence/plans_after.txt`, `sql/07_indexes.sql` |
| A10 | Подключение под `bukaev_operator`: чтение, вставка и изменение заказов/позиций; удаление, справочники, DDL, роли | Разрешённое выполняется, запрещённое — отказ | Чтение, `INSERT`/`UPDATE` в `orders` и `order_items` — успешно (в транзакциях с откатом). Отказы: `permission denied for table order_items/orders/clients/services/employees`, `permission denied for schema service_center`, `permission denied for schema public`, `must be owner of table`, `permission denied to create role` | Пройдено | `evidence/roles_check.txt` (первая часть) |
| A11 | Подключение под `bukaev_observer`: чтение; любые изменения, DDL, роли | Только чтение, остальное — отказ | Чтение — успешно; `INSERT`, `UPDATE`, `DELETE`, `TRUNCATE`, DDL, `CREATE ROLE` — `permission denied` / `must be owner` | Пройдено | `evidence/roles_check.txt` (вторая часть) |
| A12 | `pg_dump` → восстановление в отдельную базу `service_center_bukaev_restore` → сверка | Восстановление без ошибок, структура, данные, индексы и права совпадают | `pg_restore` завершён с кодом 0; количество записей, 21 ограничение, 12 индексов (6 PK, 3 UNIQUE и дополнительные I01–I03), сумма позиций, md5 заказов и права ролей совпадают — `diff` без различий | Пройдено | `evidence/restore_check.txt`, `backup/database.dump` |
| A13 | Воспроизводимость комплекта, отсутствие секретов, отчёт | Полный прогон на чистой базе без ошибок; паролей в материалах нет; отчёт соответствует работе | Все скрипты `01`–`08` и тесты выполнены подряд на новой пустой базе без ошибок; пароли в SQL, README и дампе отсутствуют (назначаются локально через `\password`). Отчёт — проверяется после 12.12.2026 | Техническая часть пройдена; отчёт — после 12.12 | `evidence/deploy_log.txt`, `README.md` |

## Детали проверок прав (A10, A11)

| Операция | `bukaev_operator` | `bukaev_observer` |
| :-- | :-- | :-- |
| `SELECT` из всех рабочих таблиц | разрешено | разрешено |
| `INSERT` в `orders`, `order_items` | разрешено | `permission denied for table orders` / `order_items` |
| `UPDATE` в `orders`, `order_items` | разрешено | `permission denied for table orders` / `order_items` |
| `DELETE`, `TRUNCATE` | `permission denied for table ...` | `permission denied for table ...` |
| `INSERT`/`UPDATE`/`DELETE` справочников (`clients`, `services`, `employees`) | `permission denied for table ...` | `permission denied for table ...` |
| `CREATE TABLE` в `service_center` / `public` | `permission denied for schema ...` | `permission denied for schema ...` |
| `ALTER TABLE`, `DROP TABLE` | `must be owner of table ...` | `must be owner of table ...` |
| `CREATE ROLE` | `permission denied to create role` | `permission denied to create role` |
| Атрибуты роли (SUPERUSER, CREATEDB, CREATEROLE, INHERIT, REPLICATION, BYPASSRLS) | все `f`, только LOGIN | все `f`, только LOGIN |
| Права `PUBLIC` на базу (CONNECT, TEMPORARY), схему (USAGE), таблицы (SELECT) | `f` | `f` |

## Выводы по индексам (A09)

* **План №1 (Q01, индекс I03 `(status, accepted_date)`).** До индексов — последовательное сканирование всех 10 050 строк `orders` (отброшено 9 935), 93 буфера, 1,634 мс. После — `Index Scan` по составному индексу: условие по статусу и диапазону дат проверяется в индексе, 0,171 мс. Число прочитанных буферов выросло до 122, потому что 115 найденных строк лежат в разных страницах таблицы (случайное чтение), но работа по фильтрации 10 тыс. строк исключена — время уменьшилось примерно в 9 раз. Оценка планировщика (5 строк против 115 фактических) занижена, так как статус и дата коррелируют: активные заказы есть только за последние месяцы.
* **План №2 (Q05 за период, индексы I02 и I01).** До — `Hash Join` с полным сканированием `orders` и всех 20 101 позиции, 222 буфера, 5,309 мс. После — `Bitmap Index Scan` по `accepted_date` находит 49 заказов, позиции каждого берутся через `Index Scan` по `order_items.order_id` (`Nested Loop`), 179 буферов, 0,357 мс — примерно в 15 раз быстрее.
* Результаты выборок до и после совпадают: 115 и 49 строк, контрольные суммы md5 одинаковые. Настройки планировщика не менялись, последовательное сканирование не отключалось.
* Таблицы небольшие (≈ 100–130 страниц), поэтому абсолютный выигрыш измеряется миллисекундами; при росте данных разница будет увеличиваться.
