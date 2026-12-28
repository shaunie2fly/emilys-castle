"""Build custom 16-bit title logo, display bitmap font (.png + .fnt), and keycap prompts."""

from collections import deque
import colorsys
from pathlib import Path
import statistics
import numpy as np
from PIL import Image

RAW_DIR = Path("raw_art")
UI_DIR = Path("art/ui")
PROMPT_DIR = UI_DIR / "button_prompts"

LOGO_SRC = RAW_DIR / "Emilys_Castle_Title_Logo.png"
ATLAS_SRC = RAW_DIR / "Emilys_Castle_Font_Atlas.jpg"


def clean_title_logo() -> None:
    UI_DIR.mkdir(parents=True, exist_ok=True)
    im = Image.open(LOGO_SRC).convert("RGBA")
    arr = np.array(im)

    # Zero faint semi-transparent halo noise, crop tightly to visible content
    alpha = arr[:, :, 3]
    arr[alpha < 24] = [0, 0, 0, 0]
    ys, xs = np.where(arr[:, :, 3] > 0)
    pad = 12
    x0 = max(0, int(xs.min()) - pad)
    y0 = max(0, int(ys.min()) - pad)
    x1 = min(im.width, int(xs.max()) + 1 + pad)
    y1 = min(im.height, int(ys.max()) + 1 + pad)
    cropped = Image.fromarray(arr[y0:y1, x0:x1], mode="RGBA")

    # Downscale with premultiplied-alpha safety (BOX -> clean alpha cutoff)
    target_w = 352
    target_h = max(1, round(cropped.height * (target_w / cropped.width)))
    resized = cropped.resize((target_w, target_h), Image.Resampling.BOX)

    rarr = np.array(resized)
    ralpha = rarr[:, :, 3]
    rgb_max = rarr[:, :, :3].max(axis=2)
    rgb_min = rarr[:, :, :3].min(axis=2)
    bright = rarr[:, :, :3].mean(axis=2)
    sat = rgb_max - rgb_min
    # Strip faint bright grey edge halo while keeping golden sparkles intact
    halo_mask = (ralpha < 165) & (bright > 180) & (sat < 35)
    rarr[halo_mask] = [0, 0, 0, 0]
    rarr[rarr[:, :, 3] < 105] = [0, 0, 0, 0]
    rarr[rarr[:, :, 3] >= 105, 3] = 255

    # Tight re-crop to 2 px transparent margin
    rys, rxs = np.where(rarr[:, :, 3] > 0)
    rx0, ry0 = int(rxs.min()), int(rys.min())
    rx1, ry1 = int(rxs.max()) + 1, int(rys.max()) + 1
    tight = Image.fromarray(rarr[ry0:ry1, rx0:rx1], mode="RGBA")
    out = Image.new("RGBA", (tight.width + 4, tight.height + 4), (0, 0, 0, 0))
    out.paste(tight, (2, 2), tight)

    out_path = UI_DIR / "Emilys_Castle_Title_Logo.png"
    out.save(out_path)
    print(f"Saved {out_path}: {out.size[0]} x {out.size[1]}")


def _sample_cell_bg(rgb_im: Image.Image) -> tuple[int, int, int]:
    w, h = rgb_im.size
    px = rgb_im.load()
    rs, gs, bs = [], [], []
    patch = 4
    corners = [(0, 0), (w - patch, 0), (0, h - patch), (w - patch, h - patch)]
    for cx, cy in corners:
        for dy in range(patch):
            for dx in range(patch):
                x = max(0, min(w - 1, cx + dx))
                y = max(0, min(h - 1, cy + dy))
                r, g, b = px[x, y][:3]
                rs.append(r)
                gs.append(g)
                bs.append(b)
    return (
        int(statistics.median(rs)),
        int(statistics.median(gs)),
        int(statistics.median(bs)),
    )


def _matches_bg(r: int, g: int, b: int, bg: tuple[int, int, int], max_diff: int, max_sat: int) -> bool:
    sat = max(r, g, b) - min(r, g, b)
    if sat > max_sat:
        return False
    return (
        abs(r - bg[0]) <= max_diff
        and abs(g - bg[1]) <= max_diff
        and abs(b - bg[2]) <= max_diff
    )


