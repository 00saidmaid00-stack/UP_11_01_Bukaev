# Словарь данных

## 1. Таблица clients (Клиенты)
Хранит персональные данные клиентов сервисного центра.

| Имя столбца | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `client_id` | `BIGSERIAL` | `PRIMARY KEY` | Уникальный идентификатор клиента |
| `full_name` | `VARCHAR(150)` | `NOT NULL` | ФИО клиента |
| `phone` | `VARCHAR(20)` | `NOT NULL, UNIQUE` | Контактный номер телефона |

---

## 2. Таблица devices (Устройства)
Хранит сведения об устройствах, принадлежащих клиентам.

| Имя столбца | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `device_id` | `BIGSERIAL` | `PRIMARY KEY` | Уникальный идентификатор устройства |
| `client_id` | `BIGINT` | `FK (clients.client_id) ON DELETE CASCADE, NOT NULL` | Владелец устройства |
| `device_type` | `VARCHAR(50)` | `NOT NULL` | Тип техники (ноутбук, смартфон и т.д.) |
| `brand_model` | `VARCHAR(100)` | `NOT NULL` | Производитель и модель устройства |
| `serial_number` | `VARCHAR(100)` | `UNIQUE` | Серийный номер устройства |

---

## 3. Таблица employees (Сотрудники)
Хранит информацию о сотрудниках сервисного центра.

| Имя столбца | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `employee_id` | `BIGSERIAL` | `PRIMARY KEY` | Уникальный идентификатор сотрудника |
| `full_name` | `VARCHAR(150)` | `NOT NULL` | ФИО сотрудника |
| `position` | `VARCHAR(50)` | `NOT NULL` | Должность (мастер, приёмщик и т.д.) |

---

## 4. Таблица services (Каталог услуг)
Каталог предоставляемых сервисных услуг и их текущих цен.

| Имя столбца | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `service_id` | `BIGSERIAL` | `PRIMARY KEY` | Уникальный идентификатор услуги |
| `name` | `VARCHAR(150)` | `NOT NULL, UNIQUE` | Наименование услуги |
| `current_price` | `NUMERIC(10,2)` | `NOT NULL, CHECK (current_price >= 0)` | Текущая стоимость услуги по прайсу |

---

## 5. Таблица orders (Заказы)
Хранит информацию о принятых в ремонт заказах, сроках и статусах выполнения.

| Имя столбца | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `order_id` | `BIGSERIAL` | `PRIMARY KEY` | Уникальный номер заказа |
| `device_id` | `BIGINT` | `FK (devices.device_id) ON DELETE RESTRICT, NOT NULL` | Ремонтируемое устройство |
| `employee_id` | `BIGINT` | `FK (employees.employee_id) ON DELETE RESTRICT, NOT NULL` | Ответственный сотрудник |
| `accepted_date` | `DATE` | `NOT NULL, DEFAULT CURRENT_DATE` | Дата приёма устройства в ремонт |
| `planned_end_date` | `DATE` | `NULL` | Плановая дата завершения ремонта |
| `actual_end_date` | `DATE` | `NULL` | Фактическая дата завершения ремонта |
| `status` | `VARCHAR(20)` | `NOT NULL, CHECK (status IN ('принят', 'выполняется', 'завершён', 'отменён'))` | Текущий статус заказа |

---

## 6. Таблица order_items (Позиции заказа)
Связующая таблица, хранящая перечень оказанных услуг по каждому заказу с фиксацией цены.

| Имя столбца | Тип данных | Ограничения | Описание |
| :--- | :--- | :--- | :--- |
| `order_item_id` | `BIGSERIAL` | `PRIMARY KEY` | Уникальный идентификатор позиции заказа |
| `order_id` | `BIGINT` | `FK (orders.order_id) ON DELETE CASCADE, NOT NULL` | Ссылка на заказ |
| `service_id` | `BIGINT` | `FK (services.service_id) ON DELETE RESTRICT, NOT NULL` | Ссылка на услугу из каталога |
| `quantity` | `INT` | `NOT NULL, DEFAULT 1, CHECK (quantity > 0)` | Количество оказанных услуг |
| `fixed_price` | `NUMERIC(10,2)` | `NOT NULL, CHECK (fixed_price >= 0)` | Стоимость услуги на момент оформления заказа |