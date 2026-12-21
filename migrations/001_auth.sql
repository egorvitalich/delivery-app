-- Приведение существующей БД dostavka к схеме, которую ожидает Go-бэкенд.
-- Выполнять один раз в psql или Query Tool:
--   psql -U postgres -d dostavka -f migrations\001_auth.sql

BEGIN;

-- 1. Роль пользователя: бэкенд читает users.roles (text[]) при логине и /api/me.
ALTER TABLE users
    ADD COLUMN IF NOT EXISTS roles text[] NOT NULL DEFAULT ARRAY['customer']::text[];

-- Заполняем роли уже существующим пользователям по дочерним таблицам.
UPDATE users u
SET roles = ARRAY(
    SELECT DISTINCT r
    FROM (
        SELECT 'customer'::text AS r
        WHERE EXISTS (SELECT 1 FROM customers c WHERE c.user_id = u.user_id)
        UNION ALL
        SELECT 'courier'::text
        WHERE EXISTS (SELECT 1 FROM couriers c WHERE c.user_id = u.user_id)
        UNION ALL
        SELECT 'manager'::text
        WHERE EXISTS (SELECT 1 FROM managers m WHERE m.user_id = u.user_id)
    ) AS t
);

UPDATE users
SET roles = ARRAY['customer']::text[]
WHERE cardinality(roles) = 0;

-- 2. POST /api/register создаёт только запись user_id в таблице роли.
-- Остальные поля (ресторан, телефон) заполняются позже, поэтому NOT NULL снимаем.
ALTER TABLE couriers ALTER COLUMN restaurant_id DROP NOT NULL;
ALTER TABLE couriers ALTER COLUMN phone_number DROP NOT NULL;
ALTER TABLE managers ALTER COLUMN restaurant_id DROP NOT NULL;
ALTER TABLE managers ALTER COLUMN phone_number DROP NOT NULL;

-- 3. Таблица для GET /api/version.
CREATE TABLE IF NOT EXISTS application_info (
    id      integer PRIMARY KEY DEFAULT 1 CHECK (id = 1),
    version text NOT NULL
);

INSERT INTO application_info (id, version)
VALUES (1, '1.0.0')
ON CONFLICT (id) DO NOTHING;

COMMIT;
