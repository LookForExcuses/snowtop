<p align="center">
  <img src="assets/readme-hero.svg" alt="Snowtop for macOS" width="100%">
</p>

<p align="center">
  <a href="https://github.com/LookForExcuses/snowtop/releases/latest"><img src="https://img.shields.io/badge/release-v1.4.0-56C2FF?style=flat-square&labelColor=0D1117" alt="Release v1.4.0"></a>
  <a href="https://github.com/LookForExcuses/snowtop/releases"><img src="https://img.shields.io/github/downloads/LookForExcuses/snowtop/total?style=flat-square&label=downloads&color=34D399&labelColor=0D1117" alt="GitHub Downloads"></a>
  <a href="https://snowtop-chi.vercel.app"><img src="https://img.shields.io/badge/website-snowtop--chi.vercel.app-38BDF8?style=flat-square&labelColor=0D1117" alt="Website"></a>
  <img src="https://img.shields.io/badge/macOS-13.0%2B-94A3B8?style=flat-square&labelColor=0D1117" alt="macOS 13+">
  <img src="https://img.shields.io/badge/arch-Apple_Silicon_%26_Intel-94A3B8?style=flat-square&labelColor=0D1117" alt="Universal Binary">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-MIT-64748B?style=flat-square&labelColor=0D1117" alt="MIT License"></a>
</p>

<p align="center">
  <a href="https://t.me/aidevsecopsbot"><img src="https://img.shields.io/badge/Telegram-@aidevsecopsbot-26A5E4?style=flat-square&logo=telegram&logoColor=white&labelColor=0D1117" alt="Telegram"></a>
  <a href="https://x.com/ViceBuilder"><img src="https://img.shields.io/badge/X_(Twitter)-@ViceBuilder-F8FAFC?style=flat-square&logo=x&logoColor=white&labelColor=0D1117" alt="X @ViceBuilder"></a>
  <a href="https://www.youtube.com/@SynapseAIBlog"><img src="https://img.shields.io/badge/YouTube-SYNAPSE_%2F%2F_AI_%26_Web3-FF0000?style=flat-square&logo=youtube&logoColor=white&labelColor=0D1117" alt="YouTube SYNAPSE"></a>
  <a href="https://www.youtube.com/@achtoesli-days"><img src="https://img.shields.io/badge/YouTube-%D0%A7%D1%82%D0%BE_%D0%95%D1%81%D0%BB%D0%B8%3F-FF0000?style=flat-square&logo=youtube&logoColor=white&labelColor=0D1117" alt="YouTube Что Если?"></a>
  <a href="https://www.instagram.com/synapsai_dev/"><img src="https://img.shields.io/badge/Instagram-@synapsai__dev-E4405F?style=flat-square&logo=instagram&logoColor=white&labelColor=0D1117" alt="Instagram"></a>
</p>

<p align="center">
  <b>Native macOS menu bar utility that brings four live weather seasons onto every open window roof and the Dock capsule.</b><br>
  Winter snow · Rain puddles &amp; ripples · Autumn maple leaves · Desert sand dunes · Click-through overlay · Zero permissions.
</p>

---

## Author & Official Channels / Автор проекта

