#!/bin/bash
# Installs the latest free WineHQ "staging" build for macOS into ~/Applications.
set -euo pipefail

# Wine is an Intel (x86_64) program, so Apple Silicon Macs need Rosetta 2.
if ! /usr/bin/arch -x86_64 /usr/bin/true 2>/dev/null; then
  echo "Installing Rosetta 2…"
  softwareupdate --install-rosetta --agree-to-license
fi

API="https://api.github.com/repos/Gcenx/macOS_Wine_builds/releases/latest"
URL=$(curl -fsSL "$API" | grep -o 'https://[^"]*staging[^"]*\.tar\.xz' | head -1 || true)
if [ -z "$URL" ]; then echo "Couldn't find a wine-staging download in the latest release."; exit 1; fi

echo "Downloading $URL"
TMP=$(mktemp -d)
curl -fL --progress-bar "$URL" -o "$TMP/wine.tar.xz"
tar -xf "$TMP/wine.tar.xz" -C "$TMP"
SRC=$(find "$TMP" -maxdepth 1 -name 'Wine*.app' | head -1)
mkdir -p "$HOME/Applications"
DEST="$HOME/Applications/$(basename "$SRC")"
rm -rf "$DEST"
mv "$SRC" "$DEST"
xattr -dr com.apple.quarantine "$DEST" 2>/dev/null || true
echo "Installed: $DEST"
"$DEST/Contents/Resources/wine/bin/wine" --version
