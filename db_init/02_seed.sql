-- Категории
INSERT INTO retail.categories(name)
SELECT unnest(ARRAY['Beverages','Snacks','Dairy','Bakery','Produce','Household']);

-- Магазины
INSERT INTO retail.stores(code, city, address) VALUES
('ST-001','Amsterdam','Damrak 1'),
('ST-002','Rotterdam','Coolsingel 10'),
('ST-003','Utrecht','Oudegracht 120');

-- Сотрудники (по 3 на магазин)
INSERT INTO retail.staff(store_id, full_name, role)
SELECT s.store_id,
       'Staff '||s.code||'-'||gs::text,
       (ARRAY['cashier','manager','stock'])[1 + (random()*2)::int]
FROM retail.stores s
CROSS JOIN generate_series(1,3) gs;

-- Продукты (200 шт) с распределением по категориям
WITH cats AS (SELECT category_id FROM retail.categories)
INSERT INTO retail.products(category_id, sku, name, price)
SELECT (SELECT category_id FROM cats OFFSET (random()*5)::int LIMIT 1),
       'SKU-'||to_char(gs,'FM0000'),
       'Product #'||gs::text,
       round( (5 + random()*95)::numeric, 2)
FROM generate_series(1,200) gs;

-- Клиенты (1000 шт)
INSERT INTO retail.customers(full_name, email, phone)
SELECT 'Customer #'||gs,
       'customer'||gs||'@example.com',
       '+31-6-'||to_char((10000000 + (random()*89999999)::int),'FM00000000')
FROM generate_series(1,1000) gs;

-- Начальные остатки по складам (каждый продукт в каждом магазине 20..100 шт)
INSERT INTO retail.stock(store_id, product_id, qty_on_hand)
SELECT st.store_id, p.product_id, (20 + (random()*80)::int)
FROM retail.stores st CROSS JOIN retail.products p;

-- Заказы (10 000 штук), товары и оплаты
-- Создадим заказы
WITH o AS (
  INSERT INTO retail.orders(store_id, customer_id, staff_id, status, created_at)
  SELECT
    (SELECT store_id FROM retail.stores ORDER BY random() LIMIT 1),
    (SELECT customer_id FROM retail.customers ORDER BY random() LIMIT 1),
    (SELECT staff_id FROM retail.staff ORDER BY random() LIMIT 1),
    'new',
    now() - (random()* interval '90 days')
  FROM generate_series(1,10000)
  RETURNING order_id, store_id, created_at
)
-- Для каждой строки заказа создадим 1..5 позиций
INSERT INTO retail.order_items(order_id, product_id, qty, price)
SELECT o.order_id,
       p.product_id,
       (1 + (random()*4)::int) as qty,
       p.price
FROM o
JOIN LATERAL (
   SELECT product_id, price FROM retail.products ORDER BY random() LIMIT (1 + (random()*4)::int)
) p ON true;

-- Сымитируем оплаты (80% оплачено)
INSERT INTO retail.payments(order_id, method, amount, paid_at)
SELECT o.order_id,
       (ARRAY['cash','card','online'])[1 + (random()*2)::int],
       (SELECT SUM(oi.qty*oi.price) FROM retail.order_items oi WHERE oi.order_id=o.order_id),
       o.created_at + interval '1 hour'
FROM retail.orders o
WHERE random() < 0.8;

-- Статусы: paid если есть платеж, иначе new/canceled (10% от не оплаченных)
UPDATE retail.orders o
SET status = CASE
  WHEN EXISTS (SELECT 1 FROM retail.payments p WHERE p.order_id=o.order_id) THEN 'paid'
  ELSE CASE WHEN random() < 0.1 THEN 'canceled' ELSE 'new' END
END;

-- Движения по складу: продажи уменьшают остатки
INSERT INTO retail.inventory_movements(store_id, product_id, qty_change, reason, created_at)
SELECT o.store_id, oi.product_id, -oi.qty, 'sale', o.created_at
FROM retail.orders o
JOIN retail.order_items oi ON oi.order_id = o.order_id;

-- Применим движения к остаткам
UPDATE retail.stock s
SET qty_on_hand = GREATEST(0, s.qty_on_hand + mv.sum_change)
FROM (
  SELECT store_id, product_id, SUM(qty_change) AS sum_change
  FROM retail.inventory_movements
  GROUP BY store_id, product_id
) mv
WHERE mv.store_id = s.store_id AND mv.product_id = s.product_id;
