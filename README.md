# Emily's Castle

Cozy 2D pixel-art side-scroller built with Godot 4 (GDScript). See [docs/DESIGN.md](docs/DESIGN.md) for architecture and gameplay design, [docs/AUDIO_ASSET_LIST.md](docs/AUDIO_ASSET_LIST.md) for the audio reference, and [CHANGELOG.md](CHANGELOG.md) for release notes.

## Running Locally

- **Godot Version:** 4.7+ (Standard GDScript, GL Compatibility renderer)
- **Launch Game:** `godot --path .` (or open `project.godot` in the Godot editor and press `F5`)
- **Import Assets (Headless):** `godot --headless --import --path . --quit`

## Controls

### Keyboard
- **Move Left / Right:** `A` / `D` or `Left` / `Right` (double-tap to Starlight Dash)
- **Fly Up / Down (Broom) / Look Up / Crouch:** `W` / `S` or `Up` / `Down`
- **Crawl & Belly-Crawl:** Hold `Down` + `Left`/`Right` (auto-drops to flat belly-crawl in tight stone tunnels)
- **Drop Through One-Way Platforms:** `Down` + `Space`
- **Jump / Double Jump (with Springy Boots) / Wall Jump / Flutter Hover:** `Space` (hold in air to flutter)
- **Starlight Dash / Low Slide (while holding Down):** `C`, `K`, or `L`
- **Cast Star Bolt / Hold Charged Comet Shot:** `Z` or `J` (hold until sparkles lock in, then release — shatters cracked secret walls & vaporizes enemy projectiles)
- **Toggle Magic Broom Flight (unlocked in Stage 2):** `B` or `Shift`
- **Interact / Talk / Read / Open / Pick Fruit / Advance Dialogue:** `E`
- **Title Screen Bonus Stage Shortcut:** `X` (enters Starlight Snow Village)
- **Pause Menu (Resume, Restart, Stage Jump, Audio Sliders, Rumble Toggle):** `Esc`
- **Sound Test Overlay:** `F8`
- **Return from Castle Preview:** `R`
- **Preview Victory Pose:** `V`
- **Dev Broom Toggle:** `F9`

### Standard Gamepad
- **Move / Crawl / Fly:** `D-Pad` or `Left Stick` (deadzone `0.25`)
- **Jump / Advance Dialogue:** `A` (bottom face button)
- **Cast Star Bolt / Hold Charged Comet Shot:** `X` or `B`
- **Starlight Dash / Low Slide:** `L1` or `R2`
- **Toggle Magic Broom Flight:** `R1` or `Y`
- **Interact:** `A` or `D-Pad Up` (when grounded inside an interactable zone)
- **Title Screen Bonus Stage Shortcut:** `X` or `Y`
- **Pause / Back (with full D-Pad & slider focus navigation):** `Start`

### Nintendo Wii Remote (`GDWiiInput` v0.3.1, Sideways Mode)
Safe optional support via `WiimoteBridge` (`scripts/wiimote_bridge.gd`)—boots cleanly even without `addons/GDWiiInput/` installed:
- **Move / Aim:** Sideways D-Pad (`Up` = Left, `Down` = Right, `Right` = Up, `Left` = Crawl/Down)
- **Jump / Confirm:** `2` (`JOY_BUTTON_Y`)
- **Cast / Hold Charged Comet Shot:** `1` (`JOY_BUTTON_X`)
- **Toggle Magic Broom Flight:** `A`, `B`, or brisk Wii Remote shake (`> 2.4 g`, `0.6s` cooldown)
- **Interact:** `-` (`JOY_BUTTON_BACK`)
- **Pause / Menu:** `+` (`JOY_BUTTON_START`)

## Stages

1. **Stage 1 — Whispering Woods (`scenes/levels/stage_1_woods.tscn`):** Talk to the Old Wise Tree (`E`) for the Golden Bonus Heart, crawl through the low tunnel, ride the 4 showcase Moving Platforms across the woodland stream, battle Rainbow Monsters, **Charly & Bum-Bee**, **Pollen Bee Squadrons**, and **Axle & Fif / Rose**, discover the hidden Secret Wall, hit the mid-stage Checkpoint, shatter 3 Magic Cubes, and enter the Forest Archway.
2. **Stage 2 — Mossy Ruins & Sky Islands (`scenes/levels/stage_2_sky_islands.tscn`):** Climb the purple-slate ruins to reclaim your **Magic Broom**, soar beneath two-depth floating clouds, find the hidden Secret Wall, hit the mid-stage Checkpoint, shatter 3 Magic Cubes, cross the Castle Moat, and defeat **The Rainbow King** (3-phase finale boss) to open **Emily's Castle**.
3. **Castle Interior Preview (`scenes/levels/castle_interior_preview.tscn`):** Inspect or restore the **Castle Star Tree**, or press `R` / use the Pause Menu to jump between stages.
4. **Bonus Stage — Starlight Snow Village (`scenes/levels/stage_christmas.tscn`):** Accessible from the Title Screen (`X` / Gamepad `X`/`Y`) or Pause Menu. Features a custom winter `24×24` tileset, animated aurora shader, 2-depth snowfall, cottages with chimney smoke, glowing lampposts, **Gift Trampolines**, slippery **Ice Zones**, **Falling Icicles**, **Hot Cocoa** pickups, a Secret Wall, a pre-boss Checkpoint, **5 Christmas critters** (**Slide Penguin**, **Gingerbread Guard**, **Frosty Snowman**, **Frosty Seal**, **Jingle Owl Squadrons**), and the 3-phase **Holiday Grinch** boss with arcade Stage Clear tally cards and persistent best records (`user://records.cfg`).

## Asset & Audio Tooling (`tools/`)

- `tools/prep_art.py`: Cleans raw spritesheets with flood-fill transparency into uniform grids and applies the unified retro pixel-lock pass (`RETRO_SPECS`, `--retro-all` / `--no-retro`).
- `tools/gen_tilesets.py`: Generates 1:1 native `24×24` pixel-art atlases (`ground_tiles_24.png`, `castle_tiles_24.png`, `winter_tiles_24.png`) with seamless variants and Moving Platform decks.
- `tools/gen_winter_props.py`: Generates the winter twilight sky backdrop and `384×256` Christmas village props atlas.
- `tools/gen_sfx.py`: Synthesizes all 72 procedural 16-bit PCM `.wav` SFX (`audio/sfx/`).
- `tools/gen_music_lyria.py`: Generates and post-processes the 9 *Wonder Boy III*-inspired `.ogg` tracks and jingles (`audio/music/`) via Google Lyria 3 (requires `GEMINI_API_KEY` in environment).

## License

Released under the [MIT License](LICENSE).
