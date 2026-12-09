# УП 11.01 — База данных сервисного центра

Учебная практика УП 11.01 «Разработка, администрирование и защита баз данных».
**Студент:** Букаев Саид Юнусович, группа ИС 24/9-2. Период: 08.12–14.12.2026.
Репозиторий: https://github.com/00saidmaid00-stack/UP_11_01_Bukaev

## Предметная область

База данных ведёт учёт заказов на ремонт техники в сервисном центре:

* клиенты и принадлежащие им устройства (у клиента может быть несколько устройств);
* заказы на ремонт: каждый заказ относится к одному устройству, по устройству может быть несколько заказов в разные даты; у заказа есть дата приёма, плановая дата завершения (если известна), фактическая дата завершения, статус и ответственный сотрудник;
* каталог услуг с текущей ценой;
* позиции заказа — связь «многие ко многим» между заказами и услугами с количеством и ценой на момент оформления.

Статусы заказа: `принят`, `выполняется`, `завершён`, `отменён`. Завершённый заказ обязан иметь фактическую дату завершения, остальные — нет (ограничение `chk_orders_completed`).

| Параметр | Значение |
| :-- | :-- |
| СУБД | PostgreSQL **16** (все скрипты проверены на 16.15) |
| База данных | `service_center_bukaev` (кодировка UTF8) |
| Схема | `service_center` |
| Таблицы | `clients`, `devices`, `employees`, `services`, `orders`, `order_items` |
| Связи | 1:N clients→devices, devices→orders, employees→orders; M:N orders↔services через `order_items` |
| Нормализация | 3НФ |
| Клиент | psql (команды ниже); pgAdmin/DBeaver — для просмотра |

## Структура репозитория

```
UP_11_01_Bukaev/
├── README.md                    — это описание
├── design/
│   ├── erd.png                  — ER-диаграмма (draw.io)
│   └── data_dictionary.md       — словарь данных
├── sql/
│   ├── 01_create_database.sql   — CREATE DATABASE
│   ├── 02_schema.sql            — схема, таблицы, ключи, ограничения
│   ├── 03_seed.sql              — основной демонстрационный набор
│   ├── 04_queries.sql           — запросы Q01–Q10
│   ├── 05_dml_transactions.sql  — транзакции D01–D04
│   ├── 06_benchmark_data.sql    — нагрузочный набор (10 050 заказов)
│   ├── 07_indexes.sql           — индексы I01–I03
│   └── 08_roles.sql             — роли оператора и наблюдателя, права
├── tests/                       — негативные проверки и замеры (отдельно от развёртывания)
│   ├── 01_constraints_check.sql — A03, A04, A07: нарушения ограничений
│   ├── 02_roles_check.sql       — A10, A11: проверка прав под каждой ролью
│   ├── 03_restore_check.sql     — A12: сверка исходной и восстановленной базы
│   └── explain_queries.sql      — A09: EXPLAIN (ANALYZE, BUFFERS) двух запросов
├── evidence/                    — фактические результаты
│   ├── acceptance.md            — протокол проверок A01–A13
│   ├── plans_before.txt         — планы до создания индексов
│   ├── plans_after.txt          — планы после создания индексов
│   ├── deploy_log.txt           — журнал развёртывания 01–03, 06–08
│   ├── queries_output.txt       — результаты Q01–Q10
│   ├── dml_transactions_output.txt — результаты D01–D04
│   ├── constraints_check.txt    — отказы при нарушении ограничений
│   ├── roles_check.txt          — разрешённые и запрещённые операции ролей
│   └── restore_check.txt        — резервное копирование и восстановление
└── backup/
    └── database.dump            — резервная копия (pg_dump, custom-формат)
```

## Требуемые полномочия

Все скрипты выполняются **ролью-владельцем** (не суперпользователем), у которой есть атрибуты `CREATEDB` (для `01`) и `CREATEROLE` (для `08`). На общем учебном сервере такую роль и полномочия предоставляет преподаватель. Скрипты не удаляют существующие базы и роли; проверка воспроизводимости выполняется на новой пустой базе.

Параметры подключения (без секретов): хост `localhost`, порт `5432`, пользователь — ваша роль-владелец. Пароль вводится интерактивно или берётся из личного файла `pgpass.conf` / `~/.pgpass`, в репозиторий не попадает.

## Порядок развёртывания

Команды выполняются из корня репозитория. Флаг `-v ON_ERROR_STOP=1` останавливает скрипт на первой ошибке.

```bash
# 1. База данных — в служебной базе postgres, вне транзакции
psql -h localhost -U <владелец> -d postgres -v ON_ERROR_STOP=1 -f sql/01_create_database.sql

# 2. Схема, таблицы, ограничения
psql -h localhost -U <владелец> -d service_center_bukaev -v ON_ERROR_STOP=1 -f sql/02_schema.sql

# 3. Основной набор данных (20 клиентов, 30 устройств, 5 сотрудников, 10 услуг, 50 заказов, 100 позиций)
psql -h localhost -U <владелец> -d service_center_bukaev -v ON_ERROR_STOP=1 -f sql/03_seed.sql
```

## Запросы и транзакции

```bash
# Q01–Q10 (параметры — литералы, помечены комментарием «параметр»)
psql -h localhost -U <владелец> -d service_center_bukaev -e -f sql/04_queries.sql

# D01–D04: создание заказа с позициями (COMMIT), завершение заказа,
# удаление тестовой записи, отмена изменения (ROLLBACK).
# Работает с отдельной тестовой записью; основной набор не изменяется.
psql -h localhost -U <владелец> -d service_center_bukaev -e -f sql/05_dml_transactions.sql

# Негативные проверки ограничений (каждая команда должна завершиться ошибкой, данные не меняются)
psql -h localhost -U <владелец> -d service_center_bukaev -e -f tests/01_constraints_check.sql
```

