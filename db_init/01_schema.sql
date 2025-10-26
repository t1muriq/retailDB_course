CREATE SCHEMA IF NOT EXISTS retail;

-- Справочники
CREATE TABLE retail.categories (
  category_id  BIGSERIAL PRIMARY KEY,
  name         TEXT NOT NULL UNIQUE
);

CREATE TABLE retail.products (
  product_id   BIGSERIAL PRIMARY KEY,
  category_id  BIGINT NOT NULL REFERENCES retail.categories(category_id),
  sku          TEXT NOT NULL UNIQUE,
  name         TEXT NOT NULL,
  price        NUMERIC(12,2) NOT NULL CHECK (price >= 0),
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE retail.stores (
  store_id     BIGSERIAL PRIMARY KEY,
  code         TEXT NOT NULL UNIQUE,
  city         TEXT NOT NULL,
  address      TEXT NOT NULL
);

CREATE TABLE retail.customers (
  customer_id  BIGSERIAL PRIMARY KEY,
  full_name    TEXT NOT NULL,
  email        TEXT UNIQUE,
  phone        TEXT,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE retail.staff (
  staff_id     BIGSERIAL PRIMARY KEY,
  store_id     BIGINT NOT NULL REFERENCES retail.stores(store_id),
  full_name    TEXT NOT NULL,
  role         TEXT NOT NULL CHECK (role IN ('cashier','manager','stock')),
  hired_at     DATE NOT NULL DEFAULT CURRENT_DATE
);

-- Операционные таблицы
CREATE TABLE retail.orders (
  order_id     BIGSERIAL PRIMARY KEY,
  store_id     BIGINT NOT NULL REFERENCES retail.stores(store_id),
  customer_id  BIGINT REFERENCES retail.customers(customer_id),
  staff_id     BIGINT REFERENCES retail.staff(staff_id),
  status       TEXT NOT NULL DEFAULT 'new' CHECK (status IN ('new','paid','shipped','canceled','refunded')),
  total_amount NUMERIC(14,2) NOT NULL DEFAULT 0,
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

CREATE TABLE retail.order_items (
  order_item_id BIGSERIAL PRIMARY KEY,
  order_id      BIGINT NOT NULL REFERENCES retail.orders(order_id) ON DELETE CASCADE,
  product_id    BIGINT NOT NULL REFERENCES retail.products(product_id),
  qty           INT NOT NULL CHECK (qty > 0),
  price         NUMERIC(12,2) NOT NULL CHECK (price >= 0)
);

CREATE TABLE retail.payments (
  payment_id   BIGSERIAL PRIMARY KEY,
  order_id     BIGINT NOT NULL REFERENCES retail.orders(order_id) ON DELETE CASCADE,
  method       TEXT NOT NULL CHECK (method IN ('cash','card','online')),
  amount       NUMERIC(14,2) NOT NULL CHECK (amount >= 0),
  paid_at      TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Складской учёт (остатки и движения)
CREATE TABLE retail.stock (
  store_id     BIGINT NOT NULL REFERENCES retail.stores(store_id),
  product_id   BIGINT NOT NULL REFERENCES retail.products(product_id),
  qty_on_hand  INT NOT NULL DEFAULT 0 CHECK (qty_on_hand >= 0),
  PRIMARY KEY (store_id, product_id)
);

CREATE TABLE retail.inventory_movements (
  movement_id  BIGSERIAL PRIMARY KEY,
  store_id     BIGINT NOT NULL REFERENCES retail.stores(store_id),
  product_id   BIGINT NOT NULL REFERENCES retail.products(product_id),
  qty_change   INT NOT NULL, -- +поступление, -списание/продажа
  reason       TEXT NOT NULL CHECK (reason IN ('purchase','sale','adjustment','return')),
  created_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);

-- Аудит
CREATE TABLE retail.orders_audit (
  audit_id     BIGSERIAL PRIMARY KEY,
  order_id     BIGINT NOT NULL,
  old_status   TEXT,
  new_status   TEXT,
  changed_at   TIMESTAMPTZ NOT NULL DEFAULT now()
);
