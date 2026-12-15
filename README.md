# ❄️ Snowtop

Falling snow for macOS that settles on the top edge of every app window and slowly builds up into drifts.
A menu bar app, click-through, multi-monitor, ~0% CPU idle.

## Install

**One line (recommended, also for AI agents):**

```sh
curl -fsSL https://raw.githubusercontent.com/LookForExcuses/snowtop/main/install.sh | sh
```

**Manual:** download `Snowtop-<version>.zip` from [Releases](https://github.com/LookForExcuses/snowtop/releases/latest), unzip, move `Snowtop.app` to `/Applications`.
The app is ad-hoc signed, not notarized. If macOS blocks it: right-click → Open, or run
`xattr -dr com.apple.quarantine /Applications/Snowtop.app`.

Requires macOS 13+. Apple Silicon and Intel.

## Use

Menu bar icon ❄️:
- **Лопата** – a small shovel on screen: drag it anywhere, scrape snow off a window, release it near snow to stick it in
- **Стереть снег** – clear all drifts
- **Настройки и исключения…** – exclude specific apps so snow never settles on their windows (pick from currently open apps or `/Applications`)
- **Отправить баг-репорт…** – report an app compatibility issue with auto-collected window & AX element diagnostics + screenshot copied to clipboard for GitHub Issues (`⌘V`)
- **Запускать при входе** – launch at login
- **Проверить обновления** – update in place

Updates are also checked automatically once a day against GitHub Releases. Re-running `install.sh` also updates.

## Snow on tabs, toolbars and buttons

Grant Snowtop access in System Settings → Privacy & Security → Accessibility (menu ❄️ → «Привязка к вкладкам и панелям»).
Snowtop then reads each app's UI tree and lets snow settle on the top edges of tabs, address bars and buttons in any app, with no per-app setup. Without access it only uses window top edges.
The access survives updates because the app is signed with a stable designated requirement.

## Build from source

```sh
sh scripts/build.sh 0.1.0   # -> dist/Snowtop.app + dist/Snowtop-0.1.0.zip (universal)
```

## Release

Push a tag `vX.Y.Z`; the GitHub Action builds and publishes the zip. The in-app updater picks up the newest release.

```sh
git tag v0.1.1 && git push origin v0.1.1
```

## For agents

See [AGENTS.md](AGENTS.md) and [llms.txt](llms.txt).

## License

MIT
