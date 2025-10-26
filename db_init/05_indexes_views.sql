-- Индексы
CREATE INDEX IF NOT EXISTS idx_orders_store_created ON retail.orders(store_id, created_at);
CREATE INDEX IF NOT EXISTS idx_order_items_product ON retail.order_items(product_id);
CREATE INDEX IF NOT EXISTS idx_payments_order ON retail.payments(order_id);
CREATE INDEX IF NOT EXISTS idx_stock_product ON retail.stock(product_id);

-- Агрегированные представления
CREATE OR REPLACE VIEW retail.v_sales_by_store AS
SELECT o.store_id, s.code AS store_code,
       date_trunc('day', o.created_at) AS day,
       SUM(o.total_amount) AS sales
FROM retail.orders o
JOIN retail.stores s ON s.store_id=o.store_id
WHERE o.status IN ('paid','shipped','refunded')
GROUP BY o.store_id, s.code, date_trunc('day', o.created_at);

CREATE OR REPLACE VIEW retail.v_top_products AS
SELECT p.product_id, p.sku, p.name,
       SUM(oi.qty) AS qty_sold,
       SUM(oi.qty*oi.price) AS revenue
FROM retail.order_items oi
JOIN retail.products p ON p.product_id=oi.product_id
GROUP BY p.product_id, p.sku, p.name
ORDER BY revenue DESC
LIMIT 50;