Запрос Q08 (просроченные заказы) сравнивает плановую дату с `CURRENT_DATE`, поэтому его результат зависит от даты запуска; в `evidence/queries_output.txt` — результат на 08.12.2026.

## Нагрузочные данные, индексы и замеры

```bash
# Нагрузочный набор: +2 000 клиентов, +3 000 устройств, +10 000 заказов, ~20 000 позиций
psql -h localhost -U <владелец> -d service_center_bukaev -v ON_ERROR_STOP=1 -f sql/06_benchmark_data.sql

# Планы ДО индексов
psql -h localhost -U <владелец> -d service_center_bukaev -f tests/explain_queries.sql > evidence/plans_before.txt

# Индексы I01–I03
psql -h localhost -U <владелец> -d service_center_bukaev -v ON_ERROR_STOP=1 -f sql/07_indexes.sql

# Планы ПОСЛЕ индексов (те же запросы, те же данные)
psql -h localhost -U <владелец> -d service_center_bukaev -f tests/explain_queries.sql > evidence/plans_after.txt
```

| Индекс | Поля | Назначение | Запрос |
| :-- | :-- | :-- | :-- |
| I01 `idx_order_items_order_id` | `order_items(order_id)` | внешний ключ, соединение заказов и позиций | Q05, Q07, Q10, план №2 |
| I02 `idx_orders_accepted_date` | `orders(accepted_date)` | поиск заказов за период | Q10, план №2 |
| I03 `idx_orders_status_accepted_date` | `orders(status, accepted_date)` | активные заказы за период с сортировкой по дате | Q01 (план №1), Q08 |

Итог замеров (PostgreSQL 16.15, 10 050 заказов): план №1 — 1,634 мс → 0,171 мс; план №2 — 5,309 мс → 0,357 мс; результаты выборок до и после совпадают. Подробности и анализ — в `evidence/acceptance.md`.

## Роли и права

```bash
psql -h localhost -U <владелец> -d service_center_bukaev -v ON_ERROR_STOP=1 -f sql/08_roles.sql
```

| Роль | Права |
| :-- | :-- |
| владелец (роль, выполняющая скрипты) | владеет объектами, DDL, управление правами, резервное копирование |
| `bukaev_operator` (LOGIN) | CONNECT, USAGE схемы, SELECT всех таблиц, INSERT/UPDATE `orders` и `order_items`, USAGE последовательностей этих таблиц; без DELETE, DDL, изменения справочников и управления ролями |
| `bukaev_observer` (LOGIN) | CONNECT, USAGE схемы, SELECT всех таблиц; без изменений |

У обеих ролей нет SUPERUSER, CREATEDB, CREATEROLE, REPLICATION, BYPASSRLS, они не наследуют права (NOINHERIT) и не владеют объектами. Права `PUBLIC` на базу, схему, таблицы и последовательности сняты.

**Назначение паролей — безопасный порядок.** Пароли не хранятся ни в SQL-файлах, ни в README, ни в дампе. После выполнения `08_roles.sql` владелец подключается через psql и вводит пароли интерактивно (psql передаёт серверу только хеш, команда не попадает в историю с паролем):

```
psql -h localhost -U <владелец> -d service_center_bukaev
\password bukaev_operator
\password bukaev_observer
```

Проверка прав — отдельными подключениями под каждой ролью:

```bash
psql -h localhost -U bukaev_operator -d service_center_bukaev -e -f tests/02_roles_check.sql
psql -h localhost -U bukaev_observer -d service_center_bukaev -e -f tests/02_roles_check.sql
```

## Резервное копирование и восстановление

```bash
# Резервная копия структуры и данных (custom-формат, сжатая)
pg_dump -h localhost -U <владелец> -d service_center_bukaev -Fc -f backup/database.dump

# Восстановление в отдельную тестовую базу (оригинал не изменяется)
psql -h localhost -U <владелец> -d postgres -c "CREATE DATABASE service_center_bukaev_restore WITH TEMPLATE = template0 ENCODING = 'UTF8'"
pg_restore -h localhost -U <владелец> -d service_center_bukaev_restore --exit-on-error backup/database.dump

# Сверка: вывод в обеих базах должен совпасть
psql -h localhost -U <владелец> -d service_center_bukaev         -f tests/03_restore_check.sql > orig.txt
psql -h localhost -U <владелец> -d service_center_bukaev_restore -f tests/03_restore_check.sql > restored.txt
diff orig.txt restored.txt
```

Скрипт ролей хранится отдельно от дампа. При восстановлении на **другом** экземпляре PostgreSQL, где ролей `bukaev_operator` и `bukaev_observer` ещё нет, восстанавливайте без владельцев и прав, а затем примените права заново:

```bash
pg_restore -h <хост> -U <владелец> -d <новая_база> --no-owner --no-privileges backup/database.dump
# затем выполнить sql/08_roles.sql (при другом имени базы — заменить его в командах REVOKE/GRANT ... ON DATABASE)
```

Требуемые полномочия: `CREATEDB` для создания тестовой базы; для применения прав — `CREATEROLE` и владение объектами.

## Результаты

Все критерии A01–A12 пройдены, техническая часть A13 подтверждена полным прогоном на чистой базе — см. `evidence/acceptance.md`.
