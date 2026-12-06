-- connection-test.sql
-- Smoke test run with SQLcl as the application user (see tests/sqlcl-run.sh).
-- Exits with a non-zero code if the schema is not in the expected state.
WHENEVER SQLERROR EXIT FAILURE
SET FEEDBACK OFF
SELECT user AS connected_user, sys_context('USERENV','CON_NAME') AS container FROM dual;
SELECT (SELECT COUNT(*) FROM customers) AS customers, (SELECT COUNT(*) FROM orders) AS orders FROM dual;
DECLARE
  v_customers NUMBER;
  v_orders NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_customers FROM customers;
  SELECT COUNT(*) INTO v_orders FROM orders;
  IF v_customers < 5 OR v_orders < 8 THEN
    RAISE_APPLICATION_ERROR(-20010, 'seed data missing');
  END IF;
END;
/
SELECT 'SQLCL TEST OK' AS result FROM dual;
