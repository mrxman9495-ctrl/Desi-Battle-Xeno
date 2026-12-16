# DESI BATTLE 🇧🇩

**Developer brand: XENO** — Offline 3D battle royale prototype built with **Godot 4.x (GDScript)**.
1 human player + 19 AI bots, third-person shooter, Bangladesh village map.

> Honest scope: this is a **playable prototype**, not a finished commercial game.
> All characters, map and UI are original primitive/procedural assets built from code —
> no copyrighted Free Fire (or any other) assets are used. Online multiplayer is **not**
> included yet (planned Phase 7).

## What works now

- **3D Lobby**: character on a podium in the village, drag to rotate, idle animation,
  emote button, character select (**RAFI / NILA / TANVIR**), outfit colour change,
  editable player name, level/XP/rank, coins & diamonds, Shop / Missions / Inventory /
  Settings panels (**Low/Medium/High graphics** — resolution scale + shadows + glow/MSAA — and **camera sensitivity** 0.6–1.8x).
- **Match (20 players)**: you + 19 named AI bots that roam, move to the safe zone,
  shoot you, and fight each other. Kill feed, alive counter, victory (BOOYAH) /
  defeat screens with coin rewards, Play Again / Lobby.
- **Bangladesh village map (bigger, 150×150 m)**: 20 varied houses (half enterable
  with door gaps + furniture), school landmark, 2 watchtowers, brick walls, crate
  stacks, sandbag cover, paddy fields, river + bridge, pond, dense bamboo/trees,
  market stalls, haystacks, extra dirt roads, boundary fence. Procedural sky + fog.
- **Waiting lobby + plane drop**: PLAY puts you and all 19 bots on a floating
  spawn island (free movement, 10 s countdown, SKIP button), then a procedural
  plane flies across the village — camera follows the plane, tap **JUMP 🪂**
  (or wait for auto-jump) to exit, then parachute-glide down steering with
  movement keys/joystick. Bots exit the plane at staggered times and parachute
  to their own spots; nobody shoots while dropping.
- **Combat**: TPS camera, aim zoom (per-weapon), **5 weapons** — Desi Rifle,
  Gram Shotgun, Para SMG, Nodi Pistol, Haor Sniper (high damage, deep scope zoom) —
  reload, weapon switch (1–5/Q), tracers, hitmarker, **hit-direction indicator**,
  kill banner + particle kill effect, health + armor, **sprint with stamina**.
- **Desi Wall** (F / WALL button): deployable glowing bamboo cover panel, like a
  gloo wall but original. **Grenades** (G / GRENADE button): thrown with arc/bounce,
  AoE explosion that damages bots (and you, if careless).
- **Bot AI**: per-bot skill level (accuracy/damage/fire-rate), combat strafing,
  reaction movement when hit, zone awareness, bot-vs-bot fights.
- **Sound**: fully synthesized SFX (no audio files) — gunshots, sniper, hit/kill,
  explosion, footsteps, pickup, wall deploy; bot shots get louder as they get closer.
- **Loot**: Medkit, Armor, Ammo, random Weapon, Grenades, Desi Walls
  (36 per match, labelled, spin/bob).
- **Safe zone**: blue shrinking cylinder + minimap circle, outside-zone damage,
  bots also take zone damage and run inside.
- **Mobile UI**: left virtual joystick, right-side drag camera, FIRE / AIM / JUMP /
  CROUCH / RELOAD / WEAPON / WALL / GRENADE / SPRINT buttons, minimap with player/bot/zone dots.
- **Desktop controls**: WASD/arrows move, Shift run, Space jump, C crouch,
  hold Right Mouse = aim + look, Left Mouse = fire, R reload, 1–5/Q weapon,
  F Desi Wall, G grenade, Esc lobby.
- **Graphics upgrade**: procedural noise textures (grass/paddy/dirt roads), animated
  shiny water (river + pond + lily pads), richer sky/sun/fog, filmic tonemap +
  glow + colour adjustment, per-object colour variation, house detail (frames,
  glassy windows, porch, foundation, roof ridge), layered tree canopies and
  bamboo tufts, crop rows in the paddy fields.
- **Characters (original, Free Fire-inspired style)**: human proportions with
  rounded capsule limbs, layered jacket + tee + backpack, sneakers, face/eyes/
  brows; **RAFI** = spiky hair + backwards cap, **NILA** = long hair + ponytail +
  headband, **TANVIR** = hood + face mask. Detailed per-weapon gun models
  (barrel, stock, magazine, sights, sniper scope/bipod) that change on switch.
- **Smooth controls**: input acceleration/deceleration smoothing, camera target
  smoothing with sensitivity setting, dynamic floating joystick with deadzone +
  rescaled output, hold-to-fire with recoil kick, slight aim assist toward bots
  near the crosshair, sprint FOV kick, subtle head-bob and landing dip.
- **Performance**: GL Compatibility renderer, low-poly primitives, 60 FPS cap,
  Medium quality by default (88% resolution scale, soft shadows). Low = 72% scale,
  shadows/glow off for Galaxy A07-class phones; High = full res + MSAA. 60 FPS target.

## Project structure

```
desi-battle/
├── project.godot
├── export_presets.cfg          # Android export preset (com.xeno.desibattle)
├── scenes/main.tscn            # entry scene (everything else built from code)
├── scripts/
│   ├── main.gd                 # lobby + village + bots + combat + HUD
│   ├── minimap.gd
│   └── joystick.gd
├── assets/characters|maps|weapons|ui|animations/   # reserved for future art
├── addons/
├── tests/sim_test.gd           # headless smoke test
└── .github/workflows/android.yml
```

Scenes are generated largely from code on purpose: zero broken scene references,
and the whole game can be reviewed/changed in `scripts/main.gd`.

## Run on PC

1. Install **Godot 4.3+** (standard, not .NET) from https://godotengine.org/download
2. Open Godot → Import → select this folder's `project.godot`
3. Press **F5** (Play).

Headless test (no editor):
```bash
godot --headless --import --path .
godot --headless --path . -s tests/sim_test.gd   # prints SIM_TEST_OK
```

## Build Android APK

### Option A — GitHub Actions (recommended, no local Android SDK)
1. Push this repo to GitHub (branch `main`).
2. The **Build Android APK** workflow runs automatically (or Actions tab → Run workflow).
3. Download the `desi-battle-apk` artifact — install `desi-battle.apk` on the phone
   (allow "install from unknown sources" if asked).
   The workflow debug-signs the APK; for Play Store you need your own release keystore
   and `--export-release` (see Godot docs: *Exporting for Android*).

### Option B — Local export
1. Install JDK 17 + Android SDK (platform 34, build-tools 34, NDK 23.2) and Godot export templates.
2. Godot → Editor Settings → Export → Android: set SDK path + debug keystore.
3. Project → Export → Android → Export Project → `builds/desi-battle.apk`.

## Roadmap (not done yet)

- Phase 6 polish: real character models/animations, recorded sounds/music, lobby background import,
  profile picture picker, persistent save (coins/XP), graphics quality scaling.
- Phase 7: online multiplayer architecture (server-authoritative, needs hosting + accounts).

## License

Original code/assets by XENO for this project. Godot Engine is MIT-licensed.
