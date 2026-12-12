#!/usr/bin/env bash
# Recording -> docs/demo.gif. With an OpenScreen project: crop on the palette, wallpaper, rounded
# corners and shadow by OpenScreen, then gifski. Shrinks until the GIF is under 5 MB.
set -euo pipefail
here="$(cd "$(dirname "$0")" && pwd)"
root="$(cd "$here/../.." && pwd)"
build="$root/.build/demo"
gif="${1:-$root/docs/demo.gif}"
openscreen=/Applications/Openscreen.app/Contents/MacOS/Openscreen
if [ -f "$build/demo.mov.openscreen" ]; then
  # Palette area: 760x420 pt centred slightly above the middle, plus a margin (fractions of the screen).
  python3 - "$build/demo.mov.openscreen" "$build/demo.mov.json" <<'PY'
import json, sys
project, meta = sys.argv[1], json.load(open(sys.argv[2]))
w, h = meta["width"], meta["height"]
cw, ch = 880, 560
x, y = (w - cw) / 2, (h - ch) / 2 - 40
d = json.load(open(project))
d["editor"].update(cropRegion={"x": x / w, "y": y / h, "width": cw / w, "height": ch / h},
                   autoZoomEnabled=False, padding=40, borderRadius=24)
json.dump(d, open(project, "w"), indent=2)
PY
  "$openscreen" export "$build/demo.mov.openscreen" -o "$build/demo.mp4" --quality good --fps 30 --json >/dev/null 2>&1
  src="$build/demo.mp4"; vf=""
else
  src="$build/demo.mov"
  read -r w h s < <(python3 -c 'import json,sys;m=json.load(open(sys.argv[1]));print(int(m["width"]),int(m["height"]),m["scale"])' "$src.json")
  vf=$(python3 -c "s=$s;print(f'crop={int(880*s)}:{int(560*s)}:{int(($w-880)/2*s)}:{int((($h-560)/2-40)*s)},')")
fi
# Cut OpenScreen's warm-up (empty frames before the palette) and the idle tail.
trim_start="${DEMO_TRIM_START:-2.6}"; trim_end="${DEMO_TRIM_END:-1.2}"
dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$src")
keep=$(python3 -c "print(max(1.0, $dur - $trim_start - $trim_end))")
frames="$(mktemp -d)"; trap 'rm -rf "$frames"' EXIT
for preset in "900 12 85" "840 12 80" "800 10 80" "720 10 75"; do
  set -- $preset
  rm -f "$frames"/*.png
  ffmpeg -loglevel error -ss "$trim_start" -t "$keep" -i "$src" -vf "${vf}fps=$2,scale=$1:-1:flags=lanczos" "$frames/%04d.png"
  gifski --quiet --fps "$2" --width "$1" --quality "$3" -o "$gif" "$frames"/*.png
  gifsicle -O3 --batch "$gif" 2>/dev/null || true
  size=$(stat -f%z "$gif")
  echo "width=$1 fps=$2 q=$3 -> $((size / 1024)) KB"
  [ "$size" -lt $((5 * 1024 * 1024)) ] && { echo "✅ $gif"; exit 0; }
done
echo "❌ still over 5 MB" >&2; exit 1
