"""Test application for the Oracle platform (Project 20).

Connects to Oracle over the Compose network, runs queries, inserts a record,
reads it back and exits with a non-zero code on any failure.
The password is read from a Docker secret file, never from the code or the image.
"""
import os
import sys
import time
import uuid

import oracledb

DB_HOST = os.environ.get("DB_HOST", "oracle-db")
DB_PORT = os.environ.get("DB_PORT", "1521")
DB_SERVICE = os.environ.get("DB_SERVICE", "FREEPDB1")
DB_USER = os.environ.get("DB_USER", "app_user")
PWD_FILE = os.environ.get("DB_PASSWORD_FILE", "/run/secrets/app_user_pwd")
MAX_ATTEMPTS = int(os.environ.get("DB_CONNECT_ATTEMPTS", "10"))
RETRY_DELAY_S = 3


def log(message):
    print("APP [%s]: %s" % (time.strftime("%H:%M:%S", time.gmtime()), message), flush=True)


def read_password():
    with open(PWD_FILE, encoding="utf-8") as handle:
        return handle.read().strip()


def connect(password):
    dsn = "%s:%s/%s" % (DB_HOST, DB_PORT, DB_SERVICE)
    for attempt in range(1, MAX_ATTEMPTS + 1):
        try:
            connection = oracledb.connect(user=DB_USER, password=password, dsn=dsn)
            log("connected to %s as %s (attempt %d)" % (dsn, DB_USER, attempt))
            return connection
        except oracledb.Error as exc:
            log("connection attempt %d/%d failed: %s" % (attempt, MAX_ATTEMPTS, exc))
            time.sleep(RETRY_DELAY_S)
    log("ERROR: could not connect to the database")
    return None


def main():
    connection = connect(read_password())
    if connection is None:
        return 2
    with connection:
        cursor = connection.cursor()

        cursor.execute("SELECT sys_context('USERENV','SESSION_USER'), sys_context('USERENV','CON_NAME') FROM dual")
        user, container = cursor.fetchone()
        log("database version %s, session user %s, container %s" % (connection.version, user, container))

        token = uuid.uuid4().hex[:12]
        message = "inserted by python app, token %s" % token
        cursor.execute("INSERT INTO app_events (event_source, message) VALUES (:src, :msg)", src="python-app", msg=message)
        connection.commit()
        log("insert committed")

        cursor.execute("SELECT event_id, message FROM app_events WHERE message = :msg", msg=message)
        row = cursor.fetchone()
        if row is None:
            log("ERROR: the inserted row was not found")
            return 1
        log("read back: event_id=%s message='%s'" % (row[0], row[1]))

        cursor.execute("SELECT COUNT(*) FROM customers")
        customers = cursor.fetchone()[0]
        cursor.execute("SELECT COUNT(*) FROM orders")
        orders = cursor.fetchone()[0]
        log("business data: %d customers, %d orders" % (customers, orders))

        cursor.execute("SELECT c.company_name, SUM(o.amount) AS total FROM customers c JOIN orders o ON o.customer_id = c.customer_id GROUP BY c.company_name ORDER BY total DESC FETCH FIRST 1 ROWS ONLY")
        name, total = cursor.fetchone()
        log("top customer by order amount: %s (%s)" % (name, total))
    log("test completed successfully")
    return 0


if __name__ == "__main__":
    sys.exit(main())