Built and maintained by **Oleg Gaponov** ([@LookForExcuses](https://github.com/LookForExcuses)): AI systems, engineering automation, local LLMs, and macOS developer tools.

| Платформа / Platform | Ссылка / Link | Описание |
| :--- | :--- | :--- |
| **Telegram** | [**t.me/aidevsecopsbot**](https://t.me/aidevsecopsbot) | Основной канал, ИИ-агенты, разборы систем и связь с автором |
| **X (Twitter)** | [**x.com/ViceBuilder**](https://x.com/ViceBuilder) | Build in public, релизы, AI &amp; Web3 инженерия |
| **YouTube (SYNAPSE)** | [**youtube.com/@SynapseAIBlog**](https://www.youtube.com/@SynapseAIBlog) | Канал `SYNAPSE // AI & Web3`: архитектура ИИ и практика |
| **YouTube (Что Если?)** | [**youtube.com/@achtoesli-days**](https://www.youtube.com/@achtoesli-days) | Авторский научно-популярный канал `Что Если?` |
| **Instagram** | [**instagram.com/synapsai_dev**](https://www.instagram.com/synapsai_dev/) | Короткие ролики, эксперименты и бэкстейдж разработки |
| **GitHub** | [**github.com/LookForExcuses**](https://github.com/LookForExcuses) | Открытые проекты, утилиты для macOS и агентные пайплайны |

---

## Install

### Way 1: One-line install in 5 seconds (no Gatekeeper dialogs, Terminal & AI Agents)

```sh
curl -fsSL https://snowtop-chi.vercel.app/install.sh | bash
```

Or directly from GitHub Raw:

```sh
curl -fsSL https://raw.githubusercontent.com/LookForExcuses/snowtop/main/install.sh | bash
```

### Way 2: Manual `.zip` download (macOS Sequoia & Tahoe Gatekeeper guide)

1. Download `Snowtop-1.4.0.zip` from the [Official Website](https://snowtop-chi.vercel.app) or [GitHub Releases](https://github.com/LookForExcuses/snowtop/releases/latest).
   - **SHA-256 (`Snowtop-1.4.0.zip`)**: `7ff215eee48b5cb4a3f713fe093e3b23ce19d1b16887e181590c9744b1336145`
2. Unzip and drag `Snowtop.app` into `/Applications` so it stays installed after reboot and enables Launch at Login automatically (if launched from `~/Downloads` or `AppTranslocation`, Snowtop also offers a 1-click move to `/Applications`).
3. In **macOS 15 Sequoia / macOS 26 Tahoe**, Apple removed the old right-click Open shortcut for non-notarized browser downloads:
   - When macOS shows *"“Snowtop” Not Opened"* (*«Файл „Snowtop“ не был открыт»*), click **Done** (*«Готово»*, do not click *Move to Trash*).
   - Open **System Settings → Privacy & Security** (*Системные настройки → Конфиденциальность и безопасность*), scroll down, and click **Open Anyway** (*«Открыть в любом случае»*).
   - Or clear the browser quarantine attribute and launch in one command:
     ```sh
     xattr -dr com.apple.quarantine /Applications/Snowtop.app && open /Applications/Snowtop.app
     ```

---

## Four Live Seasons & Features

- **4 Weather Engines + Wind Tilt (`-2.4` to `+2.4` & Live Gusts) + Volumetric 3D Shaded Drifts & Bokeh Parallax**:
  - **Winter (`Зима`)**: Sculpted 3D gradient snowdrifts with twinkling sparkles along window roofs and rounded Dock ends, paired with a draggable 3D **Snowman** and **Cobalt Snow Shovel**.
  - **Rain (`Дождь`)**: Slanted rain streaks reactive to wind angle, glossy translucent puddles with expanding surface ripples, a customizable **Miniature Umbrella** that physically deflects falling drops, and a **Rubber Squeegee**.
  - **Autumn (`Осень`)**: 2.5D tumbling maple leaves in five warm hues settling onto window edges beside a breathing **Hedgehog** and **Wooden Fan Rake**.
  - **Desert (`Пустыня`)**: Wind-sculpted golden sand barchans, a **Blooming Saguaro Cactus**, an **Archaeologist Brush**, and a rolling, hopping **Tumbleweed** (`перекати-поле`).
- **Interactive Desktop Pet (`DesktopPet`) & Wardrobe (`Одежда` + `Вид питомца`)**: Choose from **4 pet species** (*Котёнок, Корги, Пингвин, Лисёнок*) and **6 cat breeds** (*Чёрный, Рыжий, Снежный, Трёхцветный, Сиамский, Смокинг*), dress up mascots in **6 outfits** (*Свитер, Шуба, Худи, Смокинг, Жилет*), and dance to live **Spotify / Apple Music** playback.
- **Live Weather Sync, Cursor Sweep & Meeting Auto-Pause**: Optional real-time local weather sync via Open-Meteo (`Погода за окном`), cursor-swipe scattering across window piles without blocking clicks, subtle frost glow & rain rainbow (`Иней/Радуга`), and automatic pause during fullscreen Zoom, Keynote, OBS, Teams, or Webex sessions.
- **Pop-up Customizer & Viral Share Card (`Стиль и шапки`)**: Click the Snowman or double-click the Pet to mix **12 hats**, **6 faces**, **6 scarves/decor**, **6 outfits**, **4 snowman bodies**, and **4 umbrella skins**, or copy a PNG postcard + `snowtop://pet?...` link with **`Отправить другу!`**.
- **Autonomous Dock Cleaner, Snowball Builder & Live Events**: A seasonal cleaner bot (yellow snowplow, rubber duck, leaf tractor, sand buggy) clears excess piles automatically; press **`Option + Click`** (`Option + Shift + Click` for a 2-ball snowman pair) to throw bouncing snowballs; enjoy periodic Santa sleigh flybys, playful mini-Yeti, elves, and paper boats, plus optional gentle synthesized sound effects (`AVAudioEngine`).
- **macOS Dock Capsule Wrapping & Click-Through Precision**: Every drift, puddle, leaf, and falling particle passes mouse clicks straight through (`ignoresMouseEvents = true`), while one-click App Exclusions shield work windows cleanly.

---

## Preview

| Native SwiftUI Popover, Rain & Wind Control | Multi-Window macOS Desktop & Vector Dock |
| :---: | :---: |
| <img src="assets/screenshot-popover.png" alt="Snowtop v1.2 native SwiftUI popover and rain puddles" width="540"> | <img src="assets/screenshot-dock.png" alt="Snowtop multi-window VS Code, Telegram and macOS Dock" width="540"> |

Watch the 24-second Cinetic launch film and test all 4 seasons live in your browser at **[snowtop-chi.vercel.app](https://snowtop-chi.vercel.app)**.

---

## Build & Test from Source

Snowtop compiles directly with Xcode Command Line Tools (`swiftc`, AppKit, SwiftUI) with zero external Swift dependencies.

```sh
# Build universal binary (dist/Snowtop.app + dist/Snowtop-1.4.0.zip)
sh scripts/build.sh 1.4.0

# Run core physics, wind vector, umbrella collision, Dock wrapping, customization, and telemetry unit tests
swiftc -parse-as-library SnowtopCore.swift tests/run_tests.swift -o /tmp/snowtop_tests && /tmp/snowtop_tests && rm -f /tmp/snowtop_tests
```

## For AI Coding Agents

Machine-readable installation, build, and troubleshooting instructions are documented in [AGENTS.md](AGENTS.md) and [llms.txt](llms.txt).

## License

[MIT](LICENSE) © [Oleg Gaponov (@LookForExcuses)](https://github.com/LookForExcuses)
