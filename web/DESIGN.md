# Snowtop Web Design Specification (UI-Research Driven)

## Design Read
Reading this as: native macOS menu-bar utility workbench landing for Mac developers and power users, in a tactile obsidian-and-daylight editorial engineering language, dial `ENERGY 2 / RHYTHM 3 / MOTION 2`.

## UI-Research Evidence Summary (5 Inspected Sources)
1. **Raycast (`raycast.com`, measured CSS/DOM)**: `#07080a` obsidian ground, `1204px` container grid, `14px-16px` floating header radius, tactile primary keycap CTA with top inner highlight hairline, zero open delay on repeated utility triggers.
2. **cmdk (`github.com/pacocoursey/cmdk`, read in source `website/pages/index.tsx` & `index.module.scss`)**: asymmetric above-the-fold product header pairing `H1` + concise pitch on the left with direct actions and an inline `cursor: copy` CLI install pill (`40-44px` height, instant `Copy -> Check` icon swap, `scale(0.97)` `:active` feedback) right above the live interactive product stage and a 4-mode switcher.
3. **Ghostty (`github.com/ghostty-org/website`, read in source `HomeContent.tsx` & `ReleaseDownloadPage.tsx`)**: live native macOS product stage visible immediately without scrolling past marketing filler, paired with explicit `Universal Binary (Apple Silicon & Intel) · macOS 13+` technical metadata.
4. **Sonner (`github.com/emilkowalski/sonner`, read in source `src/styles.css`)**: neutral luminance ramp, restrained functional radii (`8px`, `12px`, `16px`) instead of uniform pills everywhere, `@media (hover: none) and (pointer: coarse)` touch adaptation.
5. **aiforui.dev / `emilkowalski/skills` (`emil-design-eng`, `apple-design`, `ui-cheatsheet.md`, read in source)**: `--ease-out: cubic-bezier(0.23, 1, 0.32, 1)`, `120ms` `:active` `scale(0.97)` press feedback, `160ms` popover transition with `transform-origin: top right` anchored at the menu-bar trigger, `tabular-nums` on dynamic counters, `-0.03em` display tracking, and `max-width: 60ch` body measure.

## Palette & Verified WCAG AA Contrast
Limited strictly to 2 neutral core surfaces + 1 deliberate sky-ice accent:
- **Night (`data-theme="night"`)**:
  - `--bg-ground`: `#090B0F` | `--bg-surface`: `#11151D` | `--bg-elevated`: `#171D28`
  - `--ink-primary`: `#F4F6FA` (`18.20:1` on `#090B0F`, PASS)
  - `--ink-secondary`: `#A3AEBF` (`8.78:1` on `#090B0F`, `8.15:1` on `#11151D`, PASS)
  - `--accent`: `#56C2FF` (`9.90:1` on `#090B0F`, `8.76:1` on `#151A24`, PASS)
- **Day (`data-theme="day"`)**:
  - `--bg-ground`: `#F6F7FA` | `--bg-surface`: `#FFFFFF` | `--bg-elevated`: `#EEF2F7`
  - `--ink-primary`: `#0F141E` (`17.21:1` on `#F6F7FA`, PASS)
  - `--ink-secondary`: `#465164` (`7.48:1` on `#F6F7FA`, `8.01:1` on `#FFFFFF`, PASS)
  - `--accent`: `#035E96` (`6.44:1` on `#F6F7FA`, `6.13:1` on `#E8F3FC`, PASS)

## Written One-Line Decisions (R-31)
- **Color**: Deep obsidian (`#090B0F`) and crisp daylight (`#F6F7FA`) mirror macOS Dark/Light appearances while keeping one sky-ice accent (`#56C2FF` / `#035E96`) reserved for active controls so white snow, rain, autumn leaves, and golden sand pop inside the desktop stage.
- **Layout (`RHYTHM 3`)**: Four distinct compositions (1: asymmetric 7fr/5fr hero header + immediate 1204px live macOS desktop stage; 2: interactive 4-row horizontal physics ledger; 3: widescreen cinema player with timecode chapter jumps; 4: 5fr/7fr setup split stage) avoid repetitive centered card grids.
- **Typography**: System SF Pro / Inter display at `-0.03em` tracking feels native to macOS, paired with `SF Mono` / `JetBrains Mono` strictly for real CLI commands, Bundle IDs, wind vectors, and timecodes (`tabular-nums`).
- **Spacing**: Tight `28px` gap between the compact hero header and the live macOS desktop stage keeps the interactive product above the fold on laptop screens, expanding to `72px-96px` structural whitespace between major sections (`44px-56px` on mobile).
- **Radii (`R-11`)**: Differentiated hierarchy (`6px` kbd/code tags, `10px` tactile buttons and segmented tabs, `14px` floating navbar and macOS stage bezel) avoids uniform pill-everything slop.
- **Motion (`MOTION 2`)**: Live 60fps canvas physics inside the macOS stage (with an explicit `Пауза` button and `prefers-reduced-motion` support), `120ms` `scale(0.97)` button press feedback, `160ms cubic-bezier(0.23, 1, 0.32, 1)` menu-bar popover origin transition, and `0ms` instant response on keyboard shortcuts `1`..`4`.
