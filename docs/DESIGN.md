# Emily's Castle — Game Design Document

## 1. High Concept
**Emily's Castle** is a cozy 2D pixel-art side-scrolling collectible adventure built in **Godot 4 (GDScript)**, blending *Wonder Boy III*'s breezy, colorful item progression with *Ghouls 'n Ghosts*' crisp stage-to-stage castle march.

- **Tone:** Bright, whimsical, and welcoming—snappy arcade action without harsh, punishing difficulty.
- **Visual Style:** Crisp 1:1 native `24×24` pixel-art terrain with hue-shifted colored outlines (deep forest green `#184232`, warm umber `#3e1f1c`, and twilight purple-slate `#241e38` — never `#000000` on terrain) so characters pop cleanly against the world, paired with two-depth animated clouds and a pixel-snapped animated water shader.

---

## 2. Storyline: *The Scattered Starlight*
Emily's purple-and-gold castle is kept warm and bright by the **Main Magic Star** perched atop the evergreen **Castle Star Tree** in its grand hall. One morning, a mischievous crew of **Rainbow Monsters** sneaks in, snatches the Main Magic Star, locks the wooden castle gate across the moat, and seals the star's energy inside **Magic Cubes** scattered across the woods and castle towers.

Just outside the forest path, the **Old Wise Tree** becomes Emily's cozy home base—teaching her to channel her **Star Wand**, gifting helpful items and upgrades, and pointing her toward her lost **Magic Broom** so she can soar over high ledges and battlements, reclaim the Magic Cubes, and return the Main Magic Star to the Castle Star Tree.

---

## 3. Core Gameplay & Mechanics

### Emily (Player)
- **Platforming & Crawling:** Responsive walk/run/skid, variable jump height, coyote time & jump buffer, hands-and-knees crawling (`Hold Down + Move`), and automatic **Belly-Crawl** squeezing with 3-tier dynamic hitboxes and ceiling clearance detection.
- **Star Wand & Charged Comet Shot (`attack`):** Tap to cast Star Bolts (or shoot forward while crawling/prone). Hold to swirl-charge with pitch-rising hum and full-power rumble, then release a piercing, guard-breaking **Charged Comet Shot** (upgradeable via the Old Wise Tree).
- **Magic Broom Flight (`toggle_broom`):** Unlocked in Stage 2 (and toggleable for testing via `F9`). Switches smoothly between platforming and 4-directional broom flight using the golden **Magic Bar**, and supports brisk Wii Remote shake-to-broom (`> 2.4 g`).
- **Off-Screen Fall Safety:** Falling into water/void pits or below the camera bottom (`y > 290`) deducts **1 full heart (`2` HP)** (even during enemy hit i-frames via `_hazard_cooldown`), returns Emily to `last_safe_position` (never saved while riding moving platforms) in a burst of sparkles, or plays the defeat tune and respawns at stage start on `0` HP.

### Health & Cozy "Armor" System
- **Hearts HUD:** Standard red hearts (`max_health = 6`, supporting full/half/empty states).
- **Golden Bonus Heart (Cozy Shield):** Works like a gentle take on *Ghouls 'n Ghosts*' armor—absorbs a hit in a burst of golden sparkles before red hearts take damage. Displayed on the HUD with floating stardust particles, twinkling 4-point glints, warm shimmer, and grant pop-in animation.
- **Magic Fruit Bushes:** Plump green bushes holding up to 4 glowing heart-shaped red fruits (`+2` HP heal per fruit), visually depleting from 4 → 0 fruits.

### World Systems, Enemies & Collectibles
- **Reusable Moving Platforms (`scenes/world/moving_platform.tscn`):** `@tool` `AnimatableBody2D` lifts supporting `VERTICAL`, `HORIZONTAL`, `CUSTOM_OFFSET`, and `CIRCULAR` paths across `ALWAYS_ACTIVE`, `RIDE_TRIGGERED`, and `WAND_ACTIVATED` (pulsing star rune) modes, with optional one-way decks that preserve crouching/crawling.
- **Rainbow Monsters (Pillar 1 Variants):** **Patrol**, **Hopper**, **Guard** (front shield broken by Charged Comet), and **Sky Drifter** aerial patrollers. Lunge windups flash a telegraph window where attacking triggers a **Sparkle Counter** parry with hitstop, rumble, `+25` Magic, and dizzy stun.
- **Magic Cubes & Freed Cube Stars:** Revised 3-HP cracking/overcharge/shatter cubes (one-shot by Charged Comet). Shattering releases a bespoke **Freed Cube Star** arcing along braided ribbons directly into the 3 HUD Star Cube slots, unlocking stage exit gates.
- **Collectible Golden Stars:** Ambient floating sparkles with an accelerating quadratic Bézier flight into the HUD star counter, playing a rising C-Major pentatonic chime combo.
- **NPCs & Props:** **Old Wise Tree** dialogue & gift rewards, wooden **Signposts**, **Treasure Chests**, and **Castle Star Tree** restoration sequence (`castle_star_tree.gd`).

