"""Convert raw JPEG spritesheets in raw_art/ into transparent PNGs in art/."""

from collections import deque
from pathlib import Path
import statistics
from PIL import Image

RAW_DIR = Path("raw_art")
ART_DIR = Path("art")

SHEET_DESTINATIONS = {
    "Emily_Spritesheet.jpg": ART_DIR / "characters" / "Emily_Spritesheet.png",
    "Emily_Locomotion_Detailed_Spritesheet.jpg": ART_DIR / "characters" / "Emily_Locomotion_Detailed_Spritesheet.png",
    "Emily_Aerial_Combat_Spritesheet.jpg": ART_DIR / "characters" / "Emily_Aerial_Combat_Spritesheet.png",
    "Emily_Broom_Transitions_Spritesheet.jpg": ART_DIR / "characters" / "Emily_Broom_Transitions_Spritesheet.png",
    "Emily_Detailed_Crawl_Spritesheet.jpg": ART_DIR / "characters" / "Emily_Detailed_Crawl_Spritesheet.png",
    "Emily_Action_Moves_Spritesheet_v2.jpg": ART_DIR / "characters" / "Emily_Action_Moves_Spritesheet_v2.png",
    "Rainbow_Monster_Spritesheet.jpg": ART_DIR / "characters" / "Rainbow_Monster_Spritesheet.png",
    "Rainbow_Monster_Action_Spritesheet.jpg": ART_DIR / "characters" / "Rainbow_Monster_Action_Spritesheet.png",
    "Magic_Broom_And_Emily_Flying_Spritesheet.jpg": ART_DIR / "characters" / "Magic_Broom_And_Emily_Flying_Spritesheet.png",
    "Emily_Broom_4_Directions_Spritesheet.jpg": ART_DIR / "characters" / "Emily_Broom_4_Directions_Spritesheet.png",
    "Old_Wise_Tree_Spritesheet.jpg": ART_DIR / "characters" / "Old_Wise_Tree_Spritesheet.png",
    "Star_Wand_VFX_Spritesheet.jpg": ART_DIR / "items" / "Star_Wand_VFX_Spritesheet.png",
    "Movement_Dust_VFX_Spritesheet.jpg": ART_DIR / "items" / "Movement_Dust_VFX_Spritesheet.png",
    "Charged_Comet_And_Enhanced_Star_Projectile_Spritesheet.jpg": ART_DIR / "items" / "Charged_Comet_And_Enhanced_Star_Projectile_Spritesheet.png",
    "Magic_Cube_Spritesheet_v1.jpg": ART_DIR / "items" / "Magic_Cube_Spritesheet_v1.png",
    "Magic_Cube_Rotating_Star_Spritesheet.jpg": ART_DIR / "items" / "Magic_Cube_Rotating_Star_Spritesheet.png",
    "Magic_Cube_Revised_Spritesheet.jpg": ART_DIR / "items" / "Magic_Cube_Revised_Spritesheet.png",
    "Collectible_Golden_Star_Spritesheet.jpg": ART_DIR / "items" / "Collectible_Golden_Star_Spritesheet.png",
    "Freed_Cube_Star_Spritesheet.jpg": ART_DIR / "items" / "Freed_Cube_Star_Spritesheet.png",
    "Emily_Powerups_Spritesheet.jpg": ART_DIR / "items" / "Emily_Powerups_Spritesheet.png",
    "Magic_Fruit_Bush_Spritesheet.jpg": ART_DIR / "items" / "Magic_Fruit_Bush_Spritesheet.png",
    "Ground_Tileset.jpg": ART_DIR / "world" / "Ground_Tileset.png",
    "Castle_Tileset.jpg": ART_DIR / "world" / "Castle_Tileset.png",
    "Castle_Star_Tree_Spritesheet.jpg": ART_DIR / "world" / "Castle_Star_Tree_Spritesheet.png",
    "Emilys_Castle_Spritesheet.jpg": ART_DIR / "world" / "Emilys_Castle_Spritesheet.png",
    "Hearts_HUD_UI_Spritesheet.jpg": ART_DIR / "ui" / "Hearts_HUD_UI_Spritesheet.png",
}

# Verified Y-bands in Parallax_Sky_Forest_Background.jpg (896 x 1200)
PARALLAX_BANDS = {
    "bg_sky.png": (93, 400),
    "bg_hills.png": (580, 771),
    "bg_forest.png": (894, 1176),
}

ANY_HOLE_SHEETS = {
    "Star_Wand_VFX_Spritesheet.jpg",
    "Charged_Comet_And_Enhanced_Star_Projectile_Spritesheet.jpg",
    "Freed_Cube_Star_Spritesheet.jpg",
}
OUTER_ONLY_SHEETS = {
    "Emily_Locomotion_Detailed_Spritesheet.jpg",
    "Emily_Aerial_Combat_Spritesheet.jpg",
    "Emily_Broom_Transitions_Spritesheet.jpg",
    "Emily_Detailed_Crawl_Spritesheet.jpg",
    "Emily_Action_Moves_Spritesheet_v2.jpg",
    "Rainbow_Monster_Action_Spritesheet.jpg",
    "Movement_Dust_VFX_Spritesheet.jpg",
    "Magic_Cube_Revised_Spritesheet.jpg",
    "Collectible_Golden_Star_Spritesheet.jpg",
    "Emily_Powerups_Spritesheet.jpg",
}


def sample_corner_bg(im: Image.Image) -> tuple[int, int, int]:
    """Return median RGB of 6x6 patches at all four corners."""
    w, h = im.size
    px = im.load()
    rs, gs, bs = [], [], []
    corners = [(2, 2), (w - 8, 2), (2, h - 8), (w - 8, h - 8)]
    for cx, cy in corners:
        for dy in range(6):
            for dx in range(6):
                r, g, b = px[cx + dx, cy + dy][:3]
                rs.append(r)
                gs.append(g)
                bs.append(b)
    return (
        int(statistics.median(rs)),
        int(statistics.median(gs)),
        int(statistics.median(bs)),
    )


def matches_bg(
    r: int,
    g: int,
    b: int,
    bg: tuple[int, int, int],
    max_diff: int,
    max_sat: int,
) -> bool:
    sat = max(r, g, b) - min(r, g, b)
    if sat > max_sat:
        return False
    return (
        abs(r - bg[0]) <= max_diff
        and abs(g - bg[1]) <= max_diff
        and abs(b - bg[2]) <= max_diff
    )


def flood_remove_bg(
    im: Image.Image,
    bg: tuple[int, int, int],
    seed_points: list[tuple[int, int]] | None = None,
    remove_enclosed_holes: bool = True,
    require_dark_outline_for_holes: bool = True,
) -> Image.Image:
    """Remove light-grey background via outer-border flood-fill and safe hole cleanup."""
    rgba = im.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    transparent = [[False] * w for _ in range(h)]
    queue: deque[tuple[int, int]] = deque()

    if seed_points is None:
        seeds = []
        for x in range(w):
            seeds.append((x, 0))
            seeds.append((x, h - 1))
        for y in range(1, h - 1):
            seeds.append((0, y))
            seeds.append((w - 1, y))
    else:
        seeds = seed_points

    for sx, sy in seeds:
        r, g, b, _ = px[sx, sy]
        if not transparent[sy][sx] and matches_bg(r, g, b, bg, max_diff=34, max_sat=28):
            transparent[sy][sx] = True
            queue.append((sx, sy))

    neighbors_4 = ((1, 0), (-1, 0), (0, 1), (0, -1))
    while queue:
        x, y = queue.popleft()
        for dx, dy in neighbors_4:
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not transparent[ny][nx]:
                r, g, b, _ = px[nx, ny]
                if matches_bg(r, g, b, bg, max_diff=34, max_sat=28):
                    transparent[ny][nx] = True
                    queue.append((nx, ny))

    if remove_enclosed_holes:
        visited = [[False] * w for _ in range(h)]
        for y in range(h):
            for x in range(w):
                if transparent[y][x] or visited[y][x]:
                    continue
                r, g, b, _ = px[x, y]
                if not matches_bg(r, g, b, bg, max_diff=22, max_sat=18):
                    continue
                comp: list[tuple[int, int]] = []
                boundary_dark = 0
                boundary_total = 0
                q = deque([(x, y)])
                visited[y][x] = True
                while q:
                    cx, cy = q.popleft()
                    comp.append((cx, cy))
                    for dx, dy in neighbors_4:
                        nx, ny = cx + dx, cy + dy
                        if not (0 <= nx < w and 0 <= ny < h):
                            continue
                        if transparent[ny][nx] or visited[ny][nx]:
                            continue
                        nr, ng, nb, _ = px[nx, ny]
                        if matches_bg(nr, ng, nb, bg, max_diff=22, max_sat=18):
                            visited[ny][nx] = True
                            q.append((nx, ny))
                        else:
                            boundary_total += 1
                            brightness = (nr + ng + nb) / 3.0
                            if brightness < 95:
                                boundary_dark += 1
                if not require_dark_outline_for_holes or (
                    boundary_total > 0 and (boundary_dark / boundary_total) >= 0.60
                ):
                    for cx, cy in comp:
                        transparent[cy][cx] = True

    # 1-pass JPEG fringe cleanup adjacent to already-transparent pixels
    fringe_pixels: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            if transparent[y][x]:
                continue
            r, g, b, _ = px[x, y]
            brightness = (r + g + b) / 3.0
            sat = max(r, g, b) - min(r, g, b)
            if brightness > 155 and sat <= 25 and matches_bg(r, g, b, bg, max_diff=45, max_sat=25):
                for dx, dy in neighbors_4:
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and transparent[ny][nx]:
                        fringe_pixels.append((x, y))
                        break
    for x, y in fringe_pixels:
        transparent[y][x] = True

    for y in range(h):
        for x in range(w):
            if transparent[y][x]:
                px[x, y] = (0, 0, 0, 0)

    return rgba


