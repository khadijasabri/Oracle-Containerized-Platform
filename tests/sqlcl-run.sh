#!/bin/sh
# sqlcl-run.sh - run a SQL script with SQLcl as the application user (Project 20).
# The password is read from a Docker secret file and sent to SQLcl on its standard
# input, so it never appears on a command line.
# Usage, inside the sqlcl container: sh sqlcl-run.sh /opt/oracle/sql_scripts/connection-test.sql
set -eu
SCRIPT="$1"
SECRET_FILE="${DB_PASSWORD_FILE:-/run/secrets/app_user_pwd}"
[ -r "$SECRET_FILE" ] || { echo "SQLCL-RUN: ERROR: password file not readable: $SECRET_FILE"; exit 2; }
[ -r "$SCRIPT" ] || { echo "SQLCL-RUN: ERROR: script not readable: $SCRIPT"; exit 2; }
{
  echo "WHENEVER SQLERROR EXIT FAILURE"
  printf 'connect %s/%s@%s:%s/%s\n' "$DB_USER" "$(cat "$SECRET_FILE")" "$DB_HOST" "$DB_PORT" "$DB_SERVICE"
  cat "$SCRIPT"
  echo ""
  echo "exit"
} | /opt/oracle/sqlcl/bin/sql -S /nolog