### Audio, Controllers & Accessibility
- **16-Bit Audio & Lyria 3 Soundtrack:** `AudioManager` autoload with bus limiter, dual-deck crossfading & ducking, 46 procedural SFX (`tools/gen_sfx.py`), 7 Lyria 3 BGM tracks & jingles (`tools/gen_music_lyria.py`), Pause Menu sliders, and `F8` Sound Test overlay.
- **Gamepad & Sideways Wii Remote:** Universal Joypad bindings (D-Pad / Left Stick / Face buttons / D-Pad Up grounded interact), full Pause Menu D-Pad navigation + saved Rumble toggle, and optional `WiimoteBridge` (`GDWiiInput` v0.3.1) sideways NES-style mapping, LED 1, shake-to-broom, and unified `GameState.rumble()`.

---

## 4. Adventure Progression

| Stage | Environment & Assets | Primary Goal & Hook |
| :--- | :--- | :--- |
| **1. Whispering Woods** (`stage_1_woods.tscn`) | Two-depth clouds, hills, forest parallax, 1:1 `ground_tiles_24.png` (5 variants), low belly tunnel, 4 Moving Platforms, animated `StreamWater` | Meet **Old Wise Tree**, navigate crawling tunnel & Moving Platforms, fight Rainbow Monsters, shatter 3 **Magic Cubes**, clear the Forest Archway. |
| **2. Mossy Ruins & Sky Islands** (`stage_2_sky_islands.tscn`) | Floating islands, purple-slate `castle_tiles_24.png` ruins, banners, animated `MoatWater` | Reclaim the **Magic Broom**, fly between sky islands while recharging Magic, shatter 3 **Magic Cubes**, and enter **Emily's Castle** gate. |
| **3. Castle Interior** (`castle_interior_preview.tscn`) | Stained-glass windows, pillars, wall torches, dressed limestone hall, **Castle Star Tree** | Restore the **Castle Star Tree** with starlight when all Magic Cubes are freed. |

---

## 5. Asset & Tool Map (`raw_art/` → `art/` & `audio/`)
- **Characters (`art/characters/`):** `Emily_Spritesheet.png`, `Emily_Locomotion_Detailed_Spritesheet.png`, `Emily_Detailed_Crawl_Normalized.png`, `Emily_Broom_4_Directions_Spritesheet.png`, `Emily_Broom_Transitions_Spritesheet.png`, `Emily_Aerial_Combat_Spritesheet.png`, `Rainbow_Monster_Spritesheet.png`, `Rainbow_Monster_Action_Spritesheet.png`, `Old_Wise_Tree_Spritesheet.png`
- **Items & VFX (`art/items/`):** `Charged_Comet_And_Enhanced_Star_Projectile_Spritesheet.png`, `Collectible_Golden_Star_Spritesheet.png`, `Freed_Cube_Star_Spritesheet.png`, `Magic_Cube_Revised_Spritesheet.png`, `Magic_Fruit_Bush_Spritesheet.png`, `Magic_Broom_And_Emily_Flying_Spritesheet.png`, `Movement_Dust_VFX_Spritesheet.png`, `Star_Wand_VFX_Spritesheet.png`
- **World (`art/world/`):** `ground_tiles_24.png` (`ground_tileset.tres`), `castle_tiles_24.png` (`castle_tileset.tres`), `pixel_water.gdshader`, `Ground_Tileset.png` / `Castle_Tileset.png` (prop slices), `bg_sky_gradient.png`, `bg_clouds_far.png`, `bg_clouds_near.png`, `bg_hills.png`, `bg_forest.png`, `Emilys_Castle_Spritesheet.png`, `Castle_Star_Tree_Spritesheet.png`
- **UI (`art/ui/`):** `Hearts_HUD_UI_Spritesheet.png`, `NotoSans-Bold.ttf`
- **Audio (`audio/`):** `music/*.ogg` (7 tracks), `sfx/{player,combat,world,ui}/*.wav` (46 SFX)
- **Tools (`tools/`):** `prep_art.py`, `gen_tilesets.py`, `gen_sfx.py`, `gen_music_lyria.py`

---

## 6. Technical Standards (Godot 4)
- **Renderer:** Compatibility (`gl_compatibility`)
- **Resolution:** `480 × 270` base viewport, `1440 × 810` window override, `canvas_items` stretch mode
- **Pixel Crispness:** Default Texture Filter = `Nearest`, Snap 2D Transforms to Pixel = `true`
- **Autoload Singletons:** `GameState` (`scripts/game_state.gd`), `AudioManager` (`scripts/audio_manager.gd`), `SceneTransition` (`scenes/ui/scene_transition.tscn`), `WiimoteBridge` (`scripts/wiimote_bridge.gd`)

---

## 7. Milestone Roadmap
- **Milestone 1 (Complete):** Godot setup, transparent PNG pipeline (`tools/prep_art.py`), Emily locomotion & wand casting, patrolling Rainbow Monsters.
- **Milestone 2 (Complete):** `GameState` autoload, Hearts/Magic/Star/Cube HUD, Golden Bonus Heart shield & sparkles, Magic Fruit Bushes, Old Wise Tree dialogue & gifts, revised Magic Cubes & Freed Cube Star ceremony.
- **Milestone 3 (Complete):** Stage 1 (Whispering Woods + crawl tunnel + Moving Platforms), Stage 2 (Mossy Ruins & Sky Islands + Magic Broom discovery), Castle Interior restoration, Audio/Lyria 3 pipeline, Gamepad & `GDWiiInput` support, 1:1 `24×24` pixel-art tilesets & animated water shader.
- **Milestone 4 (Next):** Full Stage 3 / 4 Castle Interior gauntlet & final boss encounter, Title Screen scene wired to `title_theme.ogg`, and victory sequence polish.
