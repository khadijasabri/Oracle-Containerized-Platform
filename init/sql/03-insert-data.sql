-- 03-insert-data.sql
-- Fictitious test data only. Idempotent: MERGE inserts a row only if its business key is absent.
WHENEVER SQLERROR EXIT FAILURE
SET VERIFY OFF
ALTER SESSION SET CONTAINER = FREEPDB1;
SET SERVEROUTPUT ON
ALTER SESSION SET CURRENT_SCHEMA = &app_user;

MERGE INTO customers c
USING (
  SELECT 'C001' AS customer_code, 'Demo Atlas Logistics' AS company_name, 'Morocco' AS country FROM dual UNION ALL
  SELECT 'C002', 'Demo Berber Retail',   'France'  FROM dual UNION ALL
  SELECT 'C003', 'Demo Cedar Telecom',   'Spain'   FROM dual UNION ALL
  SELECT 'C004', 'Demo Delta Insurance', 'Germany' FROM dual UNION ALL
  SELECT 'C005', 'Demo Elm Health',      'Canada'  FROM dual
) s
ON (c.customer_code = s.customer_code)
WHEN NOT MATCHED THEN INSERT (customer_code, company_name, country)
  VALUES (s.customer_code, s.company_name, s.country);

MERGE INTO orders o
USING (
  SELECT t.order_ref, c.customer_id, t.amount, t.status
  FROM (
    SELECT 'ORD-0001' AS order_ref, 'C001' AS customer_code, 1250.00 AS amount, 'PAID' AS status FROM dual UNION ALL
    SELECT 'ORD-0002', 'C001',  480.50, 'SHIPPED'   FROM dual UNION ALL
    SELECT 'ORD-0003', 'C002',  920.00, 'NEW'       FROM dual UNION ALL
    SELECT 'ORD-0004', 'C002',   75.25, 'PAID'      FROM dual UNION ALL
    SELECT 'ORD-0005', 'C003', 3100.00, 'PAID'      FROM dual UNION ALL
    SELECT 'ORD-0006', 'C004',  640.00, 'CANCELLED' FROM dual UNION ALL
    SELECT 'ORD-0007', 'C004', 1890.90, 'SHIPPED'   FROM dual UNION ALL
    SELECT 'ORD-0008', 'C005',  205.00, 'NEW'       FROM dual
  ) t
  JOIN customers c ON c.customer_code = t.customer_code
) s
ON (o.order_ref = s.order_ref)
WHEN NOT MATCHED THEN INSERT (order_ref, customer_id, amount, status)
  VALUES (s.order_ref, s.customer_id, s.amount, s.status);

COMMIT;
