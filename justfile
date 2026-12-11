# WorkPal Justfile
# Usage: just <recipe>

# Default recipe - show help
default:
    @just --list

# Development build (debug)
dev:
    @echo "🔨 Building WorkPal (debug)..."
    swift build
    @echo "✅ Dev build ready in .build/debug/"

# Release build - creates WorkPal.app bundle
build:
    @echo "🚀 Building WorkPal release..."
    ./build-app.sh

# Run the dev build
run:
    swift run

# Run tests
test:
    swift test

# Clean build artifacts
clean:
    rm -rf .build WorkPal.app
    @echo "🧹 Cleaned build artifacts"

# Open the app (if built)
open:
    open WorkPal.app

# Install LaunchAgent for auto-start at login
install:
    mkdir -p ~/Library/LaunchAgents
    cp plists/com.jeremie.workpal.plist ~/Library/LaunchAgents/
    launchctl load ~/Library/LaunchAgents/com.jeremie.workpal.plist
    @echo "✅ LaunchAgent installed - WorkPal will start at login"

# Uninstall LaunchAgent
uninstall:
    launchctl unload ~/Library/LaunchAgents/com.jeremie.workpal.plist 2>/dev/null || true
    rm -f ~/Library/LaunchAgents/com.jeremie.workpal.plist
    @echo "🗑️ LaunchAgent removed"

# Publish the filtered public copy to GitHub (one-way, Gitea → GitHub). Add --force after a .showcase/ change.
publish-github *args:
    python3 ~/code/dotfiles/scripts/showcase/publish.py . --push {{args}}
