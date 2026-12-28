# Emily's Castle — Audio Asset & Bus Reference

## Audio Buses (`res://default_bus_layout.tres`)
- **Master**: Output bus with `AudioEffectLimiter` (`ceiling_db = -1.0`) to prevent overlap clipping.
- **Music → Master**: Stage BGM (dual-deck crossfader, `-5.0 dB` dialogue ducking / `-28.0 dB` jingle ducking) and one-shot jingles.
- **SFX → Master**: 16-voice pooled gameplay sound effects + managed loops (`AudioManager` supports both imported assets and runtime `.ogg`/`.wav` file-load fallback).
- **UI → Master**: 4-voice UI & dialogue sounds (remains active while paused).

## Music Tracks (`res://audio/music/`)
All 7 tracks were generated via `python3 tools/gen_music_lyria.py` (Google Lyria 3, 44.1 kHz stereo `.ogg`), or you can drop custom `.ogg` / `.wav` replacements with these exact IDs:

| Track ID | Path | Trigger |
|---|---|---|
| `title_theme` | `res://audio/music/title_theme.ogg` | Title screen (future/drop-in ready) |
| `whispering_woods` | `res://audio/music/whispering_woods.ogg` | `stage_1_woods.gd` `_ready()` |
| `sky_islands` | `res://audio/music/sky_islands.ogg` | `stage_2_sky_islands.gd` `_ready()` |
| `castle_hall` | `res://audio/music/castle_hall.ogg` | `castle_interior_preview.gd` `_ready()` |
| `jingle_discovery` | `res://audio/music/jingle_discovery.ogg` | `magic_broom_pickup.gd`, `hud.gd` 3/3 Star Cube unlock |
| `jingle_victory` | `res://audio/music/jingle_victory.ogg` | `stage_exit_gate.gd`, `emilys_castle_gate.gd`, `castle_star_tree.gd` |
| `jingle_defeat` | `res://audio/music/jingle_defeat.ogg` | `emily.gd` defeat / respawn |

To hot-reload newly dropped files during play, open Sound Test (`F8`) and click **Reload** (or call `AudioManager.reload_streams()`).

## Procedural 16-Bit SFX (`res://audio/sfx/`)
Generated via `python3 tools/gen_sfx.py` (`46` total 44.1 kHz, 16-bit PCM WAV recipes). Custom `.wav` / `.ogg` replacements placed at the same paths take priority unless `--force` is passed.

### Player (`res://audio/sfx/player/`)
- `step_1`, `step_2`, `step_3`: Running footstep cycle (`emily.gd`)
- `crawl_step_1`, `crawl_step_2`: Hands-and-knees crawl rustle (`emily.gd`)
- `belly_slide`: Flat belly crawl fabric swish (`emily.gd`)
- `jump`, `land`, `skid`: Jump takeoff, velocity-scaled landing, turn skid (`emily.gd`)
- `broom_mount`, `broom_dismount`, `broom_hover_loop`: Broom transitions & pitch-modulated hover loop (`emily.gd`, `magic_broom_pickup.gd`)
- `emily_hurt`, `golden_shield_pop`: Damage taken / Golden Bonus Heart pop (`emily.gd`)

### Combat (`res://audio/sfx/combat/`)
- `wand_tap`: Normal Star Bolt cast (`emily.gd`)
- `wand_charge_loop`: Hold-to-charge swirling crystal hum, pitch `0.85 → 1.35` (`emily.gd`)
- `wand_charge_ready`: Full-charge lock-in chime (`emily.gd`)
- `wand_comet_release`: Charged Comet Shot launch (`emily.gd`)
- `bolt_impact`: Star projectile wall/enemy impact (`star_projectile.gd`)
- `sparkle_counter`: Lunge parry reward flourish (`rainbow_monster.gd`)
- `guard_block`, `guard_break`: Guard shield deflect & Charged shatter (`rainbow_monster.gd`)
- `monster_telegraph`, `monster_hit`, `monster_poof`: Lunge windup chirp, stagger bonk, rainbow defeat pop (`rainbow_monster.gd`)

### World & Star Cubes (`res://audio/sfx/world/`)
- `bush_rustle`, `fruit_heal`: Magic Fruit Bush shake & healing bite (`fruit_bush.gd`, `magic_fruit.gd`)
- `star_touch`: World Collectible Golden Star touch (`golden_star.gd`)
- `star_hud_land`: C-Major pentatonic HUD counter landing ding (`hud.gd`)
- `cube_crack_1`, `cube_crack_2`, `cube_overcharge`, `cube_shatter`: Magic Cube crack stages & burst (`magic_cube.gd`)
- `cube_star_release`, `cube_star_fly`, `cube_star_dock`, `cube_all_unlocked`: Freed Cube Star ceremony & 3/3 unlock fanfare (`flying_hud_star.gd`, `hud.gd`)
- `chest_open`, `gate_open`: Treasure Chest opening & Castle Gate unlock (`treasure_chest.gd`, `emilys_castle_gate.gd`)
- `platform_activate`, `platform_arrive`: Moving platform activation chime & proximity settle click (`moving_platform.gd`)

### UI (`res://audio/sfx/ui/`)
- `dialogue_blip_tree`, `dialogue_advance`: Old Wise Tree typewriter blip & line advance (`hud.gd`)
- `ui_hover`, `ui_confirm`, `ui_pause`: Pause menu hover, confirm/slider tick, `Esc` pause toggle (`hud.gd`)
