#!/usr/bin/env bash
# Record the scripted demo: WorkPal runs with the neutral demo config in ./config, never yours.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
out="$root/.build/demo"; mkdir -p "$out"
workpal="${WORKPAL_APP:-$HOME/Applications/Dev/WorkPal.app}"
driver="${DEMO_DRIVER_APP:-$HOME/Applications/Dev/DemoDriver.app}"
[ -d "$driver" ] || driver="$out/DemoDriver.app"

pkill -f "WorkPal.app/Contents/MacOS/WorkPal" 2>/dev/null || true
open -n --env XDG_CONFIG_HOME="$here/config" --stdout "$out/workpal.log" --stderr "$out/workpal.log" "$workpal"
sleep 2
rm -f "$out/demo.mov" "$out/demo.mov.openscreen"
open -W -n --stdout "$out/driver.log" --stderr "$out/driver.log" "$driver" --args "${DEMO_SCENARIO:-$here/scenario.json}" "$out/demo.mov"
pkill -f "WorkPal.app/Contents/MacOS/WorkPal" 2>/dev/null || true
cat "$out/driver.log"
ls "$out"/demo.mov* 2>/dev/null
