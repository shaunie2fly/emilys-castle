# Emily's Castle

Cozy 16-bit pixel-art 2D platformer built with **Godot 4.7+ (GDScript)** at a crisp `480×270` virtual viewport. Soar on your **Magic Broom**, chain **Wonder Boy III**-inspired flying squadrons and **Sparkle Counters**, uncover cracked secret walls, battle **two multi-phase bosses**, and save **Emily's Castle** — playable via keyboard, standard gamepad, or sideways Nintendo Wii Remote.

> Released under the [MIT License](LICENSE). See [docs/DESIGN.md](docs/DESIGN.md) for architecture/design notes, [docs/AUDIO_ASSET_LIST.md](docs/AUDIO_ASSET_LIST.md) for the audio reference, [CHANGELOG.md](CHANGELOG.md) for history, and **[AGENTS.md](AGENTS.md)** for AI coding-agent onboarding.

## Feature Highlights

- **Responsive Platforming & Magic Broom Flight:** Coyote time, jump buffering, apex hang-time, squash-and-stretch, look-ahead camera, crawling & flat belly-crawls in tight tunnels, one-way platform drop-through (`Down + Space`), Wall Jump, Starlight Dash, Low Slide, Flutter Hover, and full free-roam **Magic Broom** flight.
- **Pillar 1 Combat & Power-Ups:** Rapid Star Bolts, piercing **Charged Comet Shots** (shatter cracked **Secret Walls** & vaporize enemy projectiles), **Sparkle Counter** parries during enemy wind-up telegraphs (`+25` magic + dizzy stun), `2X–99X COMBO!` star bursts with occasional heart drops, 4 **Timed Power-Ups** (`Starlight Rush`, `Triple Star Spread`, `Rainbow Bubble Shield`, `Star Magnet`), and permanent upgrades (`Golden Bonus Heart`, `Comet Wand`, `Springy Boots` double jump, `Magic Broom`).
- **Expressive Enemies & Synchronized Squadrons:**
  - *Stage 1 & 2:* **Rainbow Monsters**, **Charly & Bum-Bee** (sticky honey arc + 10s sticky puddle with wiggle/dash/broom escape), **Pollen Bee Squadrons** (*Wonder Boy III*-style sine-wave conga lines, swoop loops & figure-8 flocks), and water-leaping twins **Axle & Fif** (stinky fish + 10s `Zzz` sleep cloud) & **Rose** (petal-trailing Rose Shot).
  - *Starlight Snow Village:* **Slide Penguin**, **Gingerbread Guard**, **Frosty Snowman**, **Frosty Seal**, and **Jingle Owl Squadrons** alongside **Gift Trampolines**, slippery **Ice Zones**, **Falling Icicles**, **Fairy Light Garlands**, and **Hot Cocoa** pickups.