def _clean_cell_bg_and_holes(cell_rgb: Image.Image, remove_holes: bool = True) -> Image.Image:
    bg = _sample_cell_bg(cell_rgb)
    rgba = cell_rgb.convert("RGBA")
    w, h = rgba.size
    px = rgba.load()

    transparent = [[False] * w for _ in range(h)]
    q: deque[tuple[int, int]] = deque()
    seeds = []
    for x in range(w):
        seeds.append((x, 0))
        seeds.append((x, h - 1))
    for y in range(1, h - 1):
        seeds.append((0, y))
        seeds.append((w - 1, y))

    for sx, sy in seeds:
        r, g, b, _ = px[sx, sy]
        if not transparent[sy][sx] and _matches_bg(r, g, b, bg, max_diff=36, max_sat=26):
            transparent[sy][sx] = True
            q.append((sx, sy))

    n4 = ((1, 0), (-1, 0), (0, 1), (0, -1))
    while q:
        x, y = q.popleft()
        for dx, dy in n4:
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and not transparent[ny][nx]:
                r, g, b, _ = px[nx, ny]
                if _matches_bg(r, g, b, bg, max_diff=36, max_sat=26):
                    transparent[ny][nx] = True
                    q.append((nx, ny))

    if remove_holes:
        vis = [[False] * w for _ in range(h)]
        for y in range(h):
            for x in range(w):
                if transparent[y][x] or vis[y][x]:
                    continue
                r, g, b, _ = px[x, y]
                if not _matches_bg(r, g, b, bg, max_diff=38, max_sat=26):
                    continue
                comp: list[tuple[int, int]] = []
                sat_sum = 0
                r_sum = g_sum = b_sum = 0
                hq: deque[tuple[int, int]] = deque([(x, y)])
                vis[y][x] = True
                while hq:
                    cx, cy = hq.popleft()
                    comp.append((cx, cy))
                    cr, cg, cb, _ = px[cx, cy]
                    sat_sum += max(cr, cg, cb) - min(cr, cg, cb)
                    r_sum += cr
                    g_sum += cg
                    b_sum += cb
                    for dx, dy in n4:
                        nx, ny = cx + dx, cy + dy
                        if not (0 <= nx < w and 0 <= ny < h):
                            continue
                        if transparent[ny][nx] or vis[ny][nx]:
                            continue
                        nr, ng, nb, _ = px[nx, ny]
                        if _matches_bg(nr, ng, nb, bg, max_diff=38, max_sat=26):
                            vis[ny][nx] = True
                            hq.append((nx, ny))
                n = len(comp)
                if n >= 16:
                    mr, mg, mb = r_sum / n, g_sum / n, b_sum / n
                    avg_sat = sat_sum / n
                    # Remove neutral background pockets trapped in counters/serifs (keep warm tiny glints)
                    if avg_sat <= 22 and abs(mr - bg[0]) <= 20 and abs(mg - bg[1]) <= 20 and abs(mb - bg[2]) <= 20:
                        for cx, cy in comp:
                            transparent[cy][cx] = True

    # 1-pass grey JPEG fringe cleanup adjacent to transparency
    fringe = []
    for y in range(h):
        for x in range(w):
            if transparent[y][x]:
                continue
            r, g, b, _ = px[x, y]
            bright = (r + g + b) / 3.0
            sat = max(r, g, b) - min(r, g, b)
            if bright > 155 and sat <= 24 and _matches_bg(r, g, b, bg, max_diff=48, max_sat=24):
                for dx, dy in n4:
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


def _find_lines(mask_1d: np.ndarray, threshold: float, gap: int = 4) -> list[int]:
    idxs = np.where(mask_1d > threshold)[0]
    runs: list[list[int]] = []
    for i in idxs:
        if not runs or i > runs[-1][1] + gap:
            runs.append([int(i), int(i)])
        else:
            runs[-1][1] = int(i)
    return [round((r[0] + r[1]) * 0.5) for r in runs]