def _group_line_indices(indices: list[int]) -> list[tuple[int, int]]:
    groups: list[tuple[int, int]] = []
    for idx in indices:
        if not groups or idx > groups[-1][1] + 2:
            groups.append((idx, idx))
        else:
            groups[-1] = (groups[-1][0], idx)
    return groups


def detect_labeled_4x4_cells(im: Image.Image) -> list[tuple[int, int, int, int]]:
    """Detect the 4x4 sprite cells inside a labeled spritesheet chart."""
    rgb = im.convert("RGB")
    w, h = rgb.size
    px = rgb.load()
    bg = sample_corner_bg(rgb)
    bg_sum = bg[0] + bg[1] + bg[2]

    row_hits: list[int] = []
    for y in range(int(h * 0.10), h - 10):
        cnt = 0
        samples = 0
        for x in range(100, w - 100, 4):
            samples += 1
            r, g, b = px[x, y]
            if bg_sum - (r + g + b) > 35:
                cnt += 1
        if samples > 0 and cnt > samples * 0.85:
            row_hits.append(y)
    row_bands = [b for b in _group_line_indices(row_hits) if (b[1] - b[0] + 1) <= 14]
    if len(row_bands) != 5:
        raise ValueError(f"Expected 5 horizontal table borders, got {len(row_bands)}: {row_bands}")

    y_top = row_bands[0][1] + 4
    y_bot = row_bands[-1][0] - 4
    col_hits: list[int] = []
    for x in range(20, w - 10):
        cnt = 0
        samples = 0
        for y in range(y_top, y_bot, 4):
            samples += 1
            r, g, b = px[x, y]
            if bg_sum - (r + g + b) > 35:
                cnt += 1
        if samples > 0 and cnt > samples * 0.90:
            col_hits.append(x)
    col_bands = [b for b in _group_line_indices(col_hits) if (b[1] - b[0] + 1) <= 14]
    if len(col_bands) < 3:
        raise ValueError(f"Expected at least 3 vertical table borders, got {len(col_bands)}: {col_bands}")

    # Cols 0..1 bound the left row-label column; rightmost 5 bounds define the 4 sprite columns.
    if len(col_bands) >= 6:
        col_bounds = col_bands[-5:]
    else:
        left_sep = col_bands[1]
        right_edge = col_bands[-1]
        x_start = left_sep[1] + 4
        x_end = right_edge[0] - 4
        col_bounds = [left_sep]
        for k in range(1, 4):
            guess = int(round(x_start + k * (x_end - x_start) / 4.0))
            best_x = guess
            best_score = 10**9
            for x in range(max(x_start + 10, guess - 95), min(x_end - 10, guess + 96)):
                hits = 0
                for y in range(y_top, y_bot, 2):
                    r, g, b = px[x, y]
                    if (bg[0] - r) + (bg[1] - g) + (bg[2] - b) > 45:
                        hits += 1
                # Slight tie-break toward exact center
                score = hits * 1000 + abs(x - guess)
                if score < best_score:
                    best_score = score
                    best_x = x
            col_bounds.append((best_x, best_x))
        col_bounds.append(right_edge)

    cells: list[tuple[int, int, int, int]] = []
    for r in range(4):
        r0_a, r0_b = row_bands[r]
        r1_a, r1_b = row_bands[r + 1]
        inset_top = max(6, (r0_b - r0_a + 1) + 3)
        inset_bot = max(6, (r1_b - r1_a + 1) + 3)
        cy0 = r0_a + inset_top
        cy1 = r1_b - inset_bot
        for c in range(4):
            c0_a, c0_b = col_bounds[c]
            c1_a, c1_b = col_bounds[c + 1]
            inset_left = max(6, (c0_b - c0_a + 1) + 3) if c0_b > c0_a else 2
            inset_right = max(6, (c1_b - c1_a + 1) + 3) if c1_b > c1_a else 2
            cx0 = c0_a + inset_left
            cx1 = c1_b - inset_right
            cells.append((cx0, cy0, cx1, cy1))
    print(f"Detected 4x4 grid rows={row_bands}, cols={col_bounds}")
    return cells


def flood_remove_cell_bg(cell_im: Image.Image) -> Image.Image:
    """Flood-fill warm cream cell background from outer borders only, preserving highlights/wings."""
    rgb = cell_im.convert("RGB")
    bg = sample_corner_bg(rgb)
    rgba = rgb.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    def is_cell_bg(r: int, g: int, b: int, max_diff: int = 26, max_sat: int = 26) -> bool:
        sat = max(r, g, b) - min(r, g, b)
        if sat > max_sat:
            return False
        return (
            abs(r - bg[0]) <= max_diff
            and abs(g - bg[1]) <= max_diff
            and abs(b - bg[2]) <= max_diff
        )

    transparent = [[False] * w for _ in range(h)]
    queue: deque[tuple[int, int]] = deque()
    seeds: list[tuple[int, int]] = []
    for x in range(w):
        seeds.append((x, 0))
        seeds.append((x, h - 1))
    for y in range(1, h - 1):
        seeds.append((0, y))
        seeds.append((w - 1, y))

    for sx, sy in seeds:
        r, g, b, _ = px[sx, sy]
        if not transparent[sy][sx] and is_cell_bg(r, g, b):
            transparent[sy][sx] = True
            queue.append((sx, sy))

    neighbors_4 = ((1, 0), (-1, 0), (0, 1), (0, -1))
    while queue:
        x, y = queue.popleft()
        for dx, dy in neighbors_4:
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not transparent[ny][nx]:
                r, g, b, _ = px[nx, ny]
                if is_cell_bg(r, g, b):
                    transparent[ny][nx] = True
                    queue.append((nx, ny))

    # Conservative 1-pass fringe cleanup for JPEG compression ringing right against transparent bg
    fringe: list[tuple[int, int]] = []
    for y in range(h):
        for x in range(w):
            if transparent[y][x]:
                continue
            r, g, b, _ = px[x, y]
            brightness = (r + g + b) / 3.0
            sat = max(r, g, b) - min(r, g, b)
            # Keep cool/white wing pixels (b >= r) untouched; only trim warm cream fringe
            if brightness > 165 and sat <= 24 and r >= b and is_cell_bg(r, g, b, max_diff=38, max_sat=24):
                for dx, dy in neighbors_4:
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and transparent[ny][nx]:
                        fringe.append((x, y))
                        break
    for x, y in fringe:
        transparent[y][x] = True

    for y in range(h):
        for x in range(w):
            if transparent[y][x]:
                px[x, y] = (0, 0, 0, 0)
    return rgba


def _isolated_components(cell_rgba: Image.Image) -> list[tuple[list[tuple[int, int]], tuple[int, int, int, int]]]:
    alpha = cell_rgba.getchannel("A")
    major, minor = _extract_major_components(alpha, min_pixels=120)
    comps = major + minor
    comps.sort(key=lambda c: len(c[0]), reverse=True)
    return comps


def _crop_points_image(src: Image.Image, pts: list[tuple[int, int]]) -> tuple[Image.Image, tuple[int, int, int, int]]:
    minx = min(p[0] for p in pts)
    miny = min(p[1] for p in pts)
    maxx = max(p[0] for p in pts) + 1
    maxy = max(p[1] for p in pts) + 1
    out = Image.new("RGBA", (maxx - minx, maxy - miny), (0, 0, 0, 0))
    spx = src.load()
    opx = out.load()
    for x, y in pts:
        opx[x - minx, y - miny] = spx[x, y]
    return out, (minx, miny, maxx, maxy)


def _pad_square_resize(im: Image.Image, target_size: int = 64, pad: int = 4, bottom_align: bool = False) -> Image.Image:
    inner = target_size - pad * 2
    scale = min(float(inner) / max(1, im.width), float(inner) / max(1, im.height))
    sw = max(1, round(im.width * scale))
    sh = max(1, round(im.height * scale))
    resized = im.resize((sw, sh), Image.Resampling.NEAREST)
    canvas = Image.new("RGBA", (target_size, target_size), (0, 0, 0, 0))
    dx = (target_size - sw) // 2
    dy = (target_size - pad - sh) if bottom_align else (target_size - sh) // 2
    canvas.paste(resized, (dx, dy), resized)
    return canvas


