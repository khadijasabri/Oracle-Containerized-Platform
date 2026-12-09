#!/usr/bin/env bash
# health-check.sh - Readiness report of the Oracle platform (Project 20)
#
# Read-only: it changes nothing. It prints one line per check and exits with code 0 only
# if every check passes, so that a person or another script can rely on the exit code.
# It uses local SYSDBA authentication inside the container: no password is needed.
#
# Usage, from the project root: bash scripts/health-check.sh
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
env_value() { grep -E "^$1=" "$ROOT/.env" 2>/dev/null | head -n1 | cut -d= -f2- | tr -d '\r' || true; }
CONTAINER="${ORACLE_CONTAINER_NAME:-$(env_value ORACLE_CONTAINER_NAME)}"
CONTAINER="${CONTAINER:-oracle-free-dev}"
APP_USER="${APP_USER:-$(env_value APP_USER)}"
APP_USER="${APP_USER:-app_user}"
APP_USER_UC="$(echo "$APP_USER" | tr '[:lower:]' '[:upper:]')"
START=$SECONDS
failed=0

pass() { echo "HEALTH PASS: $*"; }
fail() { echo "HEALTH FAIL: $*"; failed=$((failed + 1)); }
info() { echo "HEALTH INFO: $*"; }
finish() {
  if [ "$failed" -eq 0 ]; then
    echo "HEALTH OK: all checks passed in $((SECONDS - START))s"
    exit 0
  fi
  echo "HEALTH FAILED: $failed check(s) failed in $((SECONDS - START))s"
  exit 1
}

# First non-empty line of the input, trimmed
clean() { tr -d '\r' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d' | head -n1; }
# One SQL statement as SYSDBA, in the container root (sql_root) or in the pluggable database (sql_pdb)
sql_root() { printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0\n%s\nEXIT\n' "$1" | docker exec -i "$CONTAINER" sqlplus -s "/ as sysdba" 2>/dev/null | clean; }
sql_pdb() { printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0\n%s\nEXIT\n' "$1" | docker exec -i -e ORACLE_PDB_SID=FREEPDB1 "$CONTAINER" sqlplus -s "/ as sysdba" 2>/dev/null | clean; }
check_count() {
  local n
  n="$(sql_pdb "$2")"
  if [[ "$n" =~ ^[0-9]+$ ]] && [ "$n" -ge "$3" ]; then
    pass "$1: $n rows (at least $3)"
  else
    fail "$1: '${n:-no answer}' (expected at least $3)"
  fi
}

state="$(docker inspect --format '{{.State.Status}}' "$CONTAINER" 2>/dev/null || echo missing)"
if [ "$state" = "running" ]; then
  pass "container $CONTAINER is running"
else
  fail "container $CONTAINER is $state"
  finish
fi

health="$(docker inspect --format '{{.State.Health.Status}}' "$CONTAINER" 2>/dev/null || echo unknown)"
[ "$health" = "healthy" ] && pass "Docker health status is healthy" || fail "Docker health status is $health"

docker exec "$CONTAINER" test -f /tmp/platform-ready && pass "readiness marker present (initialization finished)" || fail "readiness marker missing"

v="$(sql_root 'SELECT status FROM v$instance;')"
[ "$v" = "OPEN" ] && pass "instance status is OPEN" || fail "instance status is '${v:-no answer}'"

v="$(sql_root "SELECT open_mode FROM v\$pdbs WHERE name = 'FREEPDB1';")"
[ "$v" = "READ WRITE" ] && pass "FREEPDB1 is READ WRITE" || fail "FREEPDB1 open mode is '${v:-no answer}'"

check_count "customers" "SELECT COUNT(*) FROM ${APP_USER_UC}.customers;" 5
check_count "orders" "SELECT COUNT(*) FROM ${APP_USER_UC}.orders;" 8

v="$(sql_pdb "SELECT directory_path FROM dba_directories WHERE directory_name = 'BACKUP_DIR';")"
[ "$v" = "/backup" ] && pass "Data Pump directory BACKUP_DIR points to /backup" || fail "BACKUP_DIR is '${v:-missing}'"

docker exec "$CONTAINER" bash -c 'touch /backup/.health-write-test && rm /backup/.health-write-test' 2>/dev/null && pass "backup volume is writable" || fail "backup volume is not writable"

v="$(sql_root 'SELECT log_mode FROM v$database;')"
info "database log mode: ${v:-unknown}"

last="$(grep ' OK dump=' "$ROOT/backups/backup.log" 2>/dev/null | tail -n1 | cut -d' ' -f1 || true)"
if [ -n "$last" ]; then
  then_s="$(date -u -d "$last" +%s 2>/dev/null || echo 0)"
  info "last recorded backup: $last ($(( $(date -u +%s) - then_s ))s ago)"
else
  info "no backup recorded in backups/backup.log"
fi

finish
