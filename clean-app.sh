#!/bin/bash
set -e

echo "🧹 Cleaning WorkPal..."

# 1. Remove .app bundle
echo "📁 Removing app bundle..."
rm -rf WorkPal.app

# 2. Unload and remove LaunchAgent
echo "🔧 Removing LaunchAgent..."
launchctl unload ~/Library/LaunchAgents/com.jeremie.workpal.plist 2>/dev/null || true
rm -f ~/Library/LaunchAgents/com.jeremie.workpal.plist

# 3. Kill running WorkPal process
echo "⚡ Killing running WorkPal process..."
pkill -f "WorkPal" 2>/dev/null || true

echo "✅ Clean complete!"
