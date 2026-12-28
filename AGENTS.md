# AGENTS.md — Emily's Castle

Machine-readable guide for AI coding agents working in this repository.

## Runtime & Rendering
- **Engine:** Godot `4.7+` (Standard GDScript, `GL Compatibility` renderer)
- **Virtual Viewport:** `480×270` (`1440×810` window override, `canvas_items` stretch)
- **Pixel Settings:** nearest-neighbor default texture filter (`default_texture_filter=0`), `snap_2d_transforms_to_pixel=true`
- **Main Scene:** `res://scenes/ui/title_screen.tscn`
- **Theme / Font:** `res://art/ui/emilys_castle_theme.tres`, `res://art/ui/NotoSans-Bold.ttf`

## Autoloads (`project.godot`)
| Autoload | Script / Scene | Key APIs / Responsibilities |
|----------|---------------|-----------------------------|
| `GameState` | `res://scripts/game_state.gd` | `start_stage(stage_num, required_cubes)`, `reset_level_state()`, `reset_new_game()`, `register_enemy_defeat(world_pos, parent, base_stars)`, `record_stage_clear(stage_key, stars, elapsed_sec)`, `trigger_hitstop(duration)`, `rumble(weak, strong, duration)`, `is_interact_just_pressed(player)`, `TimedPowerup` (`STARLIGHT_RUSH`, `TRIPLE_SPREAD`, `BUBBLE_SHIELD`, `STAR_MAGNET`), persistent `user://records.cfg` & `user://controller_settings.cfg` |
| `AudioManager` | `res://scripts/audio_manager.gd` | `play_sfx(...)`, `play_music(...)`, `SFX_GROUPS` registry (72 `.wav` SFX), 9 `.ogg` music tracks & jingles |
| `SceneTransition` | `res://scenes/ui/scene_transition.tscn` | Screen fade transitions between Title Screen, stages, and Castle Interior |
| `WiimoteBridge` | `res://scripts/wiimote_bridge.gd` | Optional `GDWiiInput` v0.3.1 sideways Wii Remote adapter (`is_wiimote_connected()`, `pulse_rumble(duration)`); boots cleanly without `addons/GDWiiInput/` |

## Physics Layers & Groups
Bitmask values from `project.godot`:
- `1` (layer 1): `world`
- `2` (layer 2): `player`
- `4` (layer 3): `enemies`
- `8` (layer 4): `projectiles`
- `16` (layer 5): `interactables`

Typical masks:
- Ground enemy (`CharacterBody2D`): `collision_layer = 4`, `collision_mask = 1`
- Flyer / water-leaper (`CharacterBody2D`): `collision_layer = 4`, `collision_mask = 0`
- Enemy `Hurtbox` (`Area2D`): `collision_layer = 0`, `collision_mask = 2`
- Enemy projectile (`Area2D`): `collision_layer = 8`, `collision_mask = 3` (world + player)
- Ground puddle / sleep cloud (`Area2D`): `collision_layer = 0`, `collision_mask = 2`

Core groups: `"player"`, `"enemies"` (remove while submerged/defeated so bolts and attract-mode AI ignore it), `"enemy_projectiles"` (vaporized by Charged Comet Shot).

## Gameplay & Combat Contracts
- **Enemy entry points** (implement all 4 on every enemy/boss):
  - `take_hit_info(hit_info: Dictionary) -> String`
  - `take_hit(hit_or_dmg: Variant = 1, from_x: float = 0.0) -> String`
  - `take_damage(amount: int = 1) -> void`
  - `apply_bubble_bounce(from_x: float) -> void`
