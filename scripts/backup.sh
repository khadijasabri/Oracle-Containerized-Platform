#!/usr/bin/env bash
# backup.sh - Logical backup of the application schema with Data Pump (Project 20)
#
#   1. checks that the database container is healthy
#   2. runs expdp as the application user (least privilege) inside the container;
#      the password comes from the Docker secret and goes through a temporary
#      parameter file, never through a command line
#   3. the dump is written to the backup volume (/backup)
#   4. copies dump and log to ./backups on the host (copy outside Docker) and
#      records a SHA-256 checksum
#   5. appends one line to backups/backup.log
#
# Usage, from the project root: bash scripts/backup.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
HOST_BACKUP_DIR="$ROOT/backups"
LOG_FILE="$HOST_BACKUP_DIR/backup.log"

env_value() { grep -E "^$1=" "$ROOT/.env" 2>/dev/null | head -n1 | cut -d= -f2- | tr -d '\r' || true; }
CONTAINER="${ORACLE_CONTAINER_NAME:-$(env_value ORACLE_CONTAINER_NAME)}"
CONTAINER="${CONTAINER:-oracle-free-dev}"
APP_USER="${APP_USER:-$(env_value APP_USER)}"
APP_USER="${APP_USER:-app_user}"

STAMP="$(date -u +%Y%m%dT%H%M%SZ)"
DUMP="app_${STAMP}.dmp"
EXPORT_LOG="app_${STAMP}_export.log"
START=$SECONDS

log() { echo "BACKUP [$(date -u +%H:%M:%S)]: $*"; }
record() { echo "$(date -u +%Y-%m-%dT%H:%M:%SZ) $*" >> "$LOG_FILE"; }
fail() { log "ERROR: $*"; record "FAILED dump=$DUMP reason=\"$*\""; exit 1; }

mkdir -p "$HOST_BACKUP_DIR"

status="$(docker inspect --format '{{.State.Health.Status}}' "$CONTAINER" 2>/dev/null || echo missing)"
[ "$status" = "healthy" ] || fail "container $CONTAINER is not healthy (status: $status)"

log "exporting schema $APP_USER to /backup/$DUMP"
docker exec -i "$CONTAINER" bash -s -- "$APP_USER" "$DUMP" "$EXPORT_LOG" <<'IN_CONTAINER' || fail "Data Pump export failed (see /backup/$EXPORT_LOG in the container)"
set -eu
umask 077
PARFILE="$(mktemp /tmp/expdp.XXXXXX)"
trap 'rm -f "$PARFILE"' EXIT
printf 'userid=%s/%s@FREEPDB1\n' "$1" "$(cat /run/secrets/app_user_pwd)" > "$PARFILE"
expdp parfile="$PARFILE" schemas="$(echo "$1" | tr '[:lower:]' '[:upper:]')" directory=BACKUP_DIR dumpfile="$2" logfile="$3" < /dev/null
IN_CONTAINER

size="$(docker exec "$CONTAINER" stat -c %s "/backup/$DUMP")" || fail "dump file not found in the container"
[ "$size" -gt 0 ] || fail "dump file is empty"

docker cp "$CONTAINER:/backup/$DUMP" "$HOST_BACKUP_DIR/$DUMP" > /dev/null || fail "copy of the dump to the host failed"
docker cp "$CONTAINER:/backup/$EXPORT_LOG" "$HOST_BACKUP_DIR/$EXPORT_LOG" > /dev/null || fail "copy of the export log failed"

host_size="$(stat -c %s "$HOST_BACKUP_DIR/$DUMP")"
[ "$host_size" = "$size" ] || fail "size mismatch (container $size, host $host_size)"
( cd "$HOST_BACKUP_DIR" && sha256sum "$DUMP" > "$DUMP.sha256" )
checksum="$(cut -d' ' -f1 "$HOST_BACKUP_DIR/$DUMP.sha256")"

duration=$((SECONDS - START))
log "done: $DUMP, $size bytes, sha256 ${checksum:0:16}..., ${duration}s"
record "OK dump=$DUMP bytes=$size sha256=$checksum seconds=$duration"
