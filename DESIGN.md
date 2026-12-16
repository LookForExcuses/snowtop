# Snowtop Design Direction (Raycast-Calibrated macOS Craft)

Reading this as: native macOS utility landing page and interactive live product simulator for Mac users and AI agents, in an obsidian specular macOS language calibrated from raycast.com, dial ENERGY 2 / RHYTHM 3 / MOTION 2.

Dial: ENERGY 2 / RHYTHM 3 / MOTION 2

## Reference Calibration & Brand Identity (R-30, R-37)

Owner-supplied reference: `https://www.raycast.com/` (measured at `1440x900`, `1204px` container).
Snowtop adapts Raycast's structural craft to its own winter desktop physics:
- **Diagonal Ice-Ray Hero Backdrop**: diagonal volumetric winter light beams (`#66C2FF` and `#C8E6FF` on `#07080A`, fading cleanly into the obsidian canvas) instead of Raycast's red beams.
- **Floating Specular Pill Navbar**: `max-width: 1204px`, `border-radius: 16px`, `backdrop-filter: blur(8px)`, `1px` top specular rim (`inset 0 1px 1px rgba(255, 255, 255, 0.15)`), tactile light keycap CTA (`#E8EAED` with `inset 0 1px 0.5px #FFFFFF`).
- **Identity Motif**: snow-drifted macOS window roof and Dock capsule with a planted miniature cobalt shovel and a berry-scarf snowman.

## Color Tokens (2 Core + 1 Ice Accent, Verified WCAG AA)

Why this palette: deep obsidian `#07080A` makes white snow drifts, diagonal frost rays, and macOS window chrome pop with physical contrast, while a clean frost-light mode (`#F6F7F9`) gives daytime readers a working toggle.

### Night Theme (Default: Obsidian Frost)
- `--bg`: `#07080A`
- `--surface`: `#111317`, `--surface-elevated`: `#181B20`
- `--text`: `#FFFFFF` (20.04:1 on `--bg`)
- `--muted`: `#A0A4AB` (8.01:1 on `--bg`, 7.43:1 on `--surface`)
- `--subtle`: `#8B9099` (6.25:1 on `--bg`)
- `--control-border`: `#626875` (3.33:1 on `--surface`, 3.17:1 on `--bg`)
- `--accent`: `#66C2FF` (10.23:1 on `--bg`), `--cta-bg`: `#E8EAED`, `--cta-ink`: `#18191B` (14.60:1)

### Day Theme ( Crisp Daylight Mac)
- `--bg`: `#F6F7F9`
- `--surface`: `#FFFFFF`, `--surface-elevated`: `#EEF1F5`
- `--text`: `#111317` (17.35:1 on `--bg`)
- `--muted`: `#4A505C` (7.55:1 on `--bg`, 8.10:1 on `--surface`)
- `--subtle`: `#555C69` (6.30:1 on `--bg`)
- `--control-border`: `#6F7785` (4.51:1 on `--surface`)
- `--accent`: `#0E5CAD` (6.66:1 on `--surface`), `--cta-bg`: `#15171C`, `--cta-ink`: `#FFFFFF` (17.93:1)

## Typography (R-06)

Why this typography: native Apple SF Pro / geometric system sans at tight display tracking (`-0.025em`, weight `600`, line-height `1.04`) matches macOS system chrome and Raycast's crisp hierarchy without external font-loading delay; monospace (`SF Mono`) is reserved strictly for requirements captions, terminal commands, and release tags.

- `--font-sans`: `-apple-system, BlinkMacSystemFont, "SF Pro Display", "SF Pro Text", "Inter", system-ui, sans-serif`
- `--font-mono`: `"SF Mono", ui-monospace, Menlo, Monaco, Consolas, monospace`

## Section Rhythm & Written Decisions (RHYTHM 3, R-31)

1. **Centered Volumetric Hero**: single focal point (`60px` headline + tactile `Download for Mac` keycap button + quiet monospace link that opens a Raycast-style CLI install modal with one-click copy).
2. **Full-Width Live macOS Simulator (`1204px` frame) + Floating 5-Mode Glass Dock**: visitors watch auto-animated transitions or click 5 Dock modes (*Window Roofs*, *Menu Bar Seam*, *Snow on Dock*, *Live Menu Popover*, *Exclusion Shield*) and interact directly with the window, shovel, snowman, and live Popover sliders/toggles right inside the simulated Mac screen.
3. **Interactive 3D Keycap Onboarding ("Install & Tune in 30 Seconds")**: asymmetric split with tactile macOS 3D keycap triggers on the left and an animated live setup preview card on the right so any user sees how to install, open the `❄` Popover, toggle the shovel/snowman/Dock snow, and exclude work apps.
4. **Live Releases & Changelog Feed**: filterable GitHub Releases feed with loading, empty, and error states.

- **Dose Caps**: `backdrop-filter` used only on 2 elements (floating navbar and the simulator's mode Dock, R-10); ambient glow used only behind the hero light rays and simulator frame (R-13); shadows reserved for floating macOS windows and tactile 3D keycaps (R-12).
