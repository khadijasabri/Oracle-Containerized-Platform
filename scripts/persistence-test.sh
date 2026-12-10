#!/usr/bin/env bash
# persistence-test.sh - Persistence across container removal (Project 20, criterion A3)
#
#   1. checks that the platform is healthy and that the data volume exists
#   2. writes a uniquely tagged row; records the table counts, the container ID and the volume
#   3. removes the container and the network with "docker compose down" (volumes are kept)
#   4. recreates the platform with "docker compose up -d" and waits for "healthy"
#   5. checks: new container, same volume, tagged row back, table counts unchanged
# The exit code is 0 only if every check passes. The tagged row stays in app_events.
# Database access is local SYSDBA inside the container: no password is needed.
#
# Usage, from the project root: bash scripts/persistence-test.sh
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 2
env_value() { grep -E "^$1=" "$ROOT/.env" 2>/dev/null | head -n1 | cut -d= -f2- | tr -d '\r' || true; }
CONTAINER="${ORACLE_CONTAINER_NAME:-$(env_value ORACLE_CONTAINER_NAME)}"
CONTAINER="${CONTAINER:-oracle-free-dev}"
APP_USER="${APP_USER:-$(env_value APP_USER)}"
APP_USER="${APP_USER:-app_user}"
APP_USER_UC="$(echo "$APP_USER" | tr '[:lower:]' '[:upper:]')"
PROJECT="$(docker compose config 2>/dev/null | awk '/^name:/ {print $2; exit}')"
VOLUME="${PROJECT}_oracle-data"
START=$SECONDS
failed=0
ERRFILE="$(mktemp)"
trap 'rm -f "$ERRFILE"' EXIT

pass() { echo "PERSIST PASS: $*"; }
fail() { echo "PERSIST FAIL: $*"; failed=$((failed + 1)); }
die() { echo "PERSIST FAIL: $*"; echo "PERSIST FAILED: stopped after $((SECONDS - START))s"; exit 1; }
clean() { tr -d '\r' | sed -e 's/^[[:space:]]*//' -e 's/[[:space:]]*$//' -e '/^$/d' | head -n1; }
sql_pdb() { printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0\n%s\nEXIT\n' "$1" | docker exec -i -e ORACLE_PDB_SID=FREEPDB1 "$CONTAINER" sqlplus -s "/ as sysdba" 2>/dev/null | clean; }
health() { docker inspect --format '{{.State.Health.Status}}' "$CONTAINER" 2>/dev/null || echo missing; }

[ -n "$PROJECT" ] || die "cannot read the Compose project name"
[ "$(health)" = "healthy" ] || die "container $CONTAINER is not healthy before the test (status: $(health))"
docker volume inspect "$VOLUME" > /dev/null 2>&1 || die "data volume $VOLUME not found before the test"
pass "platform healthy; project $PROJECT; data volume $VOLUME exists"

TOKEN="persist-$(date -u +%Y%m%dT%H%M%SZ)-$RANDOM"
ID_BEFORE="$(docker inspect --format '{{.Id}}' "$CONTAINER")"
VOL_BEFORE="$(docker volume inspect --format '{{.CreatedAt}}' "$VOLUME")"
CUST_BEFORE="$(sql_pdb "SELECT COUNT(*) FROM ${APP_USER_UC}.customers;")"
ORD_BEFORE="$(sql_pdb "SELECT COUNT(*) FROM ${APP_USER_UC}.orders;")"
[[ "$CUST_BEFORE" =~ ^[0-9]+$ && "$ORD_BEFORE" =~ ^[0-9]+$ ]] || die "cannot read the table counts (customers '${CUST_BEFORE:-none}', orders '${ORD_BEFORE:-none}')"

sql_pdb "INSERT INTO ${APP_USER_UC}.app_events (event_source, message) VALUES ('persistence-script', '${TOKEN}');
COMMIT;" > /dev/null
rows="$(sql_pdb "SELECT COUNT(*) FROM ${APP_USER_UC}.app_events WHERE message = '${TOKEN}';")"
[ "$rows" = "1" ] || die "the tagged row was not written (count: ${rows:-no answer})"
pass "tagged row written ($TOKEN); customers $CUST_BEFORE, orders $ORD_BEFORE; container ${ID_BEFORE:0:12}"

T0=$SECONDS
docker compose down > /dev/null 2> "$ERRFILE" || { tail -n 3 "$ERRFILE"; die "docker compose down failed"; }
down_s=$((SECONDS - T0))
if docker inspect "$CONTAINER" > /dev/null 2>&1; then die "the container still exists after down"; fi
docker volume inspect "$VOLUME" > /dev/null 2>&1 || die "THE DATA VOLUME IS GONE after down (volume $VOLUME not found)"
pass "container removed, data volume kept (${down_s}s)"

T1=$SECONDS
docker compose up -d > /dev/null 2> "$ERRFILE" || { tail -n 3 "$ERRFILE"; die "docker compose up failed"; }
deadline=$((SECONDS + 600))
until [ "$(health)" = "healthy" ]; do
  [ "$SECONDS" -lt "$deadline" ] || die "container not healthy 600 s after the recreation (status: $(health))"
  sleep 2
done
up_s=$((SECONDS - T1))
pass "platform recreated and healthy in ${up_s}s"

ID_AFTER="$(docker inspect --format '{{.Id}}' "$CONTAINER")"
[ "$ID_AFTER" != "$ID_BEFORE" ] && pass "new container (${ID_BEFORE:0:12} replaced by ${ID_AFTER:0:12})" || fail "the container was not replaced"
VOL_AFTER="$(docker volume inspect --format '{{.CreatedAt}}' "$VOLUME" 2>/dev/null || echo missing)"
[ "$VOL_AFTER" = "$VOL_BEFORE" ] && pass "same data volume (created $VOL_BEFORE)" || fail "the volume changed (before $VOL_BEFORE, after $VOL_AFTER)"
rows="$(sql_pdb "SELECT COUNT(*) FROM ${APP_USER_UC}.app_events WHERE message = '${TOKEN}';")"
[ "$rows" = "1" ] && pass "tagged row found after the recreation" || fail "tagged row missing after the recreation (count: ${rows:-no answer})"
c="$(sql_pdb "SELECT COUNT(*) FROM ${APP_USER_UC}.customers;")"
o="$(sql_pdb "SELECT COUNT(*) FROM ${APP_USER_UC}.orders;")"
[ "$c" = "$CUST_BEFORE" ] && pass "customers unchanged ($c)" || fail "customers changed (before $CUST_BEFORE, after ${c:-none})"
[ "$o" = "$ORD_BEFORE" ] && pass "orders unchanged ($o)" || fail "orders changed (before $ORD_BEFORE, after ${o:-none})"

if [ "$failed" -eq 0 ]; then
  echo "PERSIST OK: data survived the removal of the container (total $((SECONDS - START))s)"
  exit 0
fi
echo "PERSIST FAILED: $failed check(s) failed (total $((SECONDS - START))s)"
exit 1