- **2 Multi-Phase Bosses:** **The Rainbow King** (Stage 2 finale guarding Emily's Castle gate) and the towering **Holiday Grinch** (Starlight Snow Village finale).
- **Arcade Loop & Polish:** Mid-stage **Checkpoints**, hidden breakable **Secret Walls**, **Stage Clear** tally cards, persistent best times / best stars / no-damage flags (`user://records.cfg`), Title Screen attract mode, Pause Menu stage jump & audio sliders, and a built-in Sound Test (`F8`).
- **Custom 16-Bit Audio & Art Pipeline:** Unified chunky pixel-locked enemy sprites matching Emily, 1:1 native `24×24` tilesets, animated water/aurora shaders, **72 procedurally synthesized `.wav` SFX**, and **9 `.ogg` music tracks/jingles** generated via Google Lyria 3.

## Running Locally

- **Engine:** Godot `4.7+` (Standard GDScript, `GL Compatibility` renderer)
- **Launch Game:** `godot --path .` (or open `project.godot` in Godot and press `F5`)
- **Headless Asset Import:** `godot --headless --import --path . --quit`
- **Headless Boot Check:** `godot --headless --path . --quit`

## Controls

### Keyboard
| Action | Keys |
|--------|------|
| Move Left / Right | `A` / `D` or `Left` / `Right` (double-tap to Starlight Dash) |
| Fly Up / Down (Broom) / Look Up / Crouch | `W` / `S` or `Up` / `Down` |
| Crawl & Belly-Crawl | Hold `Down` + `Left` / `Right` |
| Drop Through One-Way Platforms | `Down` + `Space` |
| Jump / Double Jump / Wall Jump / Flutter Hover | `Space` (hold in air to flutter) |
| Starlight Dash / Low Slide (while holding Down) | `C`, `K`, or `L` |
| Star Bolt / Hold Charged Comet Shot | `Z` or `J` (release once sparkles lock in) |
| Toggle Magic Broom Flight | `B` or `Shift` |
| Interact / Talk / Open / Pick Fruit / Advance | `E` |
| Title Screen Bonus Stage Shortcut | `X` (enters Starlight Snow Village) |
| Pause Menu (Resume, Stage Jump, Audio, Rumble) | `Esc` |
| Sound Test Overlay | `F8` |
| Return from Castle Preview / Victory Pose / Dev Broom | `R` / `V` / `F9` |

### Standard Gamepad
- **Move / Crawl / Fly:** `D-Pad` or `Left Stick` (deadzone `0.25`)
- **Jump / Advance Dialogue:** `A`
- **Star Bolt / Hold Charged Comet Shot:** `X` or `B`
- **Starlight Dash / Low Slide:** `L1` or `R2`
- **Toggle Magic Broom Flight:** `R1` or `Y`
- **Interact:** `A` or `D-Pad Up` (grounded inside an interactable zone)
- **Title Screen Bonus Stage Shortcut:** `X` or `Y`
- **Pause / Back (D-Pad & slider focus nav):** `Start`

### Nintendo Wii Remote (`GDWiiInput` v0.3.1, Sideways Mode)
Optional support via `WiimoteBridge` (`scripts/wiimote_bridge.gd`) — boots cleanly even without `addons/GDWiiInput/` installed:
- **Move / Aim:** Sideways D-Pad (`Up` = Left, `Down` = Right, `Right` = Up, `Left` = Crawl/Down)
- **Jump / Confirm:** `2` (`JOY_BUTTON_Y`) · **Cast / Charged Comet Shot:** `1` (`JOY_BUTTON_X`)
- **Toggle Magic Broom Flight:** `A`, `B`, or brisk shake (`> 2.4 g`, `0.6s` cooldown)
- **Interact:** `-` (`JOY_BUTTON_BACK`) · **Pause / Menu:** `+` (`JOY_BUTTON_START`)

## Stages

1. **Stage 1 — Whispering Woods** (`scenes/levels/stage_1_woods.tscn`): Old Wise Tree (`E`) Golden Bonus Heart, low crawl tunnel, 4 Moving Platforms across the stream, Rainbow Monsters, **Charly & Bum-Bee**, **Pollen Bee Squadrons**, **Axle & Fif / Rose**, hidden Secret Wall, Checkpoint, and 3 Magic Cubes.
2. **Stage 2 — Mossy Ruins & Sky Islands** (`scenes/levels/stage_2_sky_islands.tscn`): Reclaim the **Magic Broom**, soar past two-depth floating clouds, find the Secret Wall, hit the Checkpoint, shatter 3 Magic Cubes, cross the Castle Moat, and defeat **The Rainbow King** to unlock **Emily's Castle**.
3. **Castle Interior Preview** (`scenes/levels/castle_interior_preview.tscn`): Inspect or restore the **Castle Star Tree**, or press `R` / use the Pause Menu to jump between stages.
4. **Bonus Stage — Starlight Snow Village** (`scenes/levels/stage_christmas.tscn`): Custom winter `24×24` tileset, animated aurora shader, 2-depth snowfall, village cottages, **Gift Trampolines**, **Ice Zones**, **Falling Icicles**, **Hot Cocoa**, Secret Wall, Checkpoint, **5 Christmas critters**, and the 3-phase **Holiday Grinch** boss with Stage Clear tally cards.

## Project Structure

```text
.
├── AGENTS.md                  # AI coding-agent handbook (autoloads, layers, contracts, pitfalls)
├── .agents/skills/            # Specialized workflows for art pipeline & enemy authoring
├── art/                       # Normalized 4x4 sprites, 24x24 tilesets, VFX, UI theme & font
├── audio/                     # 72 synthesized .wav SFX & 9 Lyria .ogg music tracks/jingles
├── docs/                      # DESIGN.md & AUDIO_ASSET_LIST.md
├── scenes/
│   ├── entities/              # Emily, enemies, squadrons, bosses, Old Wise Tree
│   ├── items/                 # Projectiles, puddles/clouds, pickups, Magic Cubes, chests
│   ├── levels/                # Stage 1, Stage 2, Castle Interior, Starlight Snow Village
│   ├── ui/                    # Title Screen, HUD, Pause, Sound Test, Stage Clear, transitions
│   ├── vfx/                   # Combat popups & dust VFX
│   └── world/                 # Checkpoints, Secret Walls, platforms, gates, winter props
├── scripts/                   # GDScript implementations for all scenes & autoloads
└── tools/                     # Python art, tileset, SFX, music & bitmap font generators
```

## Asset & Audio Tooling (`tools/`)

- `tools/prep_art.py` — crops labeled 4×4 spritesheet charts with flood-fill transparency into normalized `1024×1024` grids and applies the retro pixel-lock pass (`RETRO_SPECS`, `--retro-all` / `--no-retro`).
- `tools/gen_tilesets.py` — generates 1:1 native `24×24` atlases (`ground_tiles_24.png`, `castle_tiles_24.png`, `winter_tiles_24.png`).
- `tools/gen_winter_props.py` — generates the winter twilight sky backdrop and `384×256` Christmas village props atlas.
- `tools/gen_sfx.py` — synthesizes all 72 procedural 16-bit PCM `.wav` SFX (`audio/sfx/`); run without `--force` to keep existing files.
- `tools/gen_music_lyria.py` — generates and post-processes the 9 `.ogg` tracks/jingles (`audio/music/`) via Google Lyria 3 (requires `GEMINI_API_KEY`).

## AI Agents & Contributors

- Start with **[AGENTS.md](AGENTS.md)** for engine config, autoloads, physics layer bitmasks, combat/debuff contracts, Godot 4.7 & attract-mode pitfalls, and verification commands.
- Use project-local skills before modifying sprites or enemies:
  - [emilys-castle-art-pipeline](.agents/skills/emilys-castle-art-pipeline/SKILL.md)
  - [emilys-castle-enemy-authoring](.agents/skills/emilys-castle-enemy-authoring/SKILL.md)
- Always run `godot --headless --import --path . --quit` followed by `godot --headless --path . --quit` after adding assets or editing scripts/scenes.

## License

Released under the [MIT License](LICENSE).
