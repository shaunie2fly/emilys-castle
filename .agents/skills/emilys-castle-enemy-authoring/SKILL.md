---
name: emilys-castle-enemy-authoring
description: >-
  Use this skill when creating, modifying, placing, or verifying enemies, enemy projectiles,
  status debuffs, enemy SFX, or level encounters in Emily's Castle (Godot 4.7 GDScript).
---

# Emily's Castle Enemy Authoring

## 1. Physics Layers (`project.godot`)
- `1` = `world` · `2` = `player` · `4` = `enemies` · `8` = `projectiles` · `16` = `interactables`.
- Ground enemy (`CharacterBody2D`): `collision_layer = 4`, `collision_mask = 1`.
- Flyer / water-leaper (`CharacterBody2D`): `collision_layer = 4`, `collision_mask = 0`.
- Enemy `Hurtbox` (`Area2D`): `collision_layer = 0`, `collision_mask = 2`.
- Enemy projectile (`Area2D`): `collision_layer = 8`, `collision_mask = 3` (world + player).
- Ground puddle / sleep cloud (`Area2D`): `collision_layer = 0`, `collision_mask = 2`.

## 2. Combat Contract
- Group `"enemies"` while targetable (remove while submerged/defeated so bolts and attract-mode AI ignore it).
- Implement all four entry points:
  - `take_hit_info(hit_info: Dictionary) -> String`
  - `take_hit(hit_or_dmg: Variant = 1, from_x: float = 0.0) -> String` (accept both `Dictionary` and `(int, float)`)
  - `take_damage(amount: int = 1) -> void`
  - `apply_bubble_bounce(from_x: float) -> void`
- Set `is_counterable = true` during attack wind-ups: hitting grants `+25` magic (`GameState.add_magic(25.0)`), `"COUNTER!"` popup, `sparkle_counter` SFX, dizzy stun (or bonus drop on counter kill).
- Default facing is **RIGHT** (`sprite.flip_h = direction < 0`). Use `SpriteHelper.build_sprite_frames(...)` for 4×4 sheets.

## 3. Godot 4.7 & Attract-Mode Pitfalls
- **Never declare `var gravity` on `Area2D` subclasses** — it shadows `Area2D.gravity` and fails to parse. Use `fall_gravity`.
- **Never call `node.create_tween()` before `call_deferred("add_child", node)` enters the tree** — connect `node.tree_entered.connect(func() -> void: ..., CONNECT_ONE_SHOT)` first.
- **Guard `hurtbox.get_overlapping_bodies()` with `if hurtbox.monitoring:`** — avoids `Can't find overlapping bodies when monitoring is off.` on deferred state transitions.
- **Title Screen attract mode (`GameState.is_demo_mode = true`)** instances `stage_1_woods.tscn` inside `TitleScreen/DemoHolder`:
  - Parent spawned projectiles, puddles, clouds, splashes, stars, and popups to `get_parent()` (the stage node), not `get_tree().current_scene`.
  - Return `false` in Emily status debuffs (e.g., `apply_sticky_honey`, `apply_sleepy`) when `demo_mode` is true.
  - For `GoldenStar` drops, set `star.global_position` **before** `add_child`, then call `star.call_deferred("launch", vel)` **after**.

## 4. Enemy SFX (`tools/gen_sfx.py` & `scripts/audio_manager.gd`)
1. Add C Major / F Lydian recipes in [tools/gen_sfx.py](../../../tools/gen_sfx.py) targeting `audio/sfx/enemies/<id>.wav`.
2. Run `python3 tools/gen_sfx.py` **without `--force`** (preserves existing `.wav` files).
3. Register new IDs under `"Enemies"` in `SFX_GROUPS` in [scripts/audio_manager.gd](../../../scripts/audio_manager.gd).

## 5. Level Coordinates
- Ground `TileSet`: `tile_size = Vector2i(24, 22)` with `GroundTiles.position = Vector2(0, -4)` → top floor surface is `y = tile_y * 22 - 4` (`tile_y=10` → `y=216`, `tile_y=8` → `y=172`). Subtract half the enemy's collider height for spawn `y`.
- Animated water foam (`pixel_water.gdshader`, `offset_top = 232.0`) sits at `water_surface_y = 234.0` (`StreamWater` in Stage 1: `x = 1246..1322`; `MoatWater` in Stage 2: `x = 3048..3172`).

## 6. Headless Verification & Launch
1. Import new PNG/WAV files: `godot --headless --import --path . --quit`
2. Boot check (Title Screen + attract mode): `godot --headless --path . --quit`
3. Smoke test script in scratch (`--headless --script <path>`): explicitly type `var n: Node = (load("res://...") as PackedScene).instantiate()`, verify `AudioManager.get_sfx_stream(...) != null`, stage placements, debuffs, Sparkle Counter, and projectile/VFX spawns. Always call `quit(0)` after cleanup.
4. Launch for playtesting: `godot --path .`