def process_labeled_enemy_sheets(apply_retro: bool = True) -> None:
    """Crop, background-clean, and normalize Charly & Bum-Bee, Pollen Bee, and their VFX."""
    charly_src = RAW_DIR / "Charly_And_Bum_Bee_Spritesheet.jpg"
    bee_src = RAW_DIR / "Pollen_Bee_Spritesheet.jpg"
    if not charly_src.exists() or not bee_src.exists():
        return

    cell_size = 256
    charly_im = Image.open(charly_src)
    charly_rects = detect_labeled_4x4_cells(charly_im)
    charly_cells = [flood_remove_cell_bg(charly_im.crop(rect)) for rect in charly_rects]

    # Analyze Charly components per frame
    charly_comps = [_isolated_components(c) for c in charly_cells]
    # Extract VFX from Charly Row 3:
    # Frame 9 (col 1): detached honey glob is rightmost minor/secondary component if separated from Charly
    # Frame 11 (col 3): detached honey puddle is the wide lower-right secondary component
    honey_glob_im = None
    honey_puddle_im = None

    f9_comps = charly_comps[9]
    f9_body_bb = f9_comps[0][1]
    glob_pts: list[tuple[int, int]] = []
    for pts, bb in f9_comps[1:]:
        if bb[0] > f9_body_bb[2] - 12 and len(pts) >= 80:
            glob_pts.extend(pts)
    if glob_pts:
        honey_glob_im, _ = _crop_points_image(charly_cells[9], glob_pts)
    else:
        # Frame 9's honey glob is attached to Bum-Bee's spray neck around x>=350, y in [156..218]
        glob_region = charly_cells[9].crop((350, 156, min(charly_cells[9].width, 415), 220))
        reg_comps = _isolated_components(glob_region)
        if reg_comps:
            honey_glob_im, _ = _crop_points_image(glob_region, reg_comps[0][0])
            # Close the cut left-hand spray neck into a rounded golden teardrop tail
            gpx = honey_glob_im.load()
            gw, gh = honey_glob_im.size
            outline_col = (191, 123, 52, 255)
            for gy in range(gh):
                for gx in range(min(4, gw)):
                    if gpx[gx, gy][3] > 10:
                        if gx == 0 or (gx < 2 and (gy < gh * 0.28 or gy > gh * 0.72)):
                            gpx[gx, gy] = (0, 0, 0, 0)
                        elif gx == 1 or (gx == 2 and (gy < gh * 0.35 or gy > gh * 0.65)):
                            gpx[gx, gy] = outline_col

    f11_comps = charly_comps[11]
    f11_body_bb = f11_comps[0][1]
    puddle_pts: list[tuple[int, int]] = []
    remove_f11_pts: set[tuple[int, int]] = set()
    for pts, bb in f11_comps[1:]:
        if bb[0] > f11_body_bb[2] - 8 and bb[3] >= f11_body_bb[3] - 24:
            puddle_pts.extend(pts)
            remove_f11_pts.update(pts)
    if puddle_pts:
        honey_puddle_im, _ = _crop_points_image(charly_cells[11], puddle_pts)
        # Strip the standalone puddle from Charly's attack_recover frame so it doesn't duplicate StickyHoneyPuddle
        c11_px = charly_cells[11].load()
        for px_x, px_y in remove_f11_pts:
            c11_px[px_x, px_y] = (0, 0, 0, 0)
        charly_comps[11] = _isolated_components(charly_cells[11])

    # Compute uniform scale from Charly Rows 1-2 (frames 0..7) targeting ~194px height in 256px cell
    stand_heights = []
    for idx in range(8):
        bb = charly_comps[idx][0][1]
        stand_heights.append(bb[3] - bb[1])
    charly_ref_h = statistics.median(stand_heights)
    charly_scale = 194.0 / charly_ref_h
    # Ensure widest frame fits within 244px
    for idx in range(16):
        bb = charly_cells[idx].getchannel("A").getbbox()
        if bb:
            charly_scale = min(charly_scale, 240.0 / max(1, bb[2] - bb[0]), 236.0 / max(1, bb[3] - bb[1]))

    charly_out = Image.new("RGBA", (cell_size * 4, cell_size * 4), (0, 0, 0, 0))
    baseline_y = 236
    for idx in range(16):
        r_idx = idx // 4
        c_idx = idx % 4
        cell = charly_cells[idx]
        full_bb = cell.getchannel("A").getbbox()
        if not full_bb:
            continue
        crop = cell.crop(full_bb)
        sw = max(1, round(crop.width * charly_scale))
        sh = max(1, round(crop.height * charly_scale))
        scaled = crop.resize((sw, sh), Image.Resampling.NEAREST)
        body_bb = charly_comps[idx][0][1]
        body_cx = ((body_bb[0] + body_bb[2]) * 0.5 - full_bb[0]) * charly_scale
        body_bottom = (body_bb[3] - full_bb[1]) * charly_scale
        dest_x = c_idx * cell_size + round(cell_size * 0.5 - body_cx)
        dest_x = max(c_idx * cell_size + 2, min((c_idx + 1) * cell_size - sw - 2, dest_x))
        if idx < 15:
            # Ground-aligned feet baseline for idle/walk/attack/hurt/dizzy
            dest_y = r_idx * cell_size + round(baseline_y - body_bottom)
            dest_y = max(r_idx * cell_size + 2, min((r_idx + 1) * cell_size - sh - 2, dest_y))
        else:
            # Center defeat sparkle poof
            dest_y = r_idx * cell_size + (cell_size - sh) // 2
        charly_out.paste(scaled, (dest_x, dest_y), scaled)

    charly_out_path = ART_DIR / "characters" / "Charly_And_Bum_Bee_Normalized.png"
    charly_out_path.parent.mkdir(parents=True, exist_ok=True)
    charly_out.save(charly_out_path)
    print(f"Saved {charly_out_path}: {charly_out.size[0]} x {charly_out.size[1]} (scale={charly_scale:.4f})")
    _maybe_apply_retro(charly_out_path, apply_retro)

    # Process Pollen Bee
    bee_im = Image.open(bee_src)
    bee_rects = detect_labeled_4x4_cells(bee_im)
    bee_cells = [flood_remove_cell_bg(bee_im.crop(rect)) for rect in bee_rects]
    bee_comps = [_isolated_components(c) for c in bee_cells]

    # Extract Pollen Glob (Frame 10) & Pollen Splash (Frame 11) from right-side detached components
    pollen_glob_im = None
    pollen_splash_im = None
    f10_body_bb = bee_comps[10][0][1]
    pglob_pts: list[tuple[int, int]] = []
    for pts, bb in bee_comps[10][1:]:
        if bb[0] > f10_body_bb[2] - 8 and len(pts) >= 60:
            pglob_pts.extend(pts)
    if pglob_pts:
        pollen_glob_im, _ = _crop_points_image(bee_cells[10], pglob_pts)
        b10_px = bee_cells[10].load()
        for px_x, px_y in pglob_pts:
            b10_px[px_x, px_y] = (0, 0, 0, 0)
        bee_comps[10] = _isolated_components(bee_cells[10])

    f11_body_cx = (bee_comps[11][0][1][0] + bee_comps[11][0][1][2]) * 0.5
    psplash_pts: list[tuple[int, int]] = []
    for pts, bb in bee_comps[11][1:]:
        if bb[0] > f11_body_cx and len(pts) >= 80:
            psplash_pts.extend(pts)
    if psplash_pts:
        pollen_splash_im, _ = _crop_points_image(bee_cells[11], psplash_pts)
        b11_px = bee_cells[11].load()
        for px_x, px_y in psplash_pts:
            b11_px[px_x, px_y] = (0, 0, 0, 0)
        bee_comps[11] = _isolated_components(bee_cells[11])

    bee_heights = []
    for idx in range(8):
        bb = bee_comps[idx][0][1]
        bee_heights.append(bb[3] - bb[1])
    bee_ref_h = statistics.median(bee_heights)
    bee_scale = 180.0 / bee_ref_h
    for idx in range(16):
        bb = bee_cells[idx].getchannel("A").getbbox()
        if bb:
            bee_scale = min(bee_scale, 236.0 / max(1, bb[2] - bb[0]), 236.0 / max(1, bb[3] - bb[1]))

    bee_out = Image.new("RGBA", (cell_size * 4, cell_size * 4), (0, 0, 0, 0))
    for idx in range(16):
        r_idx = idx // 4
        c_idx = idx % 4
        cell = bee_cells[idx]
        full_bb = cell.getchannel("A").getbbox()
        if not full_bb:
            continue
        crop = cell.crop(full_bb)
        sw = max(1, round(crop.width * bee_scale))
        sh = max(1, round(crop.height * bee_scale))
        scaled = crop.resize((sw, sh), Image.Resampling.NEAREST)
        body_bb = bee_comps[idx][0][1]
        body_cx = ((body_bb[0] + body_bb[2]) * 0.5 - full_bb[0]) * bee_scale
        body_cy = ((body_bb[1] + body_bb[3]) * 0.5 - full_bb[1]) * bee_scale
        dest_x = c_idx * cell_size + round(cell_size * 0.5 - body_cx)
        dest_y = r_idx * cell_size + round(cell_size * 0.5 - body_cy)
        dest_x = max(c_idx * cell_size + 2, min((c_idx + 1) * cell_size - sw - 2, dest_x))
        dest_y = max(r_idx * cell_size + 2, min((r_idx + 1) * cell_size - sh - 2, dest_y))
        bee_out.paste(scaled, (dest_x, dest_y), scaled)

    bee_out_path = ART_DIR / "characters" / "Pollen_Bee_Normalized.png"
    bee_out.save(bee_out_path)
    print(f"Saved {bee_out_path}: {bee_out.size[0]} x {bee_out.size[1]} (scale={bee_scale:.4f})")
    _maybe_apply_retro(bee_out_path, apply_retro)

    # Build 256x64 (4x1 @ 64x64) VFX sheet:
    # [0] honey glob, [1] sticky honey puddle, [2] pollen glob, [3] pollen splash
    vfx_out = Image.new("RGBA", (256, 64), (0, 0, 0, 0))
    vfx_sources = [
        (honey_glob_im, False),
        (honey_puddle_im, True),
        (pollen_glob_im, False),
        (pollen_splash_im, False),
    ]
    for idx, (src_im, bottom_align) in enumerate(vfx_sources):
        if src_im is None:
            raise ValueError(f"Failed to extract VFX cell {idx} from enemy spritesheets")
        tile = _pad_square_resize(src_im, target_size=64, pad=4, bottom_align=bottom_align)
        vfx_out.paste(tile, (idx * 64, 0), tile)
        print(f"  VFX cell[{idx}] extracted raw={src_im.size}")

    vfx_path = ART_DIR / "items" / "honey_pollen_vfx.png"
    vfx_path.parent.mkdir(parents=True, exist_ok=True)
    vfx_out.save(vfx_path)
    print(f"Saved {vfx_path}: {vfx_out.size[0]} x {vfx_out.size[1]}")


