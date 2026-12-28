---
name: emilys-castle-art-pipeline
description: >-
  Use this skill when fetching, cropping, background-cleaning, normalizing, extracting
  projectile/VFX sprites, or importing labeled 4x4 spritesheet charts from Google Drive
  into Emily's Castle (art/characters/, art/items/, tools/prep_art.py).
---

# Emily's Castle Art Pipeline

## 1. Fetch Raw Art from Google Drive
- Source folder: **`Emily's Castle`** (`<GDRIVE_FOLDER_ID>`).
- List files with `gdrive readonly ls <GDRIVE_FOLDER_ID> --max 50`.
- Download target `.jpg` files into `raw_art/`:
  ```bash
  gdrive readonly download <FILE_ID> --out raw_art/<Filename>.jpg
  ```

## 2. Inspect Before Slicing
- Always call `read_file` on each downloaded `.jpg` before changing `tools/prep_art.py`.
- **Do NOT naively slice the raw image 4×4:** charts contain a top title banner, top-right palette swatches, a left row-label column, warm cream background, and bordered cells (some charts omit inner vertical column dividers).

## 3. Process via `tools/prep_art.py`
Reuse existing helpers in [tools/prep_art.py](../../../tools/prep_art.py):
- `detect_labeled_4x4_cells(im)`: detects the 5 horizontal borders (`width <= 14px`, `>85%` coverage) and vertical borders (`>90%` coverage). If fewer than 6 vertical lines exist, it finds zero-hit cream valleys between the 4 rightmost sprite columns.
- `flood_remove_cell_bg(cell_im)`: outer-border flood-fill only (`remove_enclosed_holes=False`) sampled from each cell's inner corners. Its 1-pass fringe trim enforces `r >= b` (warm cream only) so cool white/light-blue wings, highlights, and water splashes stay intact.
- `_isolated_components(cell_rgba)` & `_strip_right_detached_comps(cell, comps, x_threshold)`: extract standalone Row 3 projectiles/puddles/clouds/splashes into horizontal `64×64`-cell strips in `art/items/*.png` (e.g. `honey_pollen_vfx.png`, `water_twins_vfx.png`) and remove detached blobs from attack frames so they do not duplicate spawned projectiles.
- Output normalized 4×4 sheets as `1024×1024` (`256×256` cells, `Image.Resampling.NEAREST`):
  - **Grounded characters:** align main-body feet to a fixed bottom baseline (`y = 236`, horizontally centered on main body so muzzle spray never causes recoil jitter); center defeat poof frame (`15`) at `(128, 128)`.
  - **Flyers & water-leapers:** use `_normalize_centered_4x4_sheet()` to center main-body bbox at `(128, 128)` across all 16 frames.
- **Retro pixel-lock (matching Emily's chunky style):** `RETRO_SPECS` maps each enemy sheet to `(grid_px, max_colors)` using `grid_px ≈ round(256 * in_game_scale / 0.90)` so art-pixel density matches Emily (`~0.90 screen-px`). `_maybe_apply_retro()` runs `retro_pixelize_4x4_sheet()` (`FASTOCTREE` flat palette so rare accent colors survive, zero dither, crisp `#000000` 1-art-px silhouette outline on frames `0..14`, un-outlined sparkle poof on frame `15`).
- Run `python3 tools/prep_art.py --retro-all` to rebuild all 10 enemy sheets cleanly from `raw_art/*.jpg` (or pass `--no-retro` to restore smooth versions). Add a focused `--<batch>-only` CLI flag and call new processors inside `main()` guarded by `.exists()`.

## 4. Mandatory Verification & Godot Import
1. Call `read_file` on **every** generated PNG (`art/characters/*_Normalized.png` and `art/items/*.png`) to confirm zero title text, swatches, borders, or cream halos, and intact outlines/wings/splashes/petals.
2. Import new assets before running any Godot scene or test:
   ```bash
   godot --headless --import --path . --quit
   ```
   Without `--import`, `load()` reports `No loader found for resource`.
