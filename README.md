<p align="center">
  <img src="assets/readme-hero.svg" alt="Snowtop for macOS" width="100%">
</p>

<p align="center">
  <a href="https://github.com/LookForExcuses/snowtop/releases/latest"><img src="https://img.shields.io/badge/release-v1.1.0-56C2FF?style=flat-square&labelColor=0D1117" alt="Release v1.1.0"></a>
  <a href="https://snowtop-chi.vercel.app"><img src="https://img.shields.io/badge/live_demo-snowtop--chi.vercel.app-38BDF8?style=flat-square&labelColor=0D1117" alt="Live Demo"></a>
  <img src="https://img.shields.io/badge/macOS-13.0%2B-94A3B8?style=flat-square&labelColor=0D1117" alt="macOS 13+">
  <img src="https://img.shields.io/badge/arch-Apple_Silicon_%26_Intel-94A3B8?style=flat-square&labelColor=0D1117" alt="Universal Binary">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-64748B?style=flat-square&labelColor=0D1117" alt="MIT License"></a>
</p>

<p align="center">
  <b>Native macOS menu bar app that drops gentle winter snow onto every open window roof and the Dock capsule.</b><br>
  Click-through overlay · Multi-monitor · Near-zero idle CPU · Zero Accessibility or Screen Recording permissions.
</p>

---

## Install

### One-line install (Terminal & AI Agents)

```sh
curl -fsSL https://snowtop-chi.vercel.app/install.sh | sh
```

Or directly from GitHub Raw:

```sh
curl -fsSL https://raw.githubusercontent.com/LookForExcuses/snowtop/main/install.sh | sh
```

### Manual download

1. Grab `Snowtop-1.1.0.zip` from [GitHub Releases](https://github.com/LookForExcuses/snowtop/releases/latest) or the [Interactive Website](https://snowtop-chi.vercel.app).
2. Unzip and drag `Snowtop.app` into `/Applications`.
3. Snowtop is ad-hoc signed without Apple notarization. If Gatekeeper prompts on first launch, right-click `Snowtop.app` and choose **Open**, or clear quarantine once:
   ```sh
   xattr -dr com.apple.quarantine /Applications/Snowtop.app
   ```

---

## Highlights

- **Window Roof Snowdrifts**: Tracks live `CGWindowList` bounds across all displays so snow accumulates along window titlebars, moves smoothly with dragged windows, and stays strictly above macOS traffic-light buttons when docked under the menu bar (`4 pt` seam overhang).
- **macOS Dock Capsule Wrapping**: When windows are hidden (`Cmd+H`), snow wraps around the `20 pt` rounded ends of the macOS Dock and clears automatically whenever any app enters maximized or fullscreen mode.
- **Interactive Miniature Shovel & Snowman**: Drag the miniature snow shovel across any drift to plow snow into flying particles, then release to plant it upright into the drift. Place or hide the miniature snowman independently.
- **Click-Through Precision**: Every snowdrift and falling flake passes mouse events straight through to underlying apps. Only the visible silhouettes of the shovel and snowman respond to drag gestures.
- **Native SwiftUI Menu Bar Popover**: Adjust flake intensity, maximum drift height, side wind, Dock snow, shovel visibility, and snowman visibility in real time from the menu bar snowflake icon.
- **Z-Order App Exclusions & Diagnostics**: Exclude specific apps by selecting from running apps or `/Applications`. Foreground excluded windows cleanly mask snow and figures, while an in-app bug reporter collects window diagnostics and copies a screenshot to the clipboard for GitHub Issues.
- **Built-in Updater**: Checks GitHub Releases once per day and updates `/Applications/Snowtop.app` in place.

---

## Preview

| Live Popover & Window Roof Drifts | Wrapped macOS Dock Snow & 30s Setup |
| :---: | :---: |
| <img src="assets/screenshot-popover.png" alt="Snowtop menu bar popover and window drift" width="540"> | <img src="assets/screenshot-dock.png" alt="Snowtop wrapped Dock snow capsule" width="540"> |

Try the interactive playground in your browser at **[snowtop-chi.vercel.app](https://snowtop-chi.vercel.app)**.

---

## Build & Test from Source

Snowtop compiles directly with the Xcode Command Line Tools (`swiftc`, AppKit, SwiftUI) with zero external package dependencies.

```sh
# Build universal binary (.app + release .zip)
sh scripts/build.sh 1.1.0

# Run core physics, Dock wrapping, and z-order exclusion unit tests
swiftc SnowtopCore.swift tests/run_tests.swift -o /tmp/snowtop_tests && /tmp/snowtop_tests
```

## Release Flow

Push a semantic version tag `vX.Y.Z` to trigger the GitHub Actions universal release workflow:

```sh
git tag v1.1.1 && git push origin v1.1.1
```

## For AI Coding Agents

Machine-readable installation, build, and troubleshooting instructions are documented in [AGENTS.md](AGENTS.md) and [llms.txt](llms.txt).

## Author & Links

Built by **Oleg Gaponov** ([@LookForExcuses](https://github.com/LookForExcuses))
- Telegram: [t.me/aidevsecopsbot](https://t.me/aidevsecopsbot)
- X (Twitter): [@ViceBuilder](https://x.com/ViceBuilder)
- YouTube: [SYNAPSE // AI & Web3](https://www.youtube.com/@SynapseAIBlog)

## License

[MIT](LICENSE)
