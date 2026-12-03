-- 01-create-user.sql
-- Creates (or updates) the application user inside the pluggable database.
-- Idempotent: safe to run at every container start.
-- Variables app_user and app_pwd are DEFINEd by 01-init-platform.sh.
WHENEVER SQLERROR EXIT FAILURE
SET VERIFY OFF
ALTER SESSION SET CONTAINER = FREEPDB1;
-- Must come after the container switch, which resets the session state
SET SERVEROUTPUT ON

DECLARE
  v_exists NUMBER;
BEGIN
  SELECT COUNT(*) INTO v_exists FROM dba_users WHERE username = UPPER('&app_user');
  IF v_exists = 0 THEN
    EXECUTE IMMEDIATE 'CREATE USER &app_user IDENTIFIED BY "&app_pwd" DEFAULT TABLESPACE USERS QUOTA 200M ON USERS';
    DBMS_OUTPUT.PUT_LINE('application user created');
  ELSE
    EXECUTE IMMEDIATE 'ALTER USER &app_user IDENTIFIED BY "&app_pwd"';
    DBMS_OUTPUT.PUT_LINE('application user already exists, password synchronised');
  END IF;
END;
/

-- Least privilege: only what the demonstration application needs
GRANT CREATE SESSION, CREATE TABLE, CREATE SEQUENCE TO &app_user;
