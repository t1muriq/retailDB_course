-- Роли
CREATE ROLE app_role NOINHERIT;
GRANT USAGE ON SCHEMA retail TO app_role;
GRANT SELECT, INSERT, UPDATE, DELETE ON ALL TABLES IN SCHEMA retail TO app_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA retail GRANT SELECT, INSERT, UPDATE, DELETE ON TABLES TO app_role;

CREATE ROLE readonly_role NOINHERIT;
GRANT USAGE ON SCHEMA retail TO readonly_role;
GRANT SELECT ON ALL TABLES IN SCHEMA retail TO readonly_role;
ALTER DEFAULT PRIVILEGES IN SCHEMA retail GRANT SELECT ON TABLES TO readonly_role;

-- Пользователи
DO $$
BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = current_setting('APP.USER', true)) THEN
    NULL; -- просто шаблон, фактические логины ниже
  END IF;
END $$;

DROP ROLE IF EXISTS app_user;
CREATE ROLE app_user LOGIN PASSWORD 'app_password';
GRANT app_role TO app_user;

DROP ROLE IF EXISTS readonly_user;
CREATE ROLE readonly_user LOGIN PASSWORD 'readonly_password';
GRANT readonly_role TO readonly_user;

-- Мониторинг для Zabbix Agent2
DROP ROLE IF EXISTS zbx_monitor;
CREATE ROLE zbx_monitor LOGIN PASSWORD 'zbx_mon_password';
GRANT pg_monitor TO zbx_monitor;
GRANT CONNECT ON DATABASE retaildb TO zbx_monitor;
GRANT USAGE ON SCHEMA pg_catalog TO zbx_monitor;

-- (опционально) RLS пример только на таблицу customers
ALTER TABLE retail.customers ENABLE ROW LEVEL SECURITY;
CREATE POLICY customers_ro_for_readonly ON retail.customers
  FOR SELECT TO readonly_user USING (true);
