#!/bin/bash
# 01-init-platform.sh
# Run by the image's runUserScripts.sh at EVERY container start (sourced: never call "exit").
# Executes init/sql/*.sql in alphabetical order, as SYSDBA, injecting the application
# user name and its password (read from a Docker secret, never from a versioned file).

PLATFORM_SQL_DIR="/opt/oracle/init-sql"
PLATFORM_PWD_FILE="/run/secrets/app_user_pwd"
PLATFORM_APP_USER="${APP_USER:-app_user}"

platform_log() { echo "PLATFORM-INIT [$(date -u +%H:%M:%S)]: $*"; }

platform_run_sql() {
  local file="$1" rc
  platform_log "running $(basename "$file")"
  {
    echo "DEFINE app_user = '${PLATFORM_APP_USER}'"
    echo "DEFINE app_pwd = '$(cat "$PLATFORM_PWD_FILE")'"
    cat "$file"
    echo ""            # guarantees the last SQL statement ends with a newline
    echo "EXIT"
  } | sqlplus -s "/ as sysdba"
  rc=${PIPESTATUS[1]}
  [ "$rc" -eq 0 ] || platform_log "ERROR: $(basename "$file") failed (sqlplus exit code $rc)"
  return "$rc"
}

platform_failed=0
if [ ! -r "$PLATFORM_PWD_FILE" ]; then
  platform_log "ERROR: secret $PLATFORM_PWD_FILE is not readable"
  platform_failed=1
else
  for platform_f in "$PLATFORM_SQL_DIR"/*.sql; do
    platform_run_sql "$platform_f" || { platform_failed=1; break; }
  done
fi

if [ "$platform_failed" -eq 0 ]; then
  platform_log "completed successfully"
else
  platform_log "ERROR: initialization did not complete"
fi
unset platform_f platform_failed
