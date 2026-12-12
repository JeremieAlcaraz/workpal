#!/usr/bin/env bash
# Build DemoDriver.app (keys + recording) with a stable bundle id, so its macOS permissions stick.
set -euo pipefail
cd "$(dirname "$0")"
out="${DEMO_BUILD_DIR:-../../.build/demo}"
app="$out/DemoDriver.app"
mkdir -p "$app/Contents/MacOS"
swiftc -O -target "$(uname -m)-apple-macos13" DemoDriver/main.swift -o "$app/Contents/MacOS/DemoDriver"
cat >"$app/Contents/Info.plist" <<PLIST
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0"><dict>
  <key>CFBundleIdentifier</key><string>com.jeremie.workpal.demo-driver</string>
  <key>CFBundleName</key><string>DemoDriver</string>
  <key>CFBundleExecutable</key><string>DemoDriver</string>
  <key>CFBundlePackageType</key><string>APPL</string>
  <key>LSUIElement</key><true/>
</dict></plist>
PLIST
# A stable signature keeps the Accessibility / Screen Recording grants across rebuilds.
if command -v sign-dev-app >/dev/null; then
  sign-dev-app "$app" --install
else
  codesign --force --sign - "$app"
  echo "⚠️  ad-hoc signature: permissions will be asked again after each rebuild"
fi
