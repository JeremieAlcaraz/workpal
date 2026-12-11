#!/bin/bash
set -e

echo "🚀 Building WorkPal.app..."

# 1. Build release version
echo "📦 Building release..."
swift build -c release

# 2. Create .app bundle structure
echo "📁 Creating app bundle..."
rm -rf WorkPal.app
mkdir -p WorkPal.app/Contents/MacOS
mkdir -p WorkPal.app/Contents/Resources

# 3. Copy the binary
echo "📋 Copying binary..."
cp .build/release/WorkPal WorkPal.app/Contents/MacOS/

# 4. Create Info.plist
echo "📝 Creating Info.plist..."
cat > WorkPal.app/Contents/Info.plist << 'EOF'
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
 "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleName</key>
    <string>WorkPal</string>
    <key>CFBundleIdentifier</key>
    <string>com.jeremie.workpal</string>
    <key>CFBundleExecutable</key>
    <string>WorkPal</string>
    <key>CFBundlePackageType</key>
    <string>APPL</string>
    <key>LSUIElement</key>
    <true/>
    <key>NSHighResolutionCapable</key>
    <true/>
</dict>
</plist>
EOF

# 5. Sign with a stable identity so macOS keeps the Accessibility grant across rebuilds
#    (an ad-hoc signature changes on every build and TCC then treats it as a new app).
SIGN_IDENTITY="${WORKPAL_SIGN_IDENTITY:-}"
if [ -z "$SIGN_IDENTITY" ]; then
    SIGN_IDENTITY=$(security find-identity -v -p codesigning 2>/dev/null \
        | grep -E '"(Local Dev Signing|Apple Development[^"]*|Developer ID Application[^"]*)"' \
        | head -1 | sed -E 's/.*"(.*)"/\1/')
fi
if [ -n "$SIGN_IDENTITY" ]; then
    echo "🔏 Signing with \"$SIGN_IDENTITY\"..."
    codesign --force --sign "$SIGN_IDENTITY" --identifier com.jeremie.workpal WorkPal.app
else
    echo "⚠️  No stable signing identity found: ad-hoc signature, Accessibility must be granted again after each build."
    echo "   Set WORKPAL_SIGN_IDENTITY or create a code-signing certificate in Keychain Access."
    codesign --force --sign - WorkPal.app
fi

# 6. Create LaunchAgent for startup (optional)
echo "🔧 Creating LaunchAgent (optional)..."
mkdir -p ~/Library/LaunchAgents
cat > ~/Library/LaunchAgents/com.jeremie.workpal.plist << EOF
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN"
 "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>Label</key>
    <string>com.jeremie.workpal</string>
    <key>ProgramArguments</key>
    <array>
        <string>$(pwd)/WorkPal.app/Contents/MacOS/WorkPal</string>
    </array>
    <key>RunAtLoad</key>
    <true/>
    <key>KeepAlive</key>
    <false/>
</dict>
</plist>
EOF

echo "✅ Build complete!"
echo ""
echo "To launch the app:"
echo "  open WorkPal.app"
echo ""
echo "To start at login:"
echo "  launchctl load ~/Library/LaunchAgents/com.jeremie.workpal.plist"
echo ""
echo "🎯 Use Cmd+Alt+Space to toggle the palette!"
