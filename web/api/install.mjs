import { metric, waitUntil } from '@vercel/functions';
import {
  CDN_FALLBACK_ZIP,
  detectCountry,
  GITHUB_LATEST_ZIP,
  GITHUB_REPO,
  LATEST_VERSION,
  recordEvent,
} from './_telemetry.mjs';

const INSTALL_SCRIPT = `#!/bin/sh
# Installs the latest Snowtop universal macOS build into /Applications and launches it.
set -e
GH_ZIP="${GITHUB_LATEST_ZIP}"
CDN_URL="${CDN_FALLBACK_ZIP}"
REPO="${GITHUB_REPO}"
TELEMETRY_URL="https://snowtop-chi.vercel.app/api/telemetry"

[ "$(uname)" = "Darwin" ] || { echo "Snowtop is macOS only" >&2; exit 1; }
DEST="/Applications"; [ -w "$DEST" ] || { DEST="$HOME/Applications"; mkdir -p "$DEST"; }
TMP="$(mktemp -d)"; trap 'rm -rf "$TMP"' EXIT

if ! curl -fsSL "$GH_ZIP" -o "$TMP/s.zip" 2>/dev/null; then
  if ! curl -fsSL "$CDN_URL" -o "$TMP/s.zip" 2>/dev/null; then
    URL="$(curl -fsSL "https://api.github.com/repos/$REPO/releases/latest" | grep -o '"browser_download_url": *"[^"]*\\.zip"' | head -1 | sed 's/.*"\(https[^"]*\)"/\\1/')"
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
curl -fsSL -m 3 -X POST "$TELEMETRY_URL" \\
  -H "Content-Type: application/json" \\
  -d "{\\"event\\":\\"install_complete\\",\\"arch\\":\\"$ARCH\\",\\"osVersion\\":\\"$OSVER\\",\\"appVersion\\":\\"${LATEST_VERSION}\\"}" >/dev/null 2>&1 || true

echo "Snowtop ${LATEST_VERSION} installed to $DEST/Snowtop.app. Click the weather icon in your menu bar to customize."
`;

export async function GET(request) {
  const country = detectCountry(request);
  try {
    metric('snowtop.install_script_fetch', 1, { outcome: 'success' });
    waitUntil(
      recordEvent('install_fetch', [country], {
        country,
        ua: (request.headers.get('user-agent') || '').slice(0, 140),
      }).catch((err) => {
        console.error('install_fetch telemetry failed:', err);
      })
    );
  } catch (err) {
    console.error('install handler telemetry error:', err);
  }

  return new Response(INSTALL_SCRIPT, {
    status: 200,
    headers: {
      'Content-Type': 'text/plain; charset=utf-8',
      'Cache-Control': 'no-store',
    },
  });
}
