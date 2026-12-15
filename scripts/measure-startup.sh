#!/usr/bin/env bash
# measure-startup.sh - Repeated start-up measurements, data volume kept (Project 20)
#
# Modes:
#   stop-start  docker stop, then docker start of the same container
#   recreate    docker compose down (never with -v), then docker compose up -d
# A warm-up "docker compose up -d" runs first: switching from PowerShell to WSL makes Compose
# recreate the container once (O-31), and this one-off must not enter the measurements.
# The timer of each run starts when the stop (or the down) has finished and ends when the Docker
# status is "healthy" (polled every second). One CSV row per run is appended to
# docs/test-results/startup-measurements.csv; mean, minimum and maximum are printed.
#
# Usage, from the project root: bash scripts/measure-startup.sh [stop-start|recreate] [runs]
set -uo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT" || exit 2
env_value() { grep -E "^$1=" "$ROOT/.env" 2>/dev/null | head -n1 | cut -d= -f2- | tr -d '\r' || true; }
CONTAINER="${ORACLE_CONTAINER_NAME:-$(env_value ORACLE_CONTAINER_NAME)}"
CONTAINER="${CONTAINER:-oracle-free-dev}"
MODE="${1:-stop-start}"
RUNS="${2:-5}"
CSV="$ROOT/docs/test-results/startup-measurements.csv"

die() { echo "MEASURE FAIL: $*"; exit 1; }
case "$MODE" in
  stop-start|recreate) ;;
  *) echo "MEASURE FAIL: unknown mode '$MODE' (use stop-start or recreate)"; exit 2 ;;
esac
if ! [[ "$RUNS" =~ ^[0-9]+$ ]] || [ "$RUNS" -lt 1 ] || [ "$RUNS" -gt 20 ]; then
  echo "MEASURE FAIL: the number of runs must be between 1 and 20"; exit 2
fi

now_ms() { echo $(( $(date +%s%N) / 1000000 )); }
health() { docker inspect --format '{{.State.Health.Status}}' "$CONTAINER" 2>/dev/null || echo missing; }
wait_healthy() {
  local deadline=$(( $(now_ms) + 600000 ))
  until [ "$(health)" = "healthy" ]; do
    [ "$(now_ms)" -lt "$deadline" ] || return 1
    sleep 1
  done
}

echo "MEASURE INFO: mode $MODE, $RUNS runs, warm-up first (docker compose up -d)"
docker compose up -d > /dev/null 2>&1 || die "docker compose up failed during the warm-up"
wait_healthy || die "container not healthy 600 s after the warm-up"

mkdir -p "$(dirname "$CSV")"
[ -f "$CSV" ] || echo "batch,mode,run,stop_ms,time_to_healthy_ms,mem_usage" > "$CSV"
BATCH="$(date -u +%Y%m%dT%H%M%SZ)"
TMP="$(mktemp)"
trap 'rm -f "$TMP"' EXIT

for i in $(seq 1 "$RUNS"); do
  if [ "$MODE" = "stop-start" ]; then
    t0=$(now_ms)
    docker stop "$CONTAINER" > /dev/null 2>&1 || die "run $i: docker stop failed"
    t1=$(now_ms)
    docker start "$CONTAINER" > /dev/null 2>&1 || die "run $i: docker start failed"
  else
    t0=$(now_ms)
    docker compose down > /dev/null 2>&1 || die "run $i: docker compose down failed"
    t1=$(now_ms)
    docker compose up -d > /dev/null 2>&1 || die "run $i: docker compose up failed"
  fi
  wait_healthy || die "run $i: container not healthy 600 s after the start"
  t2=$(now_ms)
  mem="$(docker stats --no-stream --format '{{.MemUsage}}' "$CONTAINER" 2>/dev/null | tr -d ',')"
  row="$BATCH,$MODE,$i,$((t1 - t0)),$((t2 - t1)),$mem"
  echo "$row" >> "$CSV"
  echo "$row" >> "$TMP"
  awk -v i="$i" -v s="$((t1 - t0))" -v h="$((t2 - t1))" -v m="$mem" 'BEGIN { printf "MEASURE RUN %d: stop %.1fs, healthy %.1fs after the start, memory %s\n", i, s / 1000, h / 1000, m }'
done

awk -F, -v mode="$MODE" '
  { h = $5 / 1000; s = $4 / 1000; n++; sh += h; ss += s
    if (n == 1 || h < minh) minh = h; if (n == 1 || h > maxh) maxh = h
    if (n == 1 || s < mins) mins = s; if (n == 1 || s > maxs) maxs = s }
  END { printf "MEASURE SUMMARY %s n=%d: healthy mean=%.1fs min=%.1fs max=%.1fs | stop mean=%.1fs min=%.1fs max=%.1fs\n", mode, n, sh / n, minh, maxh, ss / n, mins, maxs }' "$TMP"
echo "MEASURE OK: rows appended to docs/test-results/startup-measurements.csv"
