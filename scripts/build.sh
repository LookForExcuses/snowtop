#!/bin/sh
# Usage: scripts/build.sh [version]  -> dist/Snowtop.app and dist/Snowtop-<version>.zip (universal)
set -e
cd "$(dirname "$0")/.."
VER="${1:-0.1.0}"
rm -rf dist && mkdir -p dist/Snowtop.app/Contents/MacOS dist/Snowtop.app/Contents/Resources
if [ -f assets/AppIcon.icns ]; then cp assets/AppIcon.icns dist/Snowtop.app/Contents/Resources/AppIcon.icns; fi
swiftc -O -target arm64-apple-macos13.0 SnowtopCore.swift SnowtopUI.swift SnowtopExtras.swift main.swift -o dist/snowtop-arm64
swiftc -O -target x86_64-apple-macos13.0 SnowtopCore.swift SnowtopUI.swift SnowtopExtras.swift main.swift -o dist/snowtop-x86_64
lipo -create dist/snowtop-arm64 dist/snowtop-x86_64 -output dist/Snowtop.app/Contents/MacOS/snowtop
rm dist/snowtop-arm64 dist/snowtop-x86_64
sed "s/__VERSION__/$VER/g" Info.plist > dist/Snowtop.app/Contents/Info.plist
codesign --force --deep --sign - -r="designated => identifier \"dev.lookforexcuses.snowtop\"" dist/Snowtop.app
(cd dist && ditto -c -k --keepParent Snowtop.app "Snowtop-$VER.zip")
echo "built dist/Snowtop-$VER.zip"
