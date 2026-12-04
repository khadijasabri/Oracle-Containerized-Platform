-- 02-create-tables.sql
-- Demonstration schema owned by the application user. Idempotent (IF NOT EXISTS).
-- No blank line inside a statement: SQL*Plus would end the statement there.
WHENEVER SQLERROR EXIT FAILURE
SET VERIFY OFF
ALTER SESSION SET CONTAINER = FREEPDB1;
SET SERVEROUTPUT ON
ALTER SESSION SET CURRENT_SCHEMA = &app_user;

CREATE TABLE IF NOT EXISTS customers (
  customer_id   NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  customer_code VARCHAR2(10)  NOT NULL,
  company_name  VARCHAR2(100) NOT NULL,
  country       VARCHAR2(50),
  created_at    TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  CONSTRAINT customers_code_uk UNIQUE (customer_code)
);

CREATE TABLE IF NOT EXISTS orders (
  order_id    NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  order_ref   VARCHAR2(20) NOT NULL,
  customer_id NUMBER NOT NULL,
  order_date  DATE DEFAULT SYSDATE NOT NULL,
  amount      NUMBER(10,2) NOT NULL,
  status      VARCHAR2(15) DEFAULT 'NEW' NOT NULL,
  CONSTRAINT orders_ref_uk UNIQUE (order_ref),
  CONSTRAINT orders_customer_fk FOREIGN KEY (customer_id) REFERENCES customers (customer_id),
  CONSTRAINT orders_status_ck CHECK (status IN ('NEW','PAID','SHIPPED','CANCELLED'))
);

CREATE INDEX IF NOT EXISTS orders_customer_ix ON orders (customer_id);

CREATE TABLE IF NOT EXISTS app_events (
  event_id     NUMBER GENERATED ALWAYS AS IDENTITY PRIMARY KEY,
  event_time   TIMESTAMP DEFAULT SYSTIMESTAMP NOT NULL,
  event_source VARCHAR2(50)  NOT NULL,
  message      VARCHAR2(400) NOT NULL
);
