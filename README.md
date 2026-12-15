# Kikai Jugeki 2 — Machine Gunfire: Seoul Protocol

A **2D top-down robot ranged-shooter / stealth game** set in a Korean world, built with **Flutter** for **Windows desktop and Android**. You play a rogue robot unit fighting through 50 Korean maps, outfitting yourself in the Workshop, levelling up 8 character stats, and completing 530 timed quests — solo, in endless waves, or in 4-player co-op over LAN or the internet.

> Korean title flavour: *Jugeki* (주격 / 銃撃) — "gunfire". Subtitle: **MACHINE GUNFIRE — SEOUL PROTOCOL**.
> All gore is robot gore: enemies leak **fuel/oil and sparks**, never blood. All music and sound effects are **synthesized at runtime in code** — there are no audio asset files.

---

## Table of contents

- [Overview](#overview)
- [Gameplay & content](#gameplay--content)
- [Modes & screens](#modes--screens)
- [Controls](#controls)
- [Tech stack & architecture](#tech-stack--architecture)
- [Project structure](#project-structure)
- [Prerequisites](#prerequisites)
- [Setup & running](#setup--running)
- [Building release versions](#building-release-versions)
- [Multiplayer](#multiplayer)
- [Save data](#save-data)
- [Commands cheat sheet](#commands-cheat-sheet)
- [Known issues & TODOs](#known-issues--todos)
- [Git & .gitignore](#git--gitignore)
- [Troubleshooting](#troubleshooting)
- [License](#license)

---

## Overview

Kikai Jugeki 2 is a single-codebase Flutter game. The simulation (`lib/game/sim.dart`) is a custom, engine-free top-down sim: tile levels generated from a seed, patrolling robots with vision cones and hearing, stealth takedowns when crouched behind an enemy, 40 scripted kill animations, traps that also threaten the player, pickups (ammo / repair / credits / throwables / XP chips), and boss robots.

The whole visual identity is locked to **four colours** (`lib/core/palette.dart`): every other tone is a blend of these.

| Colour | Hex | Role |
|---|---|---|
| Black | `#000000` | background, shadows |
| Lime | `#32CD32` | player / friendly / primary |
| Gold | `#FFD700` | text, rewards, accents |
| Maroon | `#800000` | danger, enemies, errors |

UI chrome uses a *dancheong* (단청, traditional Korean temple-painting) striped bar motif (`DancheongBar` in `lib/ui/kj_ui.dart`), and content names are drawn from Korean history, folklore, geography and mythology — Hwarang, Gwanggaeto, Dokkaebi, Gumiho, Baekdu, Hallasan, the Hanok village, the DMZ, Dokdo, and so on.

---

## Gameplay & content

All numbers below are taken from the data files in `lib/data/` — most content is generated procedurally from small archetype tables, so the counts are exact.

### Campaign — 50 maps, 2,345 stages

- 50 named maps across Korea (Seoul ×6, Busan ×5, Jeju ×3, Incheon/Daegu/ Baekdu ×2 …, ending at *The Mother Foundry*). Each map is plotted on a peninsula outline in the campaign map screen.
- Stage count cycles **20 / 45 / 50 / 75** (`kStageCycle` in `lib/data/maps.dart`) → 50 maps × cycle = **2,345 stages** total. Every stage is a unique seeded layout (rooms, corridors, crates, patrols, traps, pickups).
- Maps unlock sequentially: clear a map's stages to unlock the next. Stages award 1–3 stars, kept in the save.
- 4 difficulties, picked per mission:

  | Difficulty | Enemy HP | Enemy DMG | Vision | Count | Reward |
  |---|---|---|---|---|---|
  | Rookie | ×0.7 | ×0.7 | ×0.85 | ×0.8 | ×0.8 |
  | Veteran | ×1.0 | ×1.0 | ×1.0 | ×1.0 | ×1.0 |
  | Elite | ×1.4 | ×1.3 | ×1.15 | ×1.2 | ×1.5 |
  | Nightmare | ×1.9 | ×1.7 | ×1.3 | ×1.4 | ×2.2 |

### Enemies — 8 robot types

`lib/data/enemies.dart`: Gunin Rifle Bot, Geondal SMG Bot, Gyeongchal Pistol Bot, Jeogyeok Sniper Bot, Jungmu Gatling Bot, Jinap Shotgun Bot (6 pellets), plus two bosses — **Daejang Commander** and **Gwanggaeto Warlord Mech**. Each has its own HP, speed, vision range/FOV, damage, fire rate, bullet speed/spread, range and size.

### Stealth & kill animations — 40

- Crouch (Shift/C, or the touch CROUCH button) to move quietly and stay out of vision; melee an unaware enemy from behind for a **stealth takedown**.
- 40 kill animations (`lib/data/anims.dart`): stealth 10 plain + 10 brutal fatalities, detected/open 10 plain + 10 brutal. Brutal kills (50% chance per kill) trigger slow-motion, a zoom, and heavy fuel/oil effects. Underneath are 20 robot death styles collapsing, decapitating, exploding or being dismantled.

### Traps — 30

`lib/data/traps_data.dart`: 15 archetypes × 2 variants — spikes, lasers/tripwires, mines, flame jets, electric floors, gas vents, saws, turrets, crushers, oil slicks, magnets, alarms, bear traps, EMP/stun pulses and conveyors. They hurt enemies *and* you, can chain-kill for trap quests, and alarms raise enemy alertness.

### Gear — 200 items (`lib/data/gear.dart`)

5 kinds × 40 items (archetypes × tiers), bought with credits, level-gated, one equipped per kind (starters pre-owned: ids 0/40/80/120/160):

| Kind | Items | Structure |
|---|---|---|
| Gadgets | 40 | 10 archetypes × 4 tiers |
| Melee weapons | 40 | 8 archetypes × 5 tiers |
| Ranged weapons | 40 | 10 archetypes × 4 tiers (dmg, RoF, spread, mag, pierce, pellets, explosive…) |
| Throwables | 40 | 8 archetypes × 5 tiers |
| Abilities | 40 | 10 archetypes × 4 tiers (dash, cloak, heal, damage boost, lure…) |

### Workshop — 20 tabs × 600 items = 12,000 generated upgrades

`lib/data/workshop.dart` generates 600 items per tab (5 rarities: Common → Legendary), one equippable item per tab. Tabs: Chassis Frames, Armor Plating, Optical Heads, Barrel Mods, Magazine Cells, Power Cores, Servo Joints, Camo Paints, Decal Sets, Exhaust Trails, Cooling Systems, Firmware Chips, Ammo Alloys, Grips and Stocks, Regen Cells, Sensor Arrays, Noise Dampeners, Victory Banners, Kill-Cam Effects, Aura Emitters. Bonuses stack onto stats such as Max HP, damage, accuracy, cooldown reduction, stealth, XP/credit gain and regeneration.

### Character — level 1–100, 8 stats

`lib/core/save.dart`: start with 600 credits, 3 stat points. Each level-up grants +3 points; XP needed per level is `60 × level^1.55 + 40`. Stats (max 50 points each): Vitality (+8 HP/pt), Armor (+1.2% DR/pt), Power (+4% damage/pt), Agility (+1.5% speed/pt), Precision (tighter spread, +0.5% crit/pt), Stealth (harder to spot/hear), Tech (−1.5% cooldowns/pt), Capacity (+3% ammo/pt). The Character screen also previews/colours your robot.

### Quests — 530

`lib/data/quests.dart`: **30 daily + 100 weekly + 300 monthly + 100 yearly**, tracking kills, stealth kills, brutal fatalities, trap kills and more, paying out credits + XP. Progress is keyed to the current period and expired entries are cleaned up on launch.

### Audio — 100% synthesized

`lib/core/audio.dart` is a small software synth (22.05 kHz) that generates every SFX and 9 looping music tracks (`menu`, `map`, `play0`–`play3`, `endless`, `boss`, `result`) as WAV at runtime. Music/SFX volumes are separate settings sliders.

---

## Modes & screens

Title screen buttons (`lib/screens/title_screen.dart`):

| Screen | File | Purpose |
|---|---|---|
| **Campaign** | `campaign_screen.dart` | Peninsula map select → stage select → difficulty → mission |
| **Endless Survival** | `game_screen.dart` (mode 1) | Wave survival; best wave is saved (`bestWave`) |
| **Co-op Multiplayer** | `multiplayer_screen.dart` | LAN host/scan/join or online room (see below) |
| **Workshop** | `workshop_screen.dart` | Buy/equip the 200 gear items and 12,000 workshop upgrades |
| **Character** | `character_screen.dart` | Spend stat points, view robot + level |
| **Quests** | `quests_screen.dart` | Daily/weekly/monthly/yearly quest board |
| **Settings** | in `title_screen.dart` | Player name, music/SFX volume, online relay URL |
| **Quit** | — | Exits on desktop |

In-game: HUD (HP/ammo/credits/objectives), pause menu (Esc/P, or the pause button), result overlay with rewards/stars, disconnect overlay in co-op.

---

## Controls

### Windows (keyboard + mouse)

| Action | Input |
|---|---|
| Move | WASD or arrow keys |
| Aim | Mouse |
| Fire | Left mouse button (hold) |
| Melee / stealth takedown | Right mouse button, **E**, or Space |
| Reload | R |
| Crouch (stealth; hold or toggle) | Hold Shift, toggle C |
| Ability | Q |
| Gadget | F |
| Throwable | G |
| Pause / menu | Esc or P |

### Android (touch — landscape enforced)

Dual virtual sticks plus on-screen buttons (`lib/screens/game_screen.dart`):

- **Left stick** — move
- **Right stick** — aim; push past ~35% deflection to fire
- Buttons: **RELOAD**, **CROUCH** (toggle), **MELEE**, **SKILL**, **GADGET**, **THROW**

Desktop-only inputs are automatically disabled when `Platform.isAndroid || Platform.isIOS`.

---

## Tech stack & architecture

| Layer | Choice |
|---|---|
| Language / framework | Dart / Flutter (Material 3 dark theme, but almost all rendering is custom `CustomPainter` canvas) |
| Platforms | Windows desktop, Android (folders present in-tree) |
| Dependencies (`pubspec.yaml`) | `audioplayers` ^6.1.0 (synth playback), `shared_preferences` ^2.3.2 (save), `web_socket_channel` ^3.0.1 (online co-op) |
| Dev dependencies | `flutter_lints` ^4.0.0, `flutter_launcher_icons` ^0.14.1, `flutter_test` |
| SDK constraints | `pubspec.yaml`: Dart `^3.4.0`; `pubspec.lock` was resolved with Dart ≥3.13 / Flutter ≥3.44 — use a current stable Flutter |
| Networking | Raw sockets (`dart:io`) for LAN, WebSockets for online relay |
| Rendering | No game engine/images: robots, levels and effects are drawn in code (`painter.dart`, `robot_paint.dart`) |
| App icon | `assets/app_icon.png` (1024×1024) → generated icons via `flutter_launcher_icons` |

**Architecture notes**

- `lib/main.dart` — loads the save, cleans expired quests, runs the app, then starts the synth audio after the first frame so the window opens instantly.
- `lib/game/sim.dart` (~1,950 lines) — the authoritative simulation: player/enemy AI, vision & hearing, bullets, stealth, traps, pickups, kill animations, objectives/win-lose. In co-op, the **host runs the sim**; clients send input and receive snapshots (`lib/net/net.dart`).
- `lib/game/level.dart` — seeded procedural level generation (rooms/corridors/crates; tiles 0=floor, 1=wall, 2=crate).
- `lib/core/save.dart` — single `Save.I` singleton persisting one JSON blob (key `kj_save_v1`) in SharedPreferences.
- `server/relay_server.dart` — standalone Dart online relay (no Flutter, no packages).

---

## Project structure

```
kikai_jugeki2/
├── lib/
│   ├── main.dart                 # entry point, app shell
│   ├── core/
│   │   ├── palette.dart          # KJ: the locked 4-colour palette + theme
│   │   ├── save.dart             # Save.I: progression, stats, settings (SharedPreferences)
│   │   └── audio.dart            # runtime synth: SFX + 9 music loops
│   ├── data/
│   │   ├── maps.dart             # 50 maps / stage cycle / peninsula outline
│   │   ├── enemies.dart          # 8 enemy defs + 4 difficulties
│   │   ├── gear.dart             # 200 gear items (5 kinds × 40)
│   │   ├── workshop.dart         # 20 tabs × 600 upgrade items
│   │   ├── traps_data.dart       # 30 traps (15 archetypes × 2)
│   │   ├── anims.dart            # 40 kill animations / 20 death styles
│   │   └── quests.dart           # 530 quests (30/100/300/100)
│   ├── game/
│   │   ├── sim.dart              # core simulation (largest file)
│   │   ├── sim_types.dart        # GameConfig, entities, loadouts
│   │   ├── level.dart            # seeded level generation
│   │   ├── painter.dart          # world rendering
│   │   └── robot_paint.dart      # procedural robot drawing
│   ├── net/
│   │   └── net.dart              # LAN TCP/UDP + WebSocket host/client
│   ├── screens/
│   │   ├── title_screen.dart     # main menu + settings
│   │   ├── campaign_screen.dart  # map/stage/difficulty select
│   │   ├── game_screen.dart      # input, HUD, touch controls, pause/result
│   │   ├── multiplayer_screen.dart
│   │   ├── workshop_screen.dart
│   │   ├── character_screen.dart
│   │   └── quests_screen.dart
│   └── ui/kj_ui.dart             # shared widgets (KButton, panels, dancheong bar)
├── server/
│   └── relay_server.dart         # online co-op relay: dart run server/relay_server.dart 8080
├── android/                      # Android runner (generated by flutter create)
├── windows/                      # Windows runner (generated by flutter create)
├── assets/
│   └── app_icon.png              # canonical 1024×1024 icon source
├── test/
│   └── widget_test.dart          # ⚠ still the Flutter counter template — see Known issues
├── pubspec.yaml / pubspec.lock
├── analysis_options.yaml
├── .metadata                      # Flutter project metadata — VERSION CONTROLLED, do not edit
└── README.md
```

---

## Prerequisites

1. **Flutter stable** with Windows desktop and Android toolchains enabled:
   `flutter config --enable-windows-desktop` and `flutter doctor`
   (the code uses `PopScope.onPopInvokedWithResult`, so Flutter ≥ 3.22; `pubspec.lock` was generated with Flutter ≥ 3.44 / Dart ≥ 3.13 — a current stable is recommended).
2. **Android only:** Android SDK (via Android Studio or `flutter doctor --android-licenses`).
3. **Online co-op only:** a machine players can reach over the network to run the relay.

No assets need downloading: icons are in-tree (`assets/app_icon.png`), audio is synthesized, and level/item content is generated in code.

## Setup & running

The `android/` and `windows/` runner folders **are included in this repo**, so no platform scaffolding is needed. (If you ever delete them, regenerate with `flutter create --platforms=windows,android .` — it preserves `lib/` and `pubspec.yaml`.)

```powershell
# 1. from the project folder (the one containing pubspec.yaml)
flutter pub get

# 2. optional: analyse + refresh app icons
flutter analyze
dart run flutter_launcher_icons   # reads assets/app_icon.png -> Android + Windows icons

# 3. run
flutter run -d windows
flutter run -d <android-device-or-emulator-id>   # list with: flutter devices
```

> The stray `app_icon.png` at the repo root is an identical duplicate of `assets/app_icon.png` and is git-ignored; edit the one in `assets/` and re-run the icon command above.

### Android release permissions (one-time)

`flutter create` only adds `INTERNET` to debug/profile manifests. For **release** builds with multiplayer, add to `android/app/src/main/AndroidManifest.xml`:

```xml
<uses-permission android:name="android.permission.INTERNET"/>
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE"/>
```

## Building release versions

```powershell
flutter build apk        # release APK  -> build/app/outputs/flutter-apk/
flutter build appbundle  # Play Store AAB -> build/app/outputs/bundle/release/
flutter build windows    # Windows release -> build/windows/...
```

Before publishing Android builds, also fix the placeholders in `android/app/build.gradle.kts`: `applicationId`/`namespace` are still `com.example.kikai_jugeki2`, and the release build is signed with the **debug** key (`signingConfig = signingConfigs.getByName("debug")`). Create a keystore, point `android/key.properties` at it (git-ignored — never commit it), and change the application id.

For Windows, the runner icon comes from `flutter_launcher_icons` (`windows.icon_size: 256`); the app is landscape-locked on Android via the manifest.

---

## Multiplayer

Up to **4 players** (host + 3). The host machine runs the simulation; clients send input and receive snapshots. Each player uses their own level/gear.

### LAN co-op (no server needed)

1. One player: **Co-op Multiplayer → Host LAN Game** and picks map/difficulty.
2. Others on the same network: **Scan for Games** (UDP broadcast discovery) or **Join by IP**.
3. Ports: **TCP 48750** (game), **UDP 48751** (discovery) — allow both through your firewall.

### Online co-op (via relay)

1. On any reachable machine (VPS, home PC with port-forwarding, …):

   ```powershell
   dart run server/relay_server.dart 8080
   ```

   The relay is a single dependency-free Dart file (`server/relay_server.dart`); opening `http://<host>:8080` in a browser returns a health-check page.
2. In game: **Co-op Multiplayer → Online**, set the relay URL (`ws://your-host:8080`, saved in Settings, default `ws://127.0.0.1:8080`), host creates a room and shares its **4-letter code**; friends join with that code.
3. Relay errors surface in-game: *room exists*, *room full* (max 3 clients + host), *room not found*.

---

## Save data

- One JSON blob under SharedPreferences key **`kj_save_v1`** (`lib/core/save.dart`): credits (start 600), XP/level/points, 8 stats, equipped + owned workshop/gear items, cleared stages + stars per map, endless best wave, quest progress/claims, player name, relay URL, music/SFX volumes.
- Uninstalling the app (Android) or deleting the app's SharedPreferences (Windows) resets progress. There is no cloud save or export.

---

## Commands cheat sheet

| Command | What it does |
|---|---|
| `flutter pub get` | Fetch/refresh packages (regenerates plugin registrants) |
| `flutter analyze` | Static analysis (`analysis_options.yaml` excludes `build/`, `windows/`, `android/`) |
| `flutter run -d windows` | Run on Windows desktop |
| `flutter run -d <device>` | Run on a connected Android device/emulator |
| `flutter devices` | List available run targets |
| `dart run flutter_launcher_icons` | Regenerate Android/Windows icons from `assets/app_icon.png` |
| `flutter build apk` / `flutter build appbundle` | Android release builds |
| `flutter build windows` | Windows release build |
| `dart run server/relay_server.dart 8080` | Start the online co-op relay on port 8080 |
| `flutter clean` | Delete `build/` + `.dart_tool/` (full rebuild) |
| `flutter test` | ⚠ Currently fails — see Known issues |

---

## Known issues & TODOs

- ⚠ **`test/widget_test.dart` is the unmodified Flutter counter template** — it pumps a `MyApp` widget that does not exist (the app widget is `KikaiApp`) and asserts counter behaviour the game doesn't have. `flutter test` will fail until it is rewritten as a game smoke test or removed.
- ⚠ **Android publishing placeholders:** `applicationId = "com.example.kikai_jugeki2"` and debug signing in `android/app/build.gradle.kts` (see [Building release versions](#building-release-versions)); main `AndroidManifest.xml` lacks the release `INTERNET` permission.
- The project was authored without a guaranteed compile/run pass in its original sandbox — run `flutter analyze` / `flutter run` first and fix any small typos the analyzer reports.
- No `LICENSE` file yet (see below).

## Git & .gitignore

`.gitignore` (repo root) excludes everything unnecessary, including: `build/` and `**/build/`, `.dart_tool/`, `.pub-cache/`, `.flutter-plugins-dependencies`, `coverage/`, `app.*.symbols`/`app.*.map.json`, Gradle/Kotlin caches (`**/.gradle/`, `**/.kotlin/`, `.cxx/`), generated `GeneratedPluginRegistrant.java`, Windows runner `ephemeral/` + build outputs, IDE folders (`.idea/`, `*.iml`, `.vscode/`), OS clutter (`.DS_Store`, `Thumbs.db`, `*.swp`), logs (`*.log`), and secrets/local config (`**/local.properties`, `android/key.properties`, `**/*.keystore`, `**/*.jks`, `.env*`). Nested `android/.gitignore` and `windows/.gitignore` (from `flutter create`) still apply inside those folders.

**Commit** `pubspec.lock`, `.metadata`, `lib/`, `server/`, `test/`, `assets/app_icon.png`, the `android/`/`windows/` runners (minus ignored files), `analysis_options.yaml` and this README. **Never commit** keystores, `key.properties`, or `android/local.properties` (it contains your machine's SDK paths).

This folder is not yet a git repository. To start one:

```powershell
git init
git add .
git status   # confirm build/, .dart_tool/, .idea/, *.iml, local.properties are NOT staged
git commit -m "Kikai Jugeki 2: initial commit"
```

If build junk was already tracked in some other repo, untrack it once with `git rm -r --cached build .dart_tool android/.gradle .idea`.

## Troubleshooting

| Symptom | Fix |
|---|---|
| `flutter pub get` / build fails on SDK version | Update to a current stable Flutter (`flutter upgrade`); code needs Flutter ≥ 3.22 (`PopScope.onPopInvokedWithResult`) |
| LAN scan finds no games | Same network/VPN? Allow TCP 48750 + UDP 48751 through the firewall on the host; try Join by IP |
| Online: *room not found / full / exists* | Check the relay URL/port in Settings, that the relay is running, and that the code matches the host's room |
| Release APK can't join multiplayer | Add `INTERNET` + `ACCESS_NETWORK_STATE` to the main manifest (see setup notes) |
| Old icon after changing `assets/app_icon.png` | Re-run `dart run flutter_launcher_icons`, then a full rebuild (`flutter clean`) |
| Analyzer errors in `android/`/`windows/` | Generated folders are excluded in `analysis_options.yaml`; run `flutter pub get` to regenerate plugin files |
| Stale build glitches | `flutter clean` then `flutter pub get` |

## License

No license file is currently included — all rights reserved by the author unless/until a `LICENSE` is added. Add one (e.g. MIT or GPL-3.0) before public distribution.
