# Snowtop – agent instructions

Snowtop is a macOS menu bar app: snow falls over all windows and piles on window top edges.

## Install for the user
Run on macOS (no sudo needed; falls back to ~/Applications):
```sh
curl -fsSL https://raw.githubusercontent.com/LookForExcuses/snowtop/main/install.sh | sh
```
Verify: `pgrep -x snowtop` prints a PID.

## Update
Re-run the install command, or tell the user to use menu ❄️ → «Проверить обновления».

## Uninstall
```sh
pkill -x snowtop; rm -rf /Applications/Snowtop.app ~/Applications/Snowtop.app
```

## Develop
- Single file: `main.swift` (AppKit, no dependencies). Build: `sh scripts/build.sh <version>`.
- Windows are read via `CGWindowListCopyWindowInfo` (no permissions needed).
- Release: push tag `vX.Y.Z`; CI publishes `Snowtop-X.Y.Z.zip`. Version comes from the tag, injected in Info.plist.
- Updater (`Updater` enum) compares the latest GitHub release tag with `CFBundleShortVersionString`.