def _normalize_centered_4x4_sheet(
    cells: list[Image.Image],
    comps_per_cell: list[list[tuple[list[tuple[int, int]], tuple[int, int, int, int]]]],
    out_path: Path,
    target_body_h: float = 188.0,
    cell_size: int = 256,
) -> None:
    heights = [comps_per_cell[idx][0][1][3] - comps_per_cell[idx][0][1][1] for idx in range(8)]
    ref_h = statistics.median(heights)
    scale = target_body_h / max(1.0, ref_h)
    for idx in range(16):
        bb = cells[idx].getchannel("A").getbbox()
        if bb:
            scale = min(scale, (cell_size - 16.0) / max(1, bb[2] - bb[0]), (cell_size - 16.0) / max(1, bb[3] - bb[1]))

    out = Image.new("RGBA", (cell_size * 4, cell_size * 4), (0, 0, 0, 0))
    for idx in range(16):
        r_idx = idx // 4
        c_idx = idx % 4
        cell = cells[idx]
        full_bb = cell.getchannel("A").getbbox()
        if not full_bb:
            continue
        crop = cell.crop(full_bb)
        sw = max(1, round(crop.width * scale))
        sh = max(1, round(crop.height * scale))
        scaled = crop.resize((sw, sh), Image.Resampling.NEAREST)
        body_bb = full_bb if idx == 15 else comps_per_cell[idx][0][1]
        body_cx = ((body_bb[0] + body_bb[2]) * 0.5 - full_bb[0]) * scale
        body_cy = ((body_bb[1] + body_bb[3]) * 0.5 - full_bb[1]) * scale
        dest_x = c_idx * cell_size + round(cell_size * 0.5 - body_cx)
        dest_y = r_idx * cell_size + round(cell_size * 0.5 - body_cy)
        dest_x = max(c_idx * cell_size + 2, min((c_idx + 1) * cell_size - sw - 2, dest_x))
        dest_y = max(r_idx * cell_size + 2, min((r_idx + 1) * cell_size - sh - 2, dest_y))
        out.paste(scaled, (dest_x, dest_y), scaled)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    out.save(out_path)
    print(f"Saved {out_path}: {out.size[0]} x {out.size[1]} (scale={scale:.4f})")


def _strip_right_detached_comps(
    cell: Image.Image,
    comps: list[tuple[list[tuple[int, int]], tuple[int, int, int, int]]],
    x_threshold: int = 275,
) -> list[tuple[list[tuple[int, int]], tuple[int, int, int, int]]]:
    px = cell.load()
    for pts, bb in comps[1:]:
        if bb[0] >= x_threshold:
            for x, y in pts:
                px[x, y] = (0, 0, 0, 0)
    return _isolated_components(cell)


def process_water_twin_sheets(apply_retro: bool = True) -> None:
    """Crop, background-clean, and normalize Axle & Fif, Rose, and their VFX."""
    axle_src = RAW_DIR / "Axle_And_Fif_Spritesheet.jpg"
    rose_src = RAW_DIR / "Rose_Spritesheet.jpg"
    if not axle_src.exists() or not rose_src.exists():
        return

    axle_im = Image.open(axle_src)
    axle_rects = detect_labeled_4x4_cells(axle_im)
    axle_cells = [flood_remove_cell_bg(axle_im.crop(rect)) for rect in axle_rects]
    axle_comps = [_isolated_components(c) for c in axle_cells]

    # Extract Fif (stinky yellow fish + green stink lines from frame 9) & Zzz Sleep Cloud (frame 11)
    fif_pts: list[tuple[int, int]] = []
    for pts, bb in axle_comps[9][1:]:
        if bb[0] >= 315:
            fif_pts.extend(pts)
    fif_im, _ = _crop_points_image(axle_cells[9], fif_pts) if fif_pts else (None, None)

    sleep_pts: list[tuple[int, int]] = []
    for pts, bb in axle_comps[11][1:]:
        if bb[0] >= 280:
            sleep_pts.extend(pts)
    sleep_cloud_im, _ = _crop_points_image(axle_cells[11], sleep_pts) if sleep_pts else (None, None)

    for f_idx in (9, 10, 11):
        axle_comps[f_idx] = _strip_right_detached_comps(axle_cells[f_idx], axle_comps[f_idx], 275)

    axle_out_path = ART_DIR / "characters" / "Axle_And_Fif_Normalized.png"
    _normalize_centered_4x4_sheet(
        axle_cells,
        axle_comps,
        axle_out_path,
        target_body_h=188.0,
    )
    _maybe_apply_retro(axle_out_path, apply_retro)

    rose_im = Image.open(rose_src)
    rose_rects = detect_labeled_4x4_cells(rose_im)
    rose_cells = [flood_remove_cell_bg(rose_im.crop(rect)) for rect in rose_rects]
    rose_comps = [_isolated_components(c) for c in rose_cells]

    # Extract Spinning Rose (frame 9 comp 1), Stemmed Rose (frame 10 comp 1), Water-Petal Splash (frame 11)
    spin_rose_im, _ = _crop_points_image(rose_cells[9], rose_comps[9][1][0]) if len(rose_comps[9]) > 1 else (None, None)
    stem_rose_im, _ = _crop_points_image(rose_cells[10], rose_comps[10][1][0]) if len(rose_comps[10]) > 1 else (None, None)

    splash_pts: list[tuple[int, int]] = []
    for pts, bb in rose_comps[11][1:]:
        if bb[0] >= 275:
            splash_pts.extend(pts)
    rose_splash_im, _ = _crop_points_image(rose_cells[11], splash_pts) if splash_pts else (None, None)

    for f_idx in (9, 10, 11):
        rose_comps[f_idx] = _strip_right_detached_comps(rose_cells[f_idx], rose_comps[f_idx], 275)

    rose_out_path = ART_DIR / "characters" / "Rose_Normalized.png"
    _normalize_centered_4x4_sheet(
        rose_cells,
        rose_comps,
        rose_out_path,
        target_body_h=188.0,
    )
    _maybe_apply_retro(rose_out_path, apply_retro)

    # Save 320x64 (5x1 @ 64x64) VFX sheet:
    # [0] Fif fish, [1] Zzz sleep cloud, [2] Spinning pink rose, [3] Stemmed rose, [4] Rose splash
    vfx_out = Image.new("RGBA", (320, 64), (0, 0, 0, 0))
    vfx_sources = [fif_im, sleep_cloud_im, spin_rose_im, stem_rose_im, rose_splash_im]
    for idx, src_im in enumerate(vfx_sources):
        if src_im is None:
            raise ValueError(f"Failed to extract water twin VFX cell {idx}")
        tile = _pad_square_resize(src_im, target_size=64, pad=4, bottom_align=False)
        vfx_out.paste(tile, (idx * 64, 0), tile)
        print(f"  Water Twin VFX cell[{idx}] extracted raw={src_im.size}")

    vfx_path = ART_DIR / "items" / "water_twins_vfx.png"
    vfx_path.parent.mkdir(parents=True, exist_ok=True)
    vfx_out.save(vfx_path)
    print(f"Saved {vfx_path}: {vfx_out.size[0]} x {vfx_out.size[1]}")


def _normalize_grounded_4x4_sheet(
    cells: list[Image.Image],
    comps_per_cell: list[list[tuple[list[tuple[int, int]], tuple[int, int, int, int]]]],
    out_path: Path,
    target_body_h: float = 196.0,
    baseline_y: int = 236,
    cell_size: int = 256,
) -> None:
    heights = [comps_per_cell[idx][0][1][3] - comps_per_cell[idx][0][1][1] for idx in range(8)]
    ref_h = statistics.median(heights)
    scale = target_body_h / max(1.0, ref_h)
    for idx in range(16):
        bb = cells[idx].getchannel("A").getbbox()
        if bb:
            scale = min(scale, (cell_size - 16.0) / max(1, bb[2] - bb[0]), (cell_size - 16.0) / max(1, bb[3] - bb[1]))

    out = Image.new("RGBA", (cell_size * 4, cell_size * 4), (0, 0, 0, 0))
    for idx in range(16):
        r_idx = idx // 4
        c_idx = idx % 4
        cell = cells[idx]
        full_bb = cell.getchannel("A").getbbox()
        if not full_bb:
            continue
        crop = cell.crop(full_bb)
        sw = max(1, round(crop.width * scale))
        sh = max(1, round(crop.height * scale))
        scaled = crop.resize((sw, sh), Image.Resampling.NEAREST)
        body_bb = comps_per_cell[idx][0][1]
        body_cx = ((body_bb[0] + body_bb[2]) * 0.5 - full_bb[0]) * scale
        body_bottom = (body_bb[3] - full_bb[1]) * scale
        dest_x = c_idx * cell_size + round(cell_size * 0.5 - body_cx)
        dest_x = max(c_idx * cell_size + 2, min((c_idx + 1) * cell_size - sw - 2, dest_x))
        if idx < 15:
            dest_y = r_idx * cell_size + round(baseline_y - body_bottom)
            dest_y = max(r_idx * cell_size + 2, min((r_idx + 1) * cell_size - sh - 2, dest_y))
        else:
            dest_y = r_idx * cell_size + (cell_size - sh) // 2
        out.paste(scaled, (dest_x, dest_y), scaled)

    out_path.parent.mkdir(parents=True, exist_ok=True)
    out.save(out_path)
    print(f"Saved {out_path}: {out.size[0]} x {out.size[1]} (scale={scale:.4f})")


