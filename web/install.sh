#!/bin/sh
# Installs the latest Snowtop build from Snowtop CDN (with GitHub Releases fallback) into /Applications and launches it.
set -e
CDN_URL="https://snowtop-chi.vercel.app/downloads/Snowtop-1.1.0.zip"
REPO="LookForExcuses/snowtop"
[ "$(uname)" = "Darwin" ] || { echo "Snowtop is macOS only" >&2; exit 1; }
DEST="/Applications"; [ -w "$DEST" ] || { DEST="$HOME/Applications"; mkdir -p "$DEST"; }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

if ! curl -fsSL "$CDN_URL" -o "$TMP/s.zip" 2>/dev/null; then
  URL="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" | grep -o '"browser_download_url": *"[^"]*\.zip"' | head -1 | sed 's/.*"\(https[^"]*\)"/\1/')"
  [ -n "$URL" ] || { echo "No release found" >&2; exit 1; }
  curl -fsSL "$URL" -o "$TMP/s.zip"
fi

pkill -x snowtop 2>/dev/null || true
rm -rf "$DEST/Snowtop.app"
ditto -x -k "$TMP/s.zip" "$DEST"
xattr -dr com.apple.quarantine "$DEST/Snowtop.app" 2>/dev/null || true
open "$DEST/Snowtop.app"
echo "Snowtop 1.1.0 installed to $DEST/Snowtop.app. Click the snowflake icon in your menu bar to customize."
