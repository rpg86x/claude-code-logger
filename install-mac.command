#!/bin/bash
set -eu
cd "$(dirname "$0")"
export PATH="$PATH:/opt/homebrew/bin:/usr/local/bin"
if ! node -e 'process.exit(Number(process.versions.node.split(".")[0]) < 18 ? 1 : 0)' 2>/dev/null; then
    echo "Install Node.js 18 or newer from https://nodejs.org and try again."
    exit 1
fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
app="$work/Claude Code Logger.app"
dest="$HOME/Applications/Claude Code Logger.app"
res="$app/Contents/Resources"
mkdir -p "$res" "$app/Contents/MacOS"
cp server.js demo.js i18n.js index.html LICENSE "$res/"
printf '%s' "$(command -v node)" > "$res/node-path"
swiftc -module-cache-path "$work/modules" -O macos/main.swift -o "$app/Contents/MacOS/ClaudeCodeLogger"
sips -s format icns claude-code-logger.ico --out "$res/Logger.icns" >/dev/null
cat > "$app/Contents/Info.plist" <<'PLIST'
<?xml version="1.0" encoding="UTF-8"?>
<plist version="1.0"><dict>
<key>CFBundleExecutable</key><string>ClaudeCodeLogger</string>
<key>CFBundleIdentifier</key><string>io.github.rpg86x.ClaudeCodeLogger</string>
<key>CFBundleName</key><string>Claude Code Logger</string>
<key>CFBundleIconFile</key><string>Logger</string>
<key>CFBundlePackageType</key><string>APPL</string>
<key>CFBundleVersion</key><string>1</string>
<key>LSUIElement</key><true/>
</dict></plist>
PLIST
codesign --force --sign - "$app"
mkdir -p "$HOME/Applications"
ditto "$app" "$dest"
codesign --verify "$dest"
echo "Installed $dest"
