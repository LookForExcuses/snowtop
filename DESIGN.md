# Snowtop Design Direction

Reading this as: macOS indie utility showcase and native menu bar app for Mac users and coding agents, in a cozy alpine craft style, dial ENERGY 2 / RHYTHM 3 / MOTION 2.

Dial: ENERGY 2 / RHYTHM 3 / MOTION 2

## Brand Identity & Motif

- **Personality**: tactile, winter-quiet, crafted like an independent Mac utility (in the spirit of Festivitas and Alcove, with its own alpine window-roof motif).
- **Identity Motif**: a snow-capped macOS window edge with a miniature cobalt snow shovel (wooden handle `#9E6B3B`, cobalt blade `#3D84E0`) planted at a slight angle into the drift.
- **App Icon**: rounded macOS squircle in deep spruce-night blue (`#0C1420` to `#162842`), showing the top corner of a warm paper window with traffic lights, a smooth snow drift along its roof, and the planted blue shovel.

## Color System (2 Core + 1 Accent, Dual Theme)

Why this palette: deep spruce-night blue and warm snow-paper echo winter light outside and warm indoor Mac windows, while the single cobalt-ice accent matches the miniature snow shovel blade.

### Night Theme (Default: Winter Evening)
- `--bg`: `#0C1420` (spruce night sky)
- `--surface`: `#132033` (elevated window card)
- `--text`: `#F4F7FB` (17.20:1 on `--bg`, 15.24:1 on `--surface`)
- `--muted`: `#A8B9CE` (9.23:1 on `--bg`, 8.19:1 on `--surface`)
- `--border`: `#263A54` (structural divider), `--control-border`: `#5E7CA1` (3.80:1 non-text contrast)
- `--accent`: `#63AEFF`, `--accent-ink`: `#08121E` (8.09:1 contrast on primary button)

### Day Theme (Frost Paper)
- `--bg`: `#F5F3EE` (warm frost paper)
- `--surface`: `#FFFFFF` (window sheet)
- `--text`: `#121C2B` (15.44:1 on `--bg`, 17.12:1 on `--surface`)
- `--muted`: `#3E5066` (7.44:1 on `--bg`, 8.25:1 on `--surface`)
- `--border`: `#D6DCE6` (structural divider), `--control-border`: `#6A7D95` (4.22:1 non-text contrast)
- `--accent`: `#1858A8`, `--accent-ink`: `#FFFFFF` (7.00:1 contrast on primary button)

## Typography

Why this typography: Charter / Iowan Old Style serif headings bring a warm Nordic storybook character distinct from generic tech sans defaults, paired with native SF Pro / system sans for crisp macOS UI legibility and SF Mono strictly for terminal install commands.

- `--font-display`: `'Charter', 'Iowan Old Style', 'Palatino', Georgia, serif`
- `--font-sans`: `-apple-system, BlinkMacSystemFont, 'SF Pro Text', 'Segoe UI', Roboto, sans-serif`
- `--font-mono`: `'SF Mono', ui-monospace, Menlo, Consolas, monospace`

## Layout, Radii, Elevation & Motion Reasons (R-31)

- **Layout & Rhythm (RHYTHM 3)**: each section uses a distinct composition tailored to its content:
  1. Hero split + interactive live macOS desktop stage where visitors drag a window and scrape real snow with the shovel.
  2. Asymmetric two-column engineering anatomy with an interactive seam-geometry inspector (menu-docked 4 pt overhang vs free-floating 10 pt drift) alongside native Popover screenshots/preview.
  3. Live GitHub Releases changelog list with filter, loading, empty, and error states.
- **Radii**: `12px` for macOS window surfaces (matching macOS window corner radius `10-12pt`), `8px` for buttons and inputs, `4px` for inline code tags. Never all-pill.
- **Shadows**: used only on the interactive macOS demo window and the native Popover preview to signify window elevation above the desktop wallpaper; page sections sit flat.
- **Motion (MOTION 2)**: live canvas snowfall inside the bounded desktop stage with a visible Pause button and automatic pause under `prefers-reduced-motion: reduce`; subtle hover/active transitions on controls.