- **Sparkle Counter:** set `is_counterable = true` during attack wind-up telegraphs. Hitting during that window grants `+25` magic, `"COUNTER!"` popup, `sparkle_counter` SFX, and dizzy stun (or bonus drop on counter kill).
- **Facing & Sheets:** default facing is **RIGHT** (`sprite.flip_h = direction < 0`). Use `SpriteHelper.build_sprite_frames(...)` for 4×4 normalized sheets.
- **Emily debuffs:** `apply_sticky_honey(duration)` and `apply_sleepy(duration)` on `scripts/emily.gd` — both return `false` when `GameState.is_demo_mode` is true, shielded, invulnerable, or dashing.
- **Stage coordinates:** Ground `TileSet` uses `tile_size = Vector2i(24, 22)` with `GroundTiles.position = Vector2(0, -4)` → top floor surface is `y = tile_y * 22 - 4`. Animated water foam sits at `water_surface_y = 234.0` (Stage 1 `StreamWater`: `x = 1246..1322`; Stage 2 `MoatWater`: `x = 3048..3172`).
- **Combo & Records:** `COMBO_WINDOW = 3.5s` (`2X..99X COMBO!`, bonus star drops at `>= 3` and `>= 5`). Stage clears persist `best_time`, `best_stars`, and `no_damage_cleared` to `user://records.cfg`.

## Godot 4.7 & Attract-Mode Pitfalls
- **Never declare `var gravity` on `Area2D` subclasses** — shadows `Area2D.gravity` and fails to parse; use `fall_gravity`.
- **Never call `node.create_tween()` before `call_deferred("add_child", node)` enters the tree** — wait for `tree_entered` (`CONNECT_ONE_SHOT`).
- **Guard `hurtbox.get_overlapping_bodies()` with `if hurtbox.monitoring:`** on deferred state transitions.
- **Check `body is TileMapLayer`** before accessing `.collision_layer` (only `CollisionObject2D` has it).
- **Attract mode (`GameState.is_demo_mode = true`)** instances `stage_1_woods.tscn` under `TitleScreen/DemoHolder`:
  - Parent spawned projectiles, puddles, clouds, stars, and popups to `get_parent()`, **not** `get_tree().current_scene`.
  - Set `star.global_position` **before** `add_child`, then `star.call_deferred("launch", vel)` **after**.
- **Strict GDScript typing:** explicitly type `var n: Node = (load("res://...") as PackedScene).instantiate()` and cast `KinematicCollision2D.get_collider()` (`as Node`).

## Asset & Audio Tooling
- `tools/prep_art.py` — labeled 4×4 chart crop, outer-border flood-fill transparency, normalization (`1024×1024`), VFX strip extraction, and unified retro pixel-lock (`RETRO_SPECS`, `--retro-all` / `--no-retro`).
- `tools/gen_tilesets.py` — 1:1 native `24×24` atlases (`ground_tiles_24.png`, `castle_tiles_24.png`, `winter_tiles_24.png`).
- `tools/gen_winter_props.py` — winter twilight sky backdrop and Christmas village props atlas.
- `tools/gen_sfx.py` — 72 procedural 16-bit PCM `.wav` SFX (`audio/sfx/`). **Run without `--force`** to preserve existing `.wav` files; register new IDs in `SFX_GROUPS` inside `scripts/audio_manager.gd`.
- `tools/gen_music_lyria.py` — 9 `.ogg` music tracks/jingles via Google Lyria 3 (requires `GEMINI_API_KEY`).

## Project Skills (`.agents/skills/`)
Read before touching sprites or enemies:
- [emilys-castle-art-pipeline](.agents/skills/emilys-castle-art-pipeline/SKILL.md) — cropping, cleaning, retro pixel-locking, and importing 4×4 spritesheets.
- [emilys-castle-enemy-authoring](.agents/skills/emilys-castle-enemy-authoring/SKILL.md) — physics layers, combat contracts, SFX registration, stage coordinates, and smoke tests.

## Verification Commands
```bash
# 1. Import new PNG/WAV/OGG assets (required before load() sees them)
godot --headless --import --path . --quit

# 2. Boot check (Title Screen + attract mode, must exit 0 with no script/loader errors)
godot --headless --path . --quit

# 3. Playable launch
godot --path .
```

## Public-Repo Hygiene
- Never commit personal paths, private emails, Google Drive folder IDs, or API keys/tokens (`.env`, `export_presets.cfg`, and `raw_art/` are gitignored).
- Deeper references: [docs/DESIGN.md](docs/DESIGN.md), [docs/AUDIO_ASSET_LIST.md](docs/AUDIO_ASSET_LIST.md), [CHANGELOG.md](CHANGELOG.md).