def _extract_grid_row(atlas_rgb: Image.Image, arr: np.ndarray, y0: int, y1: int, chars: str, expected_cols: int) -> list[tuple[str, Image.Image, tuple[int, int, int, int]]]:
    """Slice one horizontal grid row into cleaned (char, rgba, bbox_in_cell)."""
    gray = arr[y0 + 8 : y1 - 8, :].mean(axis=2)
    sat = arr[y0 + 8 : y1 - 8, :].max(axis=2) - arr[y0 + 8 : y1 - 8, :].min(axis=2)
    is_grid = (gray > 140) & (gray < 205) & (sat < 20)
    v_lines = _find_lines(is_grid.sum(axis=0), (y1 - y0 - 16) * 0.55)
    # Keep boundaries spanning [170 .. 1878]
    v_lines = [x for x in v_lines if 165 <= x <= 1885]
    if len(v_lines) != expected_cols + 1:
        # Uniform grid fallback between outer vertical borders
        x_start = v_lines[0] if v_lines else 170
        x_end = v_lines[-1] if v_lines else 1878
        v_lines = [round(x_start + (x_end - x_start) * i / expected_cols) for i in range(expected_cols + 1)]

    results = []
    inset = 5
    for idx, ch in enumerate(chars):
        cx0 = v_lines[idx] + inset
        cx1 = v_lines[idx + 1] - inset
        cy0 = y0 + inset
        cy1 = y1 - inset
        cell = atlas_rgb.crop((cx0, cy0, cx1, cy1))
        cleaned = _clean_cell_bg_and_holes(cell, remove_holes=True)
        bbox = cleaned.getchannel("A").getbbox()
        if bbox is None:
            raise ValueError(f"Empty glyph bbox for '{ch}' at ({cx0},{cy0},{cx1},{cy1})")
        results.append((ch, cleaned, bbox))
    return results


def _resize_crisp(im: Image.Image, target_w: int, target_h: int) -> Image.Image:
    scaled = im.resize((max(1, target_w), max(1, target_h)), Image.Resampling.BOX)
    sarr = np.array(scaled)
    # Remove light neutral fringe pixels and binarize alpha for crisp pixel edges
    bright = sarr[:, :, :3].mean(axis=2)
    sat = sarr[:, :, :3].max(axis=2) - sarr[:, :, :3].min(axis=2)
    fringe = (sarr[:, :, 3] < 160) & (bright > 175) & (sat < 30)
    sarr[fringe] = [0, 0, 0, 0]
    sarr[sarr[:, :, 3] < 108] = [0, 0, 0, 0]
    sarr[sarr[:, :, 3] >= 108, 3] = 255
    return Image.fromarray(sarr, mode="RGBA")


def _vibrant_grade_glyph(im: Image.Image, sat_boost: float = 1.38, val_boost: float = 1.18, is_star: bool = False) -> Image.Image:
    """Boost gold-to-plum saturation and luminance while keeping crisp #3B2336 outlines."""
    arr = np.array(im)
    h, w, _ = arr.shape
    denom = max(1, h - 1)
    for y in range(h):
        y_frac = y / denom
        for x in range(w):
            r, g, b, a = [int(v) for v in arr[y, x]]
            if a == 0:
                continue
            luma = 0.299 * r + 0.587 * g + 0.114 * b
            sat_diff = max(r, g, b) - min(r, g, b)
            if luma < 74.0:
                # Keep outline deep, crisp plum
                arr[y, x] = [min(r, 62), min(g, 38), min(b, 58), a]
                continue
            if luma < 92.0 and sat_diff < 35:
                # Sharpen muddy anti-aliased inner outline pixels
                arr[y, x] = [min(r, 68), min(g, 42), min(b, 64), a]
                continue

            hue, sat, val = colorsys.rgb_to_hsv(r / 255.0, g / 255.0, b / 255.0)
            sat = min(0.96, sat * sat_boost)
            val = min(1.0, val * val_boost)
            if not is_star and y_frac >= 0.52:
                val = max(val, 0.58)
                # Keep lower berry-plum lively rather than brown
                if sat < 0.45:
                    sat = min(0.85, sat * 1.25)

            nr, ng, nb = colorsys.hsv_to_rgb(hue, sat, val)
            nr, ng, nb = nr * 255.0, ng * 255.0, nb * 255.0

            if not is_star and y_frac < 0.35 and luma > 135.0:
                # Radiant cream-gold top bevel highlight
                blend = 0.28 * (1.0 - y_frac / 0.35)
                target = (255.0, 243.0, 168.0) if luma > 180.0 else (255.0, 212.0, 82.0)
                nr = nr * (1.0 - blend) + target[0] * blend
                ng = ng * (1.0 - blend) + target[1] * blend
                nb = nb * (1.0 - blend) + target[2] * blend

            arr[y, x] = [
                max(0, min(255, round(nr))),
                max(0, min(255, round(ng))),
                max(0, min(255, round(nb))),
                a,
            ]
    return Image.fromarray(arr, mode="RGBA")