def _draw_christmas_vfx_sheet(out_path: Path) -> None:
    """Synthesize crisp 256x64 (4x1 @ 64x64) pixel-art VFX sheet (16x16 nearest-scaled 4x)."""
    def parse_grid(rows: list[str], pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
        im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        px = im.load()
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch in pal:
                    px[x, y] = pal[ch]
        return im.resize((64, 64), Image.Resampling.NEAREST)

    T = (0, 0, 0, 0)
    # Cell 0: Frosty Snowball
    snow_pal = {
        ".": T,
        "o": (46, 62, 108, 255),
        "b": (146, 200, 238, 255),
        "l": (212, 240, 255, 255),
        "w": (255, 255, 255, 255),
    }
    snowball = parse_grid([
        "................",
        "................",
        "......oooo......",
        "....oowwwwo.....",
        "...owwwllwwo....",
        "..owwllllllwo...",
        "..owllbblllwo...",
        "..ollbbbbllbo...",
        "..obbbbbbbbbo...",
        "...obbbbbbbo....",
        "....oobbboo.....",
        "......oooo......",
        "................",
        "................",
        "................",
        "................",
    ], snow_pal)

    # Cell 1: Snowball Splash Puff
    puff = parse_grid([
        "..w........w....",
        "..o..ooo...o..w.",
        "....ollwo....l..",
        ".ooowllwwooo....",
        "owwllllllllwo.o.",
        "owllwwllwwlwo...",
        ".owllbbllbbwo...",
        "..obbbwwbbbo..w.",
        "...o..oo..o..l..",
        "..l..w..w..o....",
        "....o..o..l..w..",
        ".w..............",
        "................",
        "................",
        "................",
        "................",
    ], snow_pal)

    # Cell 2: Golden-Red Jingle Ornament Bomb
    orn_pal = {
        ".": T,
        "o": (56, 24, 42, 255),
        "g": (232, 174, 46, 255),
        "y": (255, 238, 128, 255),
        "r": (208, 42, 66, 255),
        "d": (148, 24, 52, 255),
        "p": (255, 134, 156, 255),
        "w": (255, 248, 238, 255),
    }
    ornament = parse_grid([
        ".......oo.......",
        "......oyyo......",
        "......oggo......",
        ".....oooooo.....",
        "...oorrwwrroo...",
        "..orrpwrrrdrro..",
        "..orrrryyrrdro..",
        "..oyyryyyyrdyo..",
        "..odrrryyrrddo..",
        "...odrrrrrrdo...",
        "....oddddddo....",
        ".....oooooo.....",
        "................",
        "................",
        "................",
        "................",
    ], orn_pal)

    # Cell 3: Festive Sparkle Burst (gold, crimson & mint-ice stars)
    spk_pal = {
        ".": T,
        "y": (255, 236, 110, 255),
        "w": (255, 252, 230, 255),
        "r": (255, 102, 132, 255),
        "c": (132, 240, 255, 255),
    }
    burst = parse_grid([
        ".......y........",
        "..c....y....r...",
        ".cwc..ywy..rwr..",
        "..c...ywy...r...",
        ".....ywwyy......",
        "..yyyywwwwyyy...",
        "...y..ywy..y....",
        "......ywy.......",
        "...r...y...c....",
        "..rwr..y..cwc...",
        "...r.......c....",
        "......ywy.......",
        ".......y........",
        "................",
        "................",
        "................",
    ], spk_pal)

    # Cell 4: Mischief Coal Gift Bomb (dark plum-crimson present with neon-green ribbon & fizzing fuse)
    coal_pal = {
        ".": T,
        "o": (34, 18, 38, 255),
        "d": (82, 22, 54, 255),
        "r": (132, 32, 68, 255),
        "p": (176, 56, 92, 255),
        "g": (84, 212, 72, 255),
        "l": (166, 255, 118, 255),
        "y": (255, 240, 112, 255),
        "w": (255, 255, 232, 255),
    }
    coal_bomb = parse_grid([
        ".........w.y....",
        "........ywy.....",
        ".......o.o......",
        ".....ol.l.lo....",
        "....ogllgglgo...",
        "...ooooooooooo..",
        "...opplglggdgo..",
        "...ooooooooooo..",
        "...orprgrgrdro..",
        "...orrllgllldo..",
        "...orprgrgrdro..",
        "...oddrgrgrddo..",
        "...odddgrgdddo..",
        "....ooooooooo...",
        "................",
        "................",
    ], coal_pal)

    # Cell 5: Soot & Holiday Sparkle Blast
    soot_pal = {
        ".": T,
        "o": (38, 28, 48, 255),
        "s": (74, 58, 92, 255),
        "m": (118, 98, 138, 255),
        "g": (116, 244, 118, 255),
        "y": (255, 234, 96, 255),
        "w": (255, 252, 230, 255),
        "r": (255, 88, 116, 255),
    }
    soot_blast = parse_grid([
        "..g........y....",
        ".gwg..ooo..ywy..",
        "..g..osmso..y...",
        "...oosmmmsoo....",
        "..osmmwsmmmso.r.",
        ".osmwsswssmmorwr",
        ".osmsmmgmmmsso..",
        ".ossmggwgmmso...",
        "..ossmsmsmmso...",
        "...ossssssso.g..",
        "....ooossoo.gwg.",
        "..y...ooo....g..",
        ".ywy............",
        "..y.............",
        "................",
        "................",
    ], soot_pal)

    out = Image.new("RGBA", (384, 64), (0, 0, 0, 0))
    for i, tile in enumerate((snowball, puff, ornament, burst, coal_bomb, soot_blast)):
        out.paste(tile, (i * 64, 0), tile)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    out.save(out_path)
    print(f"Saved {out_path}: {out.size[0]} x {out.size[1]}")


def process_christmas_sheets(apply_retro: bool = True) -> None:
    """Clean and normalize Christmas character & boss 4x4 sheets."""
    specs = [
        ("Frosty_Snowman_Spritesheet.jpg", "Frosty_Snowman_Normalized.png", True, 198.0),
        ("Gingerbread_Guard_Spritesheet.jpg", "Gingerbread_Guard_Normalized.png", True, 198.0),
        ("Jingle_Owl_Spritesheet.jpg", "Jingle_Owl_Normalized.png", False, 184.0),
        ("Slide_Penguin_Spritesheet.jpg", "Slide_Penguin_Normalized.png", True, 188.0),
        ("Frosty_Seal_Spritesheet.jpg", "Frosty_Seal_Normalized.png", False, 186.0),
        ("Holiday_Grinch_Spritesheet.jpg", "Holiday_Grinch_Normalized.png", True, 212.0),
    ]
    for raw_name, out_name, grounded, target_h in specs:
        src = RAW_DIR / raw_name
        if not src.exists():
            continue
        im = Image.open(src).convert("RGB")
        cw = im.width // 4
        ch = im.height // 4
        cells = []
        comps = []
        for r in range(4):
            for c in range(4):
                crop = im.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
                cleaned = flood_remove_cell_bg(crop)
                cells.append(cleaned)
                comps.append(_isolated_components(cleaned))

        # Strip detached projectile blobs on frame 9
        if raw_name in ("Frosty_Snowman_Spritesheet.jpg", "Frosty_Seal_Spritesheet.jpg", "Holiday_Grinch_Spritesheet.jpg"):
            f9_bb = comps[9][0][1]
            px = cells[9].load()
            for pts, bb in comps[9][1:]:
                if bb[0] > f9_bb[2] - 4:
                    for x, y in pts:
                        px[x, y] = (0, 0, 0, 0)
            comps[9] = _isolated_components(cells[9])
        elif raw_name == "Jingle_Owl_Spritesheet.jpg":
            f9_bb = comps[9][0][1]
            px = cells[9].load()
            for pts, bb in comps[9][1:]:
                if bb[1] > f9_bb[3] - 20:
                    for x, y in pts:
                        px[x, y] = (0, 0, 0, 0)
            comps[9] = _isolated_components(cells[9])

        out_path = ART_DIR / "characters" / out_name
        if grounded:
            _normalize_grounded_4x4_sheet(cells, comps, out_path, target_body_h=target_h)
        else:
            _normalize_centered_4x4_sheet(cells, comps, out_path, target_body_h=target_h)
        _maybe_apply_retro(out_path, apply_retro)

    _draw_christmas_vfx_sheet(ART_DIR / "items" / "christmas_vfx.png")


def process_parallax(src_path: Path) -> None:
    im = Image.open(src_path).convert("RGB")
    bg = sample_corner_bg(im)
    w, _ = im.size
    out_dir = ART_DIR / "world"
    out_dir.mkdir(parents=True, exist_ok=True)

    for filename, (y0, y1) in PARALLAX_BANDS.items():
        strip = im.crop((0, y0, w, y1))
        sw, sh = strip.size
        out_path = out_dir / filename
        if filename == "bg_sky.png":
            # Keep sky gradient opaque; remove only 1px outer border if grey
            rgba = strip.convert("RGBA")
        else:
            # Flood-fill grey sky/gaps from top and left/right edges
            seeds = [(x, 0) for x in range(sw)]
            for y in range(sh):
                seeds.append((0, y))
                seeds.append((sw - 1, y))
            rgba = flood_remove_bg(
                strip,
                bg,
                seed_points=seeds,
                remove_enclosed_holes=True,
                require_dark_outline_for_holes=(filename != "bg_forest.png"),
            )
        rgba.save(out_path)
        print(f"Saved {out_path}: {rgba.size[0]} x {rgba.size[1]}")

    extract_sky_and_clouds(out_dir / "bg_sky.png", out_dir)


def extract_sky_and_clouds(sky_path: Path, out_dir: Path) -> None:
    """Split bg_sky.png into a pure vertical gradient plus far/near transparent cloud layers."""
    im = Image.open(sky_path).convert("RGB")
    w, h = im.size
    px = im.load()

    sky_rows: list[tuple[int, int, int]] = []
    grad_im = Image.new("RGBA", (w, h), (0, 0, 0, 255))
    gpx = grad_im.load()
    for y in range(h):
        rs = sorted(px[x, y][0] for x in range(w))
        gs = sorted(px[x, y][1] for x in range(w))
        bs = sorted(px[x, y][2] for x in range(w))
        sr, sg, sb = rs[w // 4], gs[w // 4], bs[w // 4]
        sky_rows.append((sr, sg, sb))
        for x in range(w):
            gpx[x, y] = (sr, sg, sb, 255)
    grad_path = out_dir / "bg_sky_gradient.png"
    grad_im.save(grad_path)

    # Identify cloud pixels by difference from the row's sky color.
    mask = [[False] * w for _ in range(h)]
    for y in range(h):
        sr, sg, sb = sky_rows[y]
        for x in range(w):
            r, g, b = px[x, y]
            if abs(r - sr) + abs(g - sg) + abs(b - sb) > 18:
                mask[y][x] = True

    vis = [[False] * w for _ in range(h)]
    clouds: list[tuple[list[tuple[int, int]], tuple[int, int, int, int]]] = []
    for y in range(h):
        for x in range(w):
            if not mask[y][x] or vis[y][x]:
                continue
            q = deque([(x, y)])
            vis[y][x] = True
            pts: list[tuple[int, int]] = []
            minx = maxx = x
            miny = maxy = y
            while q:
                cx, cy = q.popleft()
                pts.append((cx, cy))
                minx = min(minx, cx)
                maxx = max(maxx, cx)
                miny = min(miny, cy)
                maxy = max(maxy, cy)
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h and mask[ny][nx] and not vis[ny][nx]:
                        vis[ny][nx] = True
                        q.append((nx, ny))
            if len(pts) >= 100:
                clouds.append((pts, (minx, miny, maxx + 1, maxy + 1)))

    # Merge horizontal seam-wrapping pairs (touching x=0 and x=w-1 with overlapping Y spans).
    left_touch = [i for i, (_, bb) in enumerate(clouds) if bb[0] == 0]
    right_touch = [i for i, (_, bb) in enumerate(clouds) if bb[2] == w]
    merged_groups: list[list[int]] = []
    used: set[int] = set()
    for li in left_touch:
        _, lbb = clouds[li]
        for ri in right_touch:
            if ri in used or ri == li:
                continue
            _, rbb = clouds[ri]
            if min(lbb[3], rbb[3]) - max(lbb[1], rbb[1]) > 10:
                merged_groups.append([li, ri])
                used.add(li)
                used.add(ri)
                break
    for i in range(len(clouds)):
        if i not in used:
            merged_groups.append([i])

    # Partition upper/smaller clouds into far layer and lower/larger clouds into near layer.
    far_im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    near_im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    fpx = far_im.load()
    npx = near_im.load()
    for group in merged_groups:
        min_y = min(clouds[idx][1][1] for idx in group)
        max_y = max(clouds[idx][1][3] for idx in group)
        mid_y = (min_y + max_y) * 0.5
        # Wrap-cloud A (y~72..133), small upper-left (y~33..71), upper-right (y~16..83), mid-right small (y~130..167) -> far
        min_x = min(clouds[idx][1][0] for idx in group)
        is_far = (mid_y < 110.0 and min_x != 173) or (min_x == 694)
        dest_px = fpx if is_far else npx
        for idx in group:
            for cx, cy in clouds[idx][0]:
                r, g, b = px[cx, cy]
                dest_px[cx, cy] = (r, g, b, 255)

    far_path = out_dir / "bg_clouds_far.png"
    near_path = out_dir / "bg_clouds_near.png"
    far_im.save(far_path)
    near_im.save(near_path)
    print(f"Saved {grad_path}, {far_path}, {near_path} ({w} x {h})")


def _extract_major_components(alpha: Image.Image, min_pixels: int = 400):
    """Extract 8-connected opaque components partitioned into major bodies and minor VFX."""
    w, h = alpha.size
    apx = alpha.load()
    vis = [[False] * w for _ in range(h)]
    major: list[tuple[list[tuple[int, int]], tuple[int, int, int, int]]] = []
    minor: list[tuple[list[tuple[int, int]], tuple[int, int, int, int]]] = []

    for y in range(h):
        for x in range(w):
            if apx[x, y] <= 10 or vis[y][x]:
                continue
            q = deque([(x, y)])
            vis[y][x] = True
            pts: list[tuple[int, int]] = []
            minx = maxx = x
            miny = maxy = y
            while q:
                cx, cy = q.popleft()
                pts.append((cx, cy))
                if cx < minx:
                    minx = cx
                if cx > maxx:
                    maxx = cx
                if cy < miny:
                    miny = cy
                if cy > maxy:
                    maxy = cy
                for dx, dy in (
                    (1, 0), (-1, 0), (0, 1), (0, -1),
                    (1, 1), (-1, 1), (1, -1), (-1, -1),
                ):
                    nx, ny = cx + dx, cy + dy
                    if 0 <= nx < w and 0 <= ny < h and not vis[ny][nx] and apx[nx, ny] > 10:
                        vis[ny][nx] = True
                        q.append((nx, ny))
            bb = (minx, miny, maxx + 1, maxy + 1)
            if len(pts) >= min_pixels:
                major.append((pts, bb))
            else:
                minor.append((pts, bb))
    return major, minor


def normalize_crawl_sheet(
    src_path: Path,
    ref_locomotion_path: Path,
    out_path: Path,
) -> None:
    """Slice 4x4 crawl sheet via 2D connected components, match standing scale & align floor baseline."""
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    alpha = im.getchannel("A")
    major, minor = _extract_major_components(alpha, min_pixels=400)
    if len(major) != 16:
        raise ValueError(f"Expected 16 major sprite components in {src_path.name}, got {len(major)}")

    # Sort into 4 visual rows (via vertical midpoint gap grouping) then left-to-right X.
    major.sort(key=lambda c: (c[1][1] + c[1][3]) * 0.5)
    rows: list[list[tuple[list[tuple[int, int]], tuple[int, int, int, int]]]] = []
    for r in range(4):
        row_slice = major[r * 4 : (r + 1) * 4]
        row_slice.sort(key=lambda c: (c[1][0] + c[1][2]) * 0.5)
        rows.append(row_slice)

    ordered: list[tuple[int, int, list[tuple[int, int]], tuple[int, int, int, int]]] = []
    for r_idx in range(4):
        for c_idx in range(4):
            pts, bb = rows[r_idx][c_idx]
            ordered.append((r_idx, c_idx, pts, bb))

    # Attach minor detached sparkles/VFX using actual nearest major silhouette pixel
    # (not bounding-box corner, so sparkles beside another sprite's tall head still stick to the wand).
    attached_pts: list[list[tuple[int, int]]] = [list(item[2]) for item in ordered]
    sampled_major: list[list[tuple[int, int]]] = [item[2][::4] for item in ordered]
    for mpts, mbb in minor:
        mcx = (mbb[0] + mbb[2]) * 0.5
        mcy = (mbb[1] + mbb[3]) * 0.5
        best_idx = 0
        best_d2 = float("inf")
        for idx, spts in enumerate(sampled_major):
            for px_x, px_y in spts:
                dx = px_x - mcx
                dy = px_y - mcy
                d2 = dx * dx + dy * dy
                if d2 < best_d2:
                    best_d2 = d2
                    best_idx = idx
        attached_pts[best_idx].extend(mpts)

    # Match standing Emily height in locomotion frame 0 (`loco[0]`) to `crawl[0]`.
    ref = Image.open(ref_locomotion_path).convert("RGBA")
    ref_cell_w = ref.width // 4
    ref_cell_h = ref.height // 4
    ref_cell0_bbox = ref.crop((0, 0, ref_cell_w, ref_cell_h)).getchannel("A").getbbox()
    ref_stand_h = (ref_cell0_bbox[3] - ref_cell0_bbox[1]) if ref_cell0_bbox else 252
    ref_floor_y = (ref_cell0_bbox[3] - 1) if ref_cell0_bbox else (ref_cell_h - 1)

    crawl_stand_bb = ordered[0][3]
    crawl_stand_h = crawl_stand_bb[3] - crawl_stand_bb[1]
    scale_factor = float(ref_stand_h) / float(crawl_stand_h)

    # Build isolated frame sprites, then scale by scale_factor using NEAREST for crisp pixel art.
    src_px = im.load()
    prepared: list[tuple[int, int, Image.Image, float]] = []
    max_scaled_w = 0
    max_scaled_h = 0
    for idx, (r_idx, c_idx, _body_pts, body_bb) in enumerate(ordered):
        all_pts = attached_pts[idx]
        minx = min(p[0] for p in all_pts)
        miny = min(p[1] for p in all_pts)
        maxx = max(p[0] for p in all_pts) + 1
        maxy = max(p[1] for p in all_pts) + 1
        frame_im = Image.new("RGBA", (maxx - minx, maxy - miny), (0, 0, 0, 0))
        fpx = frame_im.load()
        for px_x, px_y in all_pts:
            fpx[px_x - minx, px_y - miny] = src_px[px_x, px_y]

        sw = max(1, round(frame_im.width * scale_factor))
        sh = max(1, round(frame_im.height * scale_factor))
        scaled = frame_im.resize((sw, sh), Image.Resampling.NEAREST)
        # Anchor horizontally by body center (ignoring trailing detached sparkles)
        body_center_in_crop = ((body_bb[0] + body_bb[2]) * 0.5 - minx) * scale_factor
        max_scaled_w = max(max_scaled_w, sw + int(abs(sw * 0.5 - body_center_in_crop) * 2))
        max_scaled_h = max(max_scaled_h, sh)
        prepared.append((r_idx, c_idx, scaled, body_center_in_crop))

    cell_w = max(ref_cell_w, max_scaled_w + 16)
    cell_w = ((cell_w + 3) // 4) * 4
    cell_h = max(ref_cell_h, max_scaled_h + 16)
    cell_h = ((cell_h + 3) // 4) * 4
    out = Image.new("RGBA", (cell_w * 4, cell_h * 4), (0, 0, 0, 0))
    baseline_in_cell = ref_floor_y + (cell_h - ref_cell_h)

    print(
        f"Normalizing crawl sheet {src_path.name}: raw={w}x{h}, "
        f"scale={scale_factor:.4f} (stand {crawl_stand_h}px -> {ref_stand_h}px), "
        f"ref_floor_y={ref_floor_y}, out_cell={cell_w}x{cell_h}"
    )
    for idx, (r_idx, c_idx, scaled, body_cx) in enumerate(prepared):
        sw, sh = scaled.size
        dest_x = c_idx * cell_w + round(cell_w * 0.5 - body_cx)
        dest_x = max(c_idx * cell_w, min((c_idx + 1) * cell_w - sw, dest_x))
        dest_y = r_idx * cell_h + (baseline_in_cell + 1 - sh)
        out.paste(scaled, (dest_x, dest_y), scaled)
        print(
            f"  frame[{idx:2d}] (r{r_idx},c{c_idx}): body_bb={ordered[idx][3]} "
            f"scaled={sw}x{sh} -> ({dest_x - c_idx * cell_w}, {dest_y - r_idx * cell_h})"
        )

    out.save(out_path)
    print(f"Saved {out_path}: {out.size[0]} x {out.size[1]} (4x4 cell: {cell_w} x {cell_h})")


def normalize_action_sheet(
    src_path: Path,
    ref_locomotion_path: Path,
    out_path: Path,
) -> None:
    """Slice 4x4 action moveset sheet, match locomotion scale, and align foot baseline."""
    im = Image.open(src_path).convert("RGBA")
    w, h = im.size
    alpha = im.getchannel("A")
    major, minor = _extract_major_components(alpha, min_pixels=15000)
    if len(major) != 16:
        raise ValueError(f"Expected 16 major sprite components in {src_path.name}, got {len(major)}")

    major.sort(key=lambda c: (c[1][1] + c[1][3]) * 0.5)
    rows = []
    for r in range(4):
        row_slice = major[r * 4 : (r + 1) * 4]
        row_slice.sort(key=lambda c: (c[1][0] + c[1][2]) * 0.5)
        rows.append(row_slice)

    ordered = []
    for r_idx in range(4):
        for c_idx in range(4):
            pts, bb = rows[r_idx][c_idx]
            ordered.append((r_idx, c_idx, pts, bb))

    attached_pts: list[list[tuple[int, int]]] = [list(item[2]) for item in ordered]
    sampled_major: list[list[tuple[int, int]]] = [item[2][::6] for item in ordered]
    for mpts, mbb in minor:
        mcx = (mbb[0] + mbb[2]) * 0.5
        mcy = (mbb[1] + mbb[3]) * 0.5
        best_idx = 0
        best_d2 = float("inf")
        for idx, spts in enumerate(sampled_major):
            for px_x, px_y in spts:
                dx = px_x - mcx
                dy = px_y - mcy
                d2 = dx * dx + dy * dy
                if d2 < best_d2:
                    best_d2 = d2
                    best_idx = idx
        attached_pts[best_idx].extend(mpts)

    ref = Image.open(ref_locomotion_path).convert("RGBA")
    ref_cell_w = ref.width // 4
    ref_cell_h = ref.height // 4
    ref_cell0_bbox = ref.crop((0, 0, ref_cell_w, ref_cell_h)).getchannel("A").getbbox()
    ref_stand_h = (ref_cell0_bbox[3] - ref_cell0_bbox[1]) if ref_cell0_bbox else 252

    # Upright reference frames: frame 4 (wall_grab) & frame 14 (flutter_hover)
    h4 = ordered[4][3][3] - ordered[4][3][1]
    h14 = ordered[14][3][3] - ordered[14][3][1]
    mean_upright_h = (h4 + h14) * 0.5
    scale_factor = float(ref_stand_h) / mean_upright_h

    src_px = im.load()
    prepared = []
    max_half_w = ref_cell_w * 0.5
    for idx, (r_idx, c_idx, _body_pts, body_bb) in enumerate(ordered):
        all_pts = attached_pts[idx]
        minx = min(p[0] for p in all_pts)
        miny = min(p[1] for p in all_pts)
        maxx = max(p[0] for p in all_pts) + 1
        maxy = max(p[1] for p in all_pts) + 1
        frame_im = Image.new("RGBA", (maxx - minx, maxy - miny), (0, 0, 0, 0))
        fpx = frame_im.load()
        for px_x, px_y in all_pts:
            fpx[px_x - minx, px_y - miny] = src_px[px_x, px_y]

        sw = max(1, round(frame_im.width * scale_factor))
        sh = max(1, round(frame_im.height * scale_factor))
        scaled = frame_im.resize((sw, sh), Image.Resampling.NEAREST)
        body_cx = ((body_bb[0] + body_bb[2]) * 0.5 - minx) * scale_factor
        body_bottom = (body_bb[3] - 1 - miny) * scale_factor
        max_half_w = max(max_half_w, body_cx, sw - body_cx)
        prepared.append((r_idx, c_idx, scaled, body_cx, body_bottom))

    cell_w = max(ref_cell_w, int(max_half_w * 2) + 16)
    cell_w = ((cell_w + 3) // 4) * 4
    cell_h = 348
    baseline_in_cell = 304
    out = Image.new("RGBA", (cell_w * 4, cell_h * 4), (0, 0, 0, 0))
    recommended_offset_y = 98.0 - (baseline_in_cell - cell_h * 0.5)

    print(
        f"Normalizing action sheet {src_path.name}: raw={w}x{h}, "
        f"scale={scale_factor:.4f} (upright {mean_upright_h:.1f}px -> {ref_stand_h}px), "
        f"cell={cell_w}x{cell_h}, baseline={baseline_in_cell}, recommended_offset_y={recommended_offset_y:.1f}"
    )
    for idx, (r_idx, c_idx, scaled, body_cx, body_bottom) in enumerate(prepared):
        sw, sh = scaled.size
        dest_x = c_idx * cell_w + round(cell_w * 0.5 - body_cx)
        dest_x = max(c_idx * cell_w, min((c_idx + 1) * cell_w - sw, dest_x))
        dest_y = r_idx * cell_h + round(baseline_in_cell - body_bottom)
        dest_y = max(r_idx * cell_h, min((r_idx + 1) * cell_h - sh, dest_y))
        out.paste(scaled, (dest_x, dest_y), scaled)
        print(
            f"  frame[{idx:2d}] (r{r_idx},c{c_idx}): body_bb={ordered[idx][3]} "
            f"scaled={sw}x{sh} -> ({dest_x - c_idx * cell_w}, {dest_y - r_idx * cell_h})"
        )

    out.save(out_path)
    print(f"Saved {out_path}: {out.size[0]} x {out.size[1]} (4x4 cell: {cell_w} x {cell_h})")


def clean_powerups_sheet(src_path: Path, out_path: Path) -> None:
    """Remove grey bg on 4x4 powerups sheet while hollowing Row 3 bubble interiors (8, 9, 10)."""
    im = Image.open(src_path).convert("RGB")
    w, h = im.size
    bg = sample_corner_bg(im)
    cell_w = w // 4
    cell_h = h // 4

    seeds: list[tuple[int, int]] = []
    for x in range(w):
        seeds.append((x, 0))
        seeds.append((x, h - 1))
    for y in range(1, h - 1):
        seeds.append((0, y))
        seeds.append((w - 1, y))
    # Frames 8, 9, 10 (row=2, col=0..2) and frame 13 (row=3, col=1) are hollow rings with enclosed grey interiors.
    for col in range(3):
        seeds.append((col * cell_w + cell_w // 2, 2 * cell_h + cell_h // 2))
    seeds.append((1 * cell_w + cell_w // 2, 3 * cell_h + cell_h // 2))

    cleaned = flood_remove_bg(
        im,
        bg,
        seed_points=seeds,
        remove_enclosed_holes=False,
    )
    out_path.parent.mkdir(parents=True, exist_ok=True)
    cleaned.save(out_path)
    print(f"Saved {out_path}: {cleaned.size[0]} x {cleaned.size[1]} (4x4 cell: {cell_w} x {cell_h})")


def retro_pixelize_4x4_sheet(
    sheet_path: Path,
    grid_px: int = 44,
    max_colors: int = 16,
    dark_thresh: float = 0.35,
    outline_poof: bool = False,
) -> Image.Image:
    """Pixel-lock a normalized 4x4 RGBA sheet to Emily's chunky retro style."""
    import numpy as np

    im = Image.open(sheet_path).convert("RGBA")
    w, h = im.size
    cw, ch = w // 4, h // 4
    arr = np.array(im)

    grids: list[np.ndarray] = []
    ink_masks: list[np.ndarray] = []
    all_fill_rgb: list[np.ndarray] = []

    for idx in range(16):
        r_idx = idx // 4
        c_idx = idx % 4
        cell = arr[r_idx * ch : (r_idx + 1) * ch, c_idx * cw : (c_idx + 1) * cw]
        g = np.zeros((grid_px, grid_px, 4), dtype=np.uint8)
        ink = np.zeros((grid_px, grid_px), dtype=bool)
        for gy in range(grid_px):
            y0 = (gy * ch) // grid_px
            y1 = max(y0 + 1, ((gy + 1) * ch) // grid_px)
            for gx in range(grid_px):
                x0 = (gx * cw) // grid_px
                x1 = max(x0 + 1, ((gx + 1) * cw) // grid_px)
                blk = cell[y0:y1, x0:x1]
                op = blk[:, :, 3] > 160
                if op.mean() < 0.42:
                    continue
                rgb = blk[op][:, :3]
                dark = rgb.max(axis=1) < 62
                if dark.mean() >= dark_thresh:
                    g[gy, gx] = (0, 0, 0, 255)
                    ink[gy, gx] = True
                else:
                    non_dark = rgb[~dark] if np.any(~dark) else rgb
                    med = np.median(non_dark, axis=0)
                    g[gy, gx] = (int(med[0]), int(med[1]), int(med[2]), 255)
                    all_fill_rgb.append(med.astype(np.uint8))
        grids.append(g)
        ink_masks.append(ink)

    # Quantize fill pixels globally (zero dither); MEDIANCUT for rich rainbow palettes (>=20), FASTOCTREE for small accent sheets
    if all_fill_rgb:
        strip_rgb = np.array(all_fill_rgb, dtype=np.uint8).reshape(1, -1, 3)
        q_method = Image.Quantize.MEDIANCUT if max_colors >= 20 else Image.Quantize.FASTOCTREE
        q_im = Image.fromarray(strip_rgb, mode="RGB").quantize(
            colors=max_colors,
            method=q_method,
            dither=Image.Dither.NONE,
        ).convert("RGB")
        q_arr = np.array(q_im)[0]
        cursor = 0
        for idx in range(16):
            g = grids[idx]
            ink = ink_masks[idx]
            for gy in range(grid_px):
                for gx in range(grid_px):
                    if g[gy, gx, 3] == 255 and not ink[gy, gx]:
                        c = q_arr[cursor]
                        cursor += 1
                        g[gy, gx, 0] = c[0]
                        g[gy, gx, 1] = c[1]
                        g[gy, gx, 2] = c[2]

    # Remove isolated 1-pixel stray specks & snap outer silhouette to pure black #000000
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    for idx in range(16):
        g = grids[idx]
        opaque = g[:, :, 3] > 0
        if idx < 15:
            # Remove single floating specks with zero opaque 4-neighbors
            cleaned = opaque.copy()
            for gy in range(grid_px):
                for gx in range(grid_px):
                    if not opaque[gy, gx]:
                        continue
                    nb = 0
                    if gy > 0 and opaque[gy - 1, gx]:
                        nb += 1
                    if gy < grid_px - 1 and opaque[gy + 1, gx]:
                        nb += 1
                    if gx > 0 and opaque[gy, gx - 1]:
                        nb += 1
                    if gx < grid_px - 1 and opaque[gy, gx + 1]:
                        nb += 1
                    if nb == 0:
                        cleaned[gy, gx] = False
                        g[gy, gx] = (0, 0, 0, 0)
            opaque = cleaned

        if idx < 15 or outline_poof:
            for gy in range(grid_px):
                for gx in range(grid_px):
                    if not opaque[gy, gx]:
                        continue
                    edge = (
                        gy == 0
                        or gy == grid_px - 1
                        or gx == 0
                        or gx == grid_px - 1
                        or not opaque[gy - 1, gx]
                        or not opaque[gy + 1, gx]
                        or not opaque[gy, gx - 1]
                        or not opaque[gy, gx + 1]
                    )
                    if edge:
                        g[gy, gx] = (0, 0, 0, 255)

        cell_im = Image.fromarray(g, mode="RGBA").resize((cw, ch), Image.Resampling.NEAREST)
        r_idx = idx // 4
        c_idx = idx % 4
        out.paste(cell_im, (c_idx * cw, r_idx * ch))
    return out


RETRO_SPECS: dict[str, tuple[int, int]] = {
    "Jingle_Owl_Normalized.png": (34, 14),
    "Slide_Penguin_Normalized.png": (34, 14),
    "Pollen_Bee_Normalized.png": (36, 14),
    "Charly_And_Bum_Bee_Normalized.png": (44, 16),
    "Axle_And_Fif_Normalized.png": (42, 16),
    "Rose_Normalized.png": (42, 16),
    "Gingerbread_Guard_Normalized.png": (44, 14),
    "Frosty_Snowman_Normalized.png": (50, 14),
    "Frosty_Seal_Normalized.png": (58, 14),
    "Holiday_Grinch_Normalized.png": (88, 16),
    "Rainbow_King_Normalized.png": (88, 24),
}


def process_rainbow_king_sheet(apply_retro: bool = True) -> None:
    src = RAW_DIR / "Rainbow_King_Spritesheet.jpg"
    if not src.exists():
        return
    im = Image.open(src).convert("RGB")
    cw = im.width // 4
    ch = im.height // 4
    cells = []
    comps = []
    for r in range(4):
        for c in range(4):
            crop = im.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
            cleaned = flood_remove_cell_bg(crop)
            cells.append(cleaned)
            comps.append(_isolated_components(cleaned))
    out_path = ART_DIR / "characters" / "Rainbow_King_Normalized.png"
    _normalize_grounded_4x4_sheet(cells, comps, out_path, target_body_h=214.0)
    _maybe_apply_retro(out_path, apply_retro)


def _maybe_apply_retro(out_path: Path, apply_retro: bool = True) -> None:
    if not apply_retro:
        return
    spec = RETRO_SPECS.get(out_path.name)
    if spec is None:
        return
    grid_px, max_colors = spec
    out = retro_pixelize_4x4_sheet(out_path, grid_px=grid_px, max_colors=max_colors)
    out.save(out_path)
    print(f"  Retro pixel-lock {out_path.name}: grid={grid_px}x{grid_px}, max_colors={max_colors}")


def main() -> None:
    import sys
    apply_retro = "--no-retro" not in sys.argv
    if "--enemies-only" in sys.argv:
        process_labeled_enemy_sheets(apply_retro)
        return
    if "--water-twins-only" in sys.argv:
        process_water_twin_sheets(apply_retro)
        return
    if "--christmas-only" in sys.argv:
        process_christmas_sheets(apply_retro)
        return
    if "--rainbow-king-only" in sys.argv:
        process_rainbow_king_sheet(apply_retro)
        return
    if "--retro-all" in sys.argv:
        process_labeled_enemy_sheets(apply_retro)
        process_water_twin_sheets(apply_retro)
        process_christmas_sheets(apply_retro)
        process_rainbow_king_sheet(apply_retro)
        return
    if "--powerups-only" in sys.argv:
        raw_name = "Emily_Powerups_Spritesheet.jpg"
        clean_powerups_sheet(RAW_DIR / raw_name, SHEET_DESTINATIONS[raw_name])
        return
    if "--action-only" in sys.argv:
        raw_name = "Emily_Action_Moves_Spritesheet_v2.jpg"
        out_clean = SHEET_DESTINATIONS[raw_name]
        out_clean.parent.mkdir(parents=True, exist_ok=True)
        im = Image.open(RAW_DIR / raw_name).convert("RGB")
        bg = sample_corner_bg(im)
        cleaned = flood_remove_bg(im, bg, remove_enclosed_holes=False)
        cleaned.save(out_clean)
        print(f"Saved {out_clean}: {cleaned.size[0]} x {cleaned.size[1]}")
        normalize_action_sheet(
            out_clean,
            ART_DIR / "characters" / "Emily_Locomotion_Detailed_Spritesheet.png",
            ART_DIR / "characters" / "Emily_Action_Moves_Normalized.png",
        )
        return

    for raw_name, out_path in SHEET_DESTINATIONS.items():
        src_path = RAW_DIR / raw_name
        if raw_name == "Emily_Powerups_Spritesheet.jpg":
            clean_powerups_sheet(src_path, out_path)
            continue
        out_path.parent.mkdir(parents=True, exist_ok=True)
        im = Image.open(src_path).convert("RGB")
        bg = sample_corner_bg(im)
        cleaned = flood_remove_bg(
            im,
            bg,
            remove_enclosed_holes=(raw_name not in OUTER_ONLY_SHEETS),
            require_dark_outline_for_holes=(raw_name not in ANY_HOLE_SHEETS),
        )
        cleaned.save(out_path)
        w, h = cleaned.size
        print(f"Saved {out_path}: {w} x {h} (4x4 cell: {w / 4:.2f} x {h / 4:.2f})")

    normalize_crawl_sheet(
        ART_DIR / "characters" / "Emily_Detailed_Crawl_Spritesheet.png",
        ART_DIR / "characters" / "Emily_Locomotion_Detailed_Spritesheet.png",
        ART_DIR / "characters" / "Emily_Detailed_Crawl_Normalized.png",
    )
    normalize_action_sheet(
        ART_DIR / "characters" / "Emily_Action_Moves_Spritesheet_v2.png",
        ART_DIR / "characters" / "Emily_Locomotion_Detailed_Spritesheet.png",
        ART_DIR / "characters" / "Emily_Action_Moves_Normalized.png",
    )
    process_labeled_enemy_sheets(apply_retro)
    process_water_twin_sheets(apply_retro)
    process_christmas_sheets(apply_retro)
    process_rainbow_king_sheet(apply_retro)
    process_parallax(RAW_DIR / "Parallax_Sky_Forest_Background.jpg")


if __name__ == "__main__":
    main()
