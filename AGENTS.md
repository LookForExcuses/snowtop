# Snowtop: AI Agent Instructions

Snowtop (`v1.4.0`) is a native macOS menu bar app (`macOS 13+`, Universal Binary `arm64` + `x86_64`) that renders four live weather seasons (Winter snowdrifts, Rain puddles & ripples, Autumn maple leaves, Desert sand barchans), 4 interactive desktop pet species (Kitten, Corgi, Penguin, Fox), mascot wardrobe outfits, Spotify/Apple Music dance sync, Open-Meteo live weather sync, cursor-swipe snow scattering, meeting auto-pause, autonomous dock cleaner, and live weather events on top edges of open windows and the macOS Dock capsule without intercepting mouse clicks or requiring Screen Recording / Accessibility permissions.

## Install for the user
Run on macOS (no sudo needed; falls back to `~/Applications` if `/Applications` is not writable):
```sh
curl -fsSL https://snowtop-chi.vercel.app/install.sh | bash
```
Verify running process: `pgrep -x snowtop` prints a PID.

## Update
Re-run the install command above, or click the weather icon in the macOS menu bar -> «Обновления».

## Uninstall
```sh
pkill -x snowtop; rm -rf /Applications/Snowtop.app ~/Applications/Snowtop.app
```

## Develop & Test
- Core sources: `SnowtopCore.swift` (physics, themes, wind & gusts, Dock wrapping, z-order occlusion, anonymous telemetry), `SnowtopUI.swift` (native SwiftUI menu bar popover), `main.swift` (AppKit overlay windows & figurines).
- Build universal `.app` + `.zip`: `sh scripts/build.sh <version>`
- Run unit tests: `swift SnowtopCore.swift tests/run_tests.swift`

## Author & Official Links
- **Author**: Oleg Gaponov ([@LookForExcuses](https://github.com/LookForExcuses))
- **Website**: https://snowtop-chi.vercel.app
- **Telegram**: https://t.me/aidevsecopsbot
- **X (Twitter)**: https://x.com/ViceBuilder
- **YouTube (SYNAPSE // AI & Web3)**: https://www.youtube.com/@SynapseAIBlog
- **YouTube (Что Если?)**: https://www.youtube.com/@achtoesli-days
- **Instagram**: https://www.instagram.com/synapsai_dev/
