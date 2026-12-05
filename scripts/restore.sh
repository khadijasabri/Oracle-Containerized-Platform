#!/usr/bin/env bash
# restore.sh - Restore the application schema from a Data Pump dump (Project 20)
#
#   1. picks the dump (argument, otherwise the newest one in ./backups) and verifies its SHA-256
#   2. checks that the database container is healthy
#   3. copies the dump from the host into the backup volume (/backup); after the loss
#      of the volume, the host copy is the independent one
#   4. runs impdp as the application user, replacing existing tables
#   5. compares the row counts in the database with those recorded in the export log
#   6. appends one line to backups/backup.log
#
# Usage, from the project root: bash scripts/restore.sh [dump_file_name]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOST_BACKUP_DIR="$ROOT/backups"
LOG_FILE="$HOST_BACKUP_DIR/backup.log"

env_value() { grep -E "^$1=" "$ROOT/.env" 2>/dev/null | head -n1 | cut -d= -f2- | tr -d '\r' || true; }
CONTAINER="${ORACLE_CONTAINER_NAME:-$(env_value ORACLE_CONTAINER_NAME)}"
CONTAINER="${CONTAINER:-oracle-free-dev}"
APP_USER="${APP_USER:-$(env_value APP_USER)}"
APP_USER="${APP_USER:-app_user}"
APP_USER_UC="$(echo "$APP_USER" | tr '[:lower:]' '[:upper:]')"
START=$SECONDS

DUMP="${1:-}"
log() { echo "RESTORE [$(date -u +%H:%M:%S)]: $*"; }
record() { echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) $*" >> "$LOG_FILE"; }
fail() { log "ERROR: $*"; record "RESTORE-FAILED dump=${DUMP:-none} reason=\"$*\""; exit 1; }

mkdir -p "$HOST_BACKUP_DIR"
if [ -z "$DUMP" ]; then
  latest="$(ls -1t "$HOST_BACKUP_DIR"/app_*.dmp 2>/dev/null | head -n1 || true)"
  DUMP="$(basename "${latest:-none}")"
fi
IMPORT_LOG="${DUMP%.dmp}_import_$(date -u +%H%M%S).log"
EXPORT_LOG_HOST="$HOST_BACKUP_DIR/${DUMP%.dmp}_export.log"

[ -f "$HOST_BACKUP_DIR/$DUMP" ] || fail "dump file not found in $HOST_BACKUP_DIR: $DUMP"
[ -f "$HOST_BACKUP_DIR/$DUMP.sha256" ] || fail "checksum file missing for $DUMP"
( cd "$HOST_BACKUP_DIR" && sha256sum -c "$DUMP.sha256" > /dev/null ) || fail "checksum mismatch: the dump was modified or damaged"
log "checksum verified for $DUMP"

status="$(docker inspect --format '{{.State.Health.Status}}' "$CONTAINER" 2>/dev/null || echo missing)"
[ "$status" = "healthy" ] || fail "container $CONTAINER is not healthy (status: $status)"

docker cp "$HOST_BACKUP_DIR/$DUMP" "$CONTAINER:/backup/$DUMP" > /dev/null || fail "copy of the dump into the container failed"
docker exec -u root "$CONTAINER" chown oracle:oinstall "/backup/$DUMP" || fail "could not give the dump to the oracle user"

log "importing schema $APP_USER from /backup/$DUMP"
docker exec -i "$CONTAINER" bash -s -- "$APP_USER" "$DUMP" "$IMPORT_LOG" <<'IN_CONTAINER' || fail "Data Pump import failed (see /backup/$IMPORT_LOG in the container)"
set -eu
umask 077
PARFILE="$(mktemp /tmp/impdp.XXXXXX)"
trap 'rm -f "$PARFILE"' EXIT
printf 'userid=%s/%s@FREEPDB1\n' "$1" "$(cat /run/secrets/app_user_pwd)" > "$PARFILE"
impdp parfile="$PARFILE" schemas="$(echo "$1" | tr '[:lower:]' '[:upper:]')" directory=BACKUP_DIR dumpfile="$2" logfile="$3" table_exists_action=replace < /dev/null
IN_CONTAINER

docker cp "$CONTAINER:/backup/$IMPORT_LOG" "$HOST_BACKUP_DIR/$IMPORT_LOG" > /dev/null || log "warning: import log not copied to the host"

[ -f "$EXPORT_LOG_HOST" ] || fail "export log missing on the host: $EXPORT_LOG_HOST"
expected="$(grep -E '^\. \. exported' "$EXPORT_LOG_HOST" | sed -E 's/.*"([A-Z0-9_$]+)"[[:space:]]+[0-9.]+ [KMG]?B[[:space:]]+([0-9]+) rows.*/\1 \2/' || true)"
[ -n "$expected" ] || fail "no table counts found in the export log"
mismatch=0
while read -r table rows; do
  actual="$(printf 'SET HEADING OFF FEEDBACK OFF PAGESIZE 0\nSELECT COUNT(*) FROM %s.%s;\nEXIT\n' "$APP_USER_UC" "$table" | docker exec -e ORACLE_PDB_SID=FREEPDB1 -i "$CONTAINER" sqlplus -s "/ as sysdba" | tr -d '[:space:]')"
  if [ "$actual" = "$rows" ]; then
    log "VERIFY PASS: $table has $actual rows"
  else
    log "VERIFY FAIL: $table expected $rows, found '$actual'"
    mismatch=1
  fi
done <<< "$expected"
[ "$mismatch" -eq 0 ] || fail "row counts differ from the export log"

duration=$((SECONDS - START))
log "restore complete: $DUMP, ${duration}s"
record "RESTORE-OK dump=$DUMP seconds=$duration"