def _style_punctuation_glyph(im: Image.Image) -> Image.Image:
    """Recolor flat dark punctuation into matching vibrant gold-peach gradient with #3B2336 1px outline."""
    w, h = im.size
    src = np.array(im)
    mask = src[:, :, 3] > 0
    out = np.zeros((h + 2, w + 2, 4), dtype=np.uint8)
    outline = (59, 35, 54, 255)  # #3B2336
    # 1px 4-neighbor + diagonal dark plum outline around opaque stroke
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            if dx == 0 and dy == 0:
                continue
            ys, xs = np.where(mask)
            out[ys + 1 + dy, xs + 1 + dx] = outline
    # Radiant Cream-Gold (#FFF3A8) -> Starlight Gold (#FFD24D) -> Warm Rose-Coral (#F28E76)
    ys, xs = np.where(mask)
    denom = max(1, h - 1)
    for y, x in zip(ys, xs):
        t = y / denom
        if t < 0.5:
            u = t * 2.0
            r = round(255 + (255 - 255) * u)
            g = round(243 + (210 - 243) * u)
            b = round(168 + (77 - 168) * u)
        else:
            u = (t - 0.5) * 2.0
            r = round(255 + (242 - 255) * u)
            g = round(210 + (142 - 210) * u)
            b = round(77 + (118 - 77) * u)
        out[y + 1, x + 1] = (r, g, b, 255)
    return Image.fromarray(out, mode="RGBA")


