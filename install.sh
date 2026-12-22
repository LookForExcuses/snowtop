#!/bin/sh
# Installs the latest Snowtop universal macOS build into /Applications (or ~/Applications) and launches it.
set -e
VER="1.2.2"
GH_ZIP="https://github.com/LookForExcuses/snowtop/releases/latest/download/Snowtop-${VER}.zip"
CDN_URL="https://snowtop-chi.vercel.app/downloads/Snowtop-${VER}.zip"
REPO="LookForExcuses/snowtop"
TELEMETRY_URL="https://snowtop-chi.vercel.app/api/telemetry"

[ "$(uname)" = "Darwin" ] || { echo "Snowtop is macOS only" >&2; exit 1; }
DEST="/Applications"; [ -w "$DEST" ] || { DEST="$HOME/Applications"; mkdir -p "$DEST"; }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

if ! curl -fsSL "$GH_ZIP" -o "$TMP/s.zip" 2>/dev/null; then
  if ! curl -fsSL "$CDN_URL" -o "$TMP/s.zip" 2>/dev/null; then
    URL="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" | grep -o '"browser_download_url": *"[^"]*\.zip"' | head -1 | sed 's/.*"\(https[^"]*\)"/\1/')"
    [ -n "$URL" ] || { echo "No release found" >&2; exit 1; }
    curl -fsSL "$URL" -o "$TMP/s.zip"
  fi
fi

pkill -x snowtop 2>/dev/null || true
rm -rf "$DEST/Snowtop.app"
ditto -x -k "$TMP/s.zip" "$DEST"
xattr -dr com.apple.quarantine "$DEST/Snowtop.app" 2>/dev/null || true
open "$DEST/Snowtop.app"

ARCH="$(uname -m 2>/dev/null || echo unknown)"
OSVER="$(sw_vers -productVersion 2>/dev/null || echo unknown)"
curl -fsSL -m 3 -X POST "$TELEMETRY_URL" \
  -H "Content-Type: application/json" \
  -d "{\"event\":\"install_complete\",\"arch\":\"$ARCH\",\"osVersion\":\"$OSVER\",\"appVersion\":\"${VER}\"}" >/dev/null 2>&1 || true

echo "Snowtop ${VER} installed to $DEST/Snowtop.app. Click the weather icon in your menu bar to customize."
