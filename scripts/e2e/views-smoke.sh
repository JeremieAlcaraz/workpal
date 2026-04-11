#!/usr/bin/env bash
set -euo pipefail

ROOT_DIR="$(cd "$(dirname "$0")/../.." && pwd)"
ARTIFACTS_DIR="${1:-$ROOT_DIR/.artifacts/workpal-e2e}"
QUERY="${WORKPAL_E2E_QUERY:-viewlab}"

mkdir -p "$ARTIFACTS_DIR"

cleanup() {
  pkill -f "\.build/debug/WorkPal" >/dev/null 2>&1 || true
  pkill -f "WorkPal.app/Contents/MacOS/WorkPal" >/dev/null 2>&1 || true
}

run_mode() {
  local mode="$1"
  local log_file="$ARTIFACTS_DIR/${mode}.log"
  local shot_file="$ARTIFACTS_DIR/${mode}.png"

  echo "[E2E] Running mode=$mode query=$QUERY"
  WORKPAL_E2E_AUTO_OPEN=1 \
  WORKPAL_E2E_QUERY="$QUERY" \
  WORKPAL_E2E_VIEW="$mode" \
  .build/debug/WorkPal >"$log_file" 2>&1 &
  local pid=$!

  sleep 4
  screencapture -x "$shot_file"

  kill "$pid" >/dev/null 2>&1 || true
  wait "$pid" >/dev/null 2>&1 || true
  sleep 0.5
}

cd "$ROOT_DIR"
cleanup
swift build >/dev/null

for mode in list gallery table; do
  run_mode "$mode"
done

cleanup

echo "[E2E] Done. Artifacts: $ARTIFACTS_DIR"
