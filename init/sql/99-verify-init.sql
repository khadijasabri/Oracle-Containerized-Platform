-- 99-verify-init.sql
-- Fails (non-zero exit code) if the platform is not in the expected state.
-- Lesson of problem P-03: a log saying "completed successfully" is not a proof.
WHENEVER SQLERROR EXIT FAILURE
SET VERIFY OFF
ALTER SESSION SET CONTAINER = FREEPDB1;
SET SERVEROUTPUT ON

DECLARE
  v_user   CONSTANT VARCHAR2(128) := UPPER('&app_user');
  v_failed PLS_INTEGER := 0;
  v_tables NUMBER;
  v_n      NUMBER;
  PROCEDURE report(p_label IN VARCHAR2, p_ok IN BOOLEAN) IS
  BEGIN
    IF p_ok THEN
      DBMS_OUTPUT.PUT_LINE('VERIFY PASS: ' || p_label);
    ELSE
      DBMS_OUTPUT.PUT_LINE('VERIFY FAIL: ' || p_label);
      v_failed := v_failed + 1;
    END IF;
  END report;
BEGIN
  SELECT COUNT(*) INTO v_n FROM dba_users WHERE username = v_user AND account_status = 'OPEN';
  report('application user exists and is OPEN', v_n = 1);
  SELECT COUNT(*) INTO v_n FROM dba_sys_privs WHERE grantee = v_user AND privilege IN ('CREATE SESSION','CREATE TABLE','CREATE SEQUENCE');
  report('required privileges present (3 of 3)', v_n = 3);
  SELECT COUNT(*) INTO v_n FROM dba_sys_privs WHERE grantee = v_user AND privilege LIKE '%ANY%';
  report('no ANY privilege granted', v_n = 0);
  SELECT COUNT(*) INTO v_n FROM dba_role_privs WHERE grantee = v_user AND granted_role = 'DBA';
  report('DBA role not granted', v_n = 0);
  SELECT COUNT(*) INTO v_tables FROM dba_tables WHERE owner = v_user AND table_name IN ('CUSTOMERS','ORDERS','APP_EVENTS');
  report('3 demonstration tables exist', v_tables = 3);
  IF v_tables = 3 THEN
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || v_user || '.customers WHERE customer_code IN (''C001'',''C002'',''C003'',''C004'',''C005'')' INTO v_n;
    report('5 seed customers present', v_n = 5);
    EXECUTE IMMEDIATE 'SELECT COUNT(*) FROM ' || v_user || '.orders WHERE order_ref IN (''ORD-0001'',''ORD-0002'',''ORD-0003'',''ORD-0004'',''ORD-0005'',''ORD-0006'',''ORD-0007'',''ORD-0008'')' INTO v_n;
    report('8 seed orders present', v_n = 8);
  ELSE
    report('seed data checks skipped because tables are missing', FALSE);
  END IF;
  IF v_failed > 0 THEN
    RAISE_APPLICATION_ERROR(-20001, 'platform verification failed: ' || v_failed || ' check(s)');
  END IF;
  DBMS_OUTPUT.PUT_LINE('VERIFY OK: all checks passed');
END;
/
