-- Пересчёт суммы заказа
CREATE OR REPLACE FUNCTION retail.recalc_order_total(p_order_id BIGINT)
RETURNS void AS $$
BEGIN
  UPDATE retail.orders o
  SET total_amount = COALESCE((
    SELECT SUM(oi.qty*oi.price)::numeric(14,2)
    FROM retail.order_items oi
    WHERE oi.order_id = p_order_id
  ), 0)
  WHERE o.order_id = p_order_id;
END; $$ LANGUAGE plpgsql;

CREATE OR REPLACE FUNCTION retail.order_items_aiud()
RETURNS trigger AS $$
DECLARE v_order_id BIGINT;
BEGIN
  v_order_id := COALESCE(NEW.order_id, OLD.order_id);
  PERFORM retail.recalc_order_total(v_order_id);
  RETURN COALESCE(NEW, OLD);
END; $$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_order_items_aiud ON retail.order_items;
CREATE TRIGGER trg_order_items_aiud
AFTER INSERT OR UPDATE OR DELETE ON retail.order_items
FOR EACH ROW EXECUTE FUNCTION retail.order_items_aiud();

-- Аудит изменения статуса
CREATE OR REPLACE FUNCTION retail.audit_order_status()
RETURNS trigger AS $$
BEGIN
  IF TG_OP='UPDATE' AND NEW.status IS DISTINCT FROM OLD.status THEN
    INSERT INTO retail.orders_audit(order_id, old_status, new_status)
    VALUES (NEW.order_id, OLD.status, NEW.status);
  END IF;
  RETURN NEW;
END; $$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_orders_audit ON retail.orders;
CREATE TRIGGER trg_orders_audit
AFTER UPDATE ON retail.orders
FOR EACH ROW EXECUTE FUNCTION retail.audit_order_status();

-- Автоматические движения по складу при добавлении позиций (опционально)
-- (Для простоты — только INSERT; UPDATE/DELETE уже учтены общей пересборкой в seed)
CREATE OR REPLACE FUNCTION retail.stock_on_item_insert()
RETURNS trigger AS $$
BEGIN
  INSERT INTO retail.inventory_movements(store_id, product_id, qty_change, reason)
  SELECT o.store_id, NEW.product_id, -NEW.qty, 'sale'
  FROM retail.orders o WHERE o.order_id = NEW.order_id;

  UPDATE retail.stock s
  SET qty_on_hand = GREATEST(0, s.qty_on_hand - NEW.qty)
  FROM retail.orders o
  WHERE o.order_id = NEW.order_id AND s.store_id = o.store_id AND s.product_id = NEW.product_id;

  RETURN NEW;
END; $$ LANGUAGE plpgsql;

DROP TRIGGER IF EXISTS trg_stock_item_insert ON retail.order_items;
CREATE TRIGGER trg_stock_item_insert
AFTER INSERT ON retail.order_items
FOR EACH ROW EXECUTE FUNCTION retail.stock_on_item_insert();