def build_font_and_icons() -> None:
    atlas_rgb = Image.open(ATLAS_SRC).convert("RGB")
    arr = np.array(atlas_rgb)

    rows_spec = [
        (550, 682, "ABCDEFGHIJKLM", 13),
        (686, 818, "NOPQRSTUVWXYZ", 13),
        (856, 989, "abcdefghijklm", 13),
        (993, 1125, "nopqrstuvwxyz", 13),
        (1163, 1295, "0123456789", 10),
        (1339, 1444, "!?.,:;'\"-+=/()[]<>*&#%@$", 24),
    ]

    extracted_rows = []
    for y0, y1, chars, cols in rows_spec:
        items = _extract_grid_row(atlas_rgb, arr, y0, y1, chars, cols)
        extracted_rows.append((chars, items))

    # Measure row baseline from flat-bottomed glyphs in cell-relative Y
    upper_items = extracted_rows[0][1] + extracted_rows[1][1]
    upper_heights = [bb[3] - bb[1] for _, _, bb in upper_items]
    upper_median_h = statistics.median(upper_heights)
    # Target uppercase height = 13 px on 16 px lineHeight (base = 13)
    target_cap_h = 13.0
    target_line_h = 16
    target_base = 13
    scale = target_cap_h / upper_median_h

    flat_upper = [bb[3] for ch, _, bb in upper_items if ch in "AEHILZ"]
    upper_base_in_cell = statistics.median(flat_upper)

    lower_items = extracted_rows[2][1] + extracted_rows[3][1]
    flat_lower = [bb[3] for ch, _, bb in lower_items if ch in "aemnxz"]
    lower_base_in_cell = statistics.median(flat_lower)

    digit_items = extracted_rows[4][1]
    flat_digits = [bb[3] for ch, _, bb in digit_items if ch in "1247"]
    digit_base_in_cell = statistics.median(flat_digits)

    punct_items = extracted_rows[5][1]
    flat_punct = [bb[3] for ch, _, bb in punct_items if ch in ".,!?:;"]
    punct_base_in_cell = statistics.median(flat_punct)

    row_baselines = [
        upper_base_in_cell,
        upper_base_in_cell,
        lower_base_in_cell,
        lower_base_in_cell,
        digit_base_in_cell,
        punct_base_in_cell,
    ]

    glyph_entries: list[tuple[int, Image.Image, int, int]] = []  # (codepoint, img, yoffset, xadvance)

    for row_idx, (_, items) in enumerate(extracted_rows):
        base_y_cell = row_baselines[row_idx]
        for ch, cell_rgba, bb in items:
            crop_im = cell_rgba.crop(bb)
            tw = max(1, round(crop_im.width * scale))
            th = max(1, round(crop_im.height * scale))
            glyph_im = _resize_crisp(crop_im, tw, th)
            # Re-crop tight after resize
            gbb = glyph_im.getchannel("A").getbbox()
            if gbb:
                glyph_im = glyph_im.crop(gbb)
            if row_idx == 5:
                glyph_im = _style_punctuation_glyph(glyph_im)
            else:
                glyph_im = _vibrant_grade_glyph(glyph_im)
            yoff = round(target_base - (base_y_cell - bb[1]) * scale)
            if row_idx == 5:
                yoff -= 1
            if ch in "'\"":
                yoff = min(yoff, 2)
            elif ch in "*°":
                yoff = min(yoff, 3)
            elif ch in "-=+<>":
                yoff = max(2, round((target_base - glyph_im.height) * 0.55) + 1)
            elif ch in ".,":
                yoff = target_base - glyph_im.height + 1
            elif row_idx == 5 and ch not in ";()[]":
                yoff = max(0, target_base - glyph_im.height)
            else:
                yoff = max(0, min(target_line_h - glyph_im.height + 1, yoff))

            xadv = glyph_im.width + 1
            glyph_entries.append((ord(ch), glyph_im, yoff, xadv))

    # Extract Bonus Icons row (y=1695..1795): Star [0] -> font '★' (9733), Sparkle [13] -> logo_sparkle_star.png
    icon_boxes = [
        (170, 274), (292, 396), (416, 520), (540, 644), (665, 768),
        (786, 890), (910, 1014), (1034, 1137), (1156, 1260), (1280, 1384),
        (1404, 1508), (1526, 1630), (1650, 1754), (1774, 1878),
    ]
    # Cell 0: Star for '★'
    sx0, sx1 = icon_boxes[0]
    star_cell = _clean_cell_bg_and_holes(atlas_rgb.crop((sx0 + 5, 1700, sx1 - 5, 1790)), remove_holes=True)
    sbb = star_cell.getchannel("A").getbbox()
    star_crop = star_cell.crop(sbb)
    star_glyph = _resize_crisp(star_crop, round(13 * star_crop.width / star_crop.height), 13)
    star_glyph = _vibrant_grade_glyph(star_glyph, sat_boost=1.18, val_boost=1.10, is_star=True)
    glyph_entries.append((9733, star_glyph, 1, star_glyph.width + 2))

    # Cell 13: 4-point Sparkle for Title Logo
    px0, px1 = icon_boxes[13]
    sparkle_cell = _clean_cell_bg_and_holes(atlas_rgb.crop((px0 + 5, 1700, px1 - 5, 1790)), remove_holes=True)
    spbb = sparkle_cell.getchannel("A").getbbox()
    sparkle_crop = sparkle_cell.crop(spbb)
    sparkle_out = _resize_crisp(sparkle_crop, 14, 14)
    sparkle_out.save(UI_DIR / "logo_sparkle_star.png")
    print(f"Saved {UI_DIR / 'logo_sparkle_star.png'}: {sparkle_out.size[0]} x {sparkle_out.size[1]}")

    # Pack all glyphs onto 256x256 transparent RGBA atlas
    atlas_w, atlas_h = 256, 256
    font_atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    pad = 2
    cur_x = pad
    cur_y = pad
    row_h = 0

    placed: dict[int, tuple[int, int, int, int, int, int]] = {}
    for code, gim, yoff, xadv in glyph_entries:
        gw, gh = gim.size
        if cur_x + gw + pad > atlas_w:
            cur_x = pad
            cur_y += row_h + pad
            row_h = 0
        if cur_y + gh + pad > atlas_h:
            raise RuntimeError("Font atlas overflowed 256x256!")
        font_atlas.paste(gim, (cur_x, cur_y), gim)
        placed[code] = (cur_x, cur_y, gw, gh, yoff, xadv)
        cur_x += gw + pad
        row_h = max(row_h, gh)

    atlas_png_path = UI_DIR / "emilys_castle_display_font.png"
    font_atlas.save(atlas_png_path)
    print(f"Saved {atlas_png_path}: {atlas_w} x {atlas_h}, glyphs={len(placed)}")

    # Add Unicode aliases mapping to existing rects on the same PNG
    dash = placed[ord("-")]
    placed[8212] = (dash[0], dash[1], dash[2], dash[3], dash[4], dash[2] + 2)  # '—' em-dash
    placed[8211] = (dash[0], dash[1], dash[2], dash[3], dash[4], dash[2] + 2)  # '–' en-dash
    apos = placed[ord("'")]
    placed[8217] = apos  # ’
    placed[8216] = apos  # ‘

    # Write AngelCode BMFont text descriptor
    lines = [
        f'info face="EmilysCastleDisplay" size={target_line_h} bold=0 italic=0 charset="" unicode=1 stretchH=100 smooth=0 aa=1 padding=0,0,0,0 spacing=1,1 outline=0',
        f'common lineHeight={target_line_h} base={target_base} scaleW={atlas_w} scaleH={atlas_h} pages=1 packed=0 alphaChnl=0 redChnl=0 greenChnl=0 blueChnl=0',
        'page id=0 file="emilys_castle_display_font.png"',
        f"chars count={len(placed) + 1}",
        "char id=32 x=0 y=0 width=0 height=0 xoffset=0 yoffset=0 xadvance=5 page=0 chnl=15",
    ]
    for code in sorted(placed.keys()):
        gx, gy, gw, gh, yoff, xadv = placed[code]
        lines.append(
            f"char id={code} x={gx} y={gy} width={gw} height={gh} xoffset=0 yoffset={yoff} xadvance={xadv} page=0 chnl=15"
        )

    fnt_path = UI_DIR / "emilys_castle_display_font.fnt"
    fnt_path.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Saved {fnt_path}: scale={scale:.4f}, lineHeight={target_line_h}, base={target_base}")

    # Slice the 9 Gameplay & Controller Button Prompts
    PROMPT_DIR.mkdir(parents=True, exist_ok=True)
    keycaps = [
        ("key_e.png", (166, 1538, 234, 1606)),
        ("key_z.png", (470, 1538, 538, 1606)),
        ("key_b.png", (736, 1538, 805, 1606)),
        ("key_space.png", (996, 1538, 1148, 1606)),
        ("key_esc.png", (1309, 1538, 1413, 1606)),
        ("key_left.png", (1589, 1538, 1657, 1606)),
        ("key_up.png", (1664, 1538, 1732, 1606)),
        ("key_down.png", (1739, 1538, 1807, 1606)),
        ("key_right.png", (1813, 1538, 1882, 1606)),
    ]
    for fname, rect in keycaps:
        cell = _clean_cell_bg_and_holes(atlas_rgb.crop(rect), remove_holes=False)
        bb = cell.getchannel("A").getbbox()
        crop = cell.crop(bb)
        kh = 14
        kw = max(1, round(crop.width * (kh / crop.height)))
        kout = _resize_crisp(crop, kw, kh)
        kout.save(PROMPT_DIR / fname)
    print(f"Saved {len(keycaps)} button prompt PNGs in {PROMPT_DIR}")


def main() -> None:
    clean_title_logo()
    build_font_and_icons()


if __name__ == "__main__":
    main()
