#!/usr/bin/env python3
"""Generate crisp 1:1 native 24x24 storybook pixel-art terrain atlases for Emily's Castle.

5 seamless horizontal triplets (left, mid, right) per terrain (15 cols x 4 rows = 360x96 px),
plus Row 3 MovingPlatform decks and BellyTunnelOverhang.
Zero #000000 outlines, zero per-pixel hash noise: pure clustered hand-pixelled forms.
"""

from __future__ import annotations

from pathlib import Path
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent.parent / "art" / "world"
TILE = 24
COLS = 15
ROWS = 4
PERIOD_Y = 22  # TileSet tile_size.y = 22 with texture_origin (0, 1) -> seamless vertical stack


def h(hex_str: str) -> tuple[int, int, int, int]:
    s = hex_str.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), 255)


TRANSP = (0, 0, 0, 0)

# Woodland Ground Palette (pulled from bg_forest.png + warm chestnut earth)
G_OUTLINE = h("#184232")
G_DARK    = h("#256c42")
G_MID     = h("#3f9c46")
G_LIGHT   = h("#6ec84c")
G_HI      = h("#b8ea62")

D_OUTLINE = h("#3e1f1c")
D_SHADOW  = h("#5a2c22")
D_SHAD    = h("#7b402a")
D_MID     = h("#9e5a38")
D_HI      = h("#c47e4e")

PEB_HI    = h("#d4cec0")
PEB_MID   = h("#9c9488")
PEB_SHAD  = h("#6e6660")

FLW_RED   = h("#ff8296")
FLW_YEL   = h("#ffe578")
FLW_BLU   = h("#7cc8ff")
FLW_WHT   = h("#fff6dd")

WOOD_OUT  = h("#3e1f1c")
WOOD_HI   = h("#e8ab5e")
WOOD_MID  = h("#be793b")
WOOD_SHAD = h("#8a4b26")
WOOD_DARK = h("#5f2f1c")

# Purple-Slate Castle Palette (pulled from Castle_Tileset.png + RoyalBackdrop)
C_OUTLINE = h("#241e38")
C_MORTAR  = h("#3b3354")
C_SHAD    = h("#545072")
C_MID_DK  = h("#6c7391")
C_MID     = h("#757e9c")
C_MID_LT  = h("#7d87a6")
C_LIGHT   = h("#9daac2")
C_HI      = h("#d0dce8")
C_GOLD_HI = h("#ffe880")
C_GOLD    = h("#d89f34")
C_MOSS_HI = h("#84d654")
C_MOSS_MD = h("#489642")
C_MOSS_DK = h("#2a613c")


def put(img: Image.Image, gx: int, gy: int, c: tuple[int, int, int, int]) -> None:
    if 0 <= gx < img.width and 0 <= gy < img.height:
        img.putpixel((gx, gy), c)


def stamp_oval_clod(
    img: Image.Image,
    ox: int,
    oy: int,
    cx: int,
    cy: int,
    w: int,
    ht: int,
    role: int,
    wrap_y: bool = False,
) -> None:
    """Stamp a smooth hand-pixelled soil clod (top highlight arc, mid body, bottom crescent shadow)."""
    x_min = 2 if role == 0 else 0
    x_max = TILE - 3 if role == 2 else TILE - 1
    for dy in range(ht):
        for dx in range(w):
            px = (cx + dx) % TILE if role == 1 else (cx + dx)
            py = (cy + dy) % PERIOD_Y if wrap_y else (cy + dy)
            if not (x_min <= px <= x_max and 0 <= py < (PERIOD_Y if wrap_y else TILE)):
                continue
            # Trim 4 outer corners to round off the oval
            if (dx == 0 or dx == w - 1) and (dy == 0 or dy == ht - 1):
                continue
            if dy == 0:
                put(img, ox + px, oy + py, D_HI)
            elif dy == ht - 1:
                put(img, ox + px, oy + py, D_SHAD)
            else:
                put(img, ox + px, oy + py, D_HI if dx == 0 else D_MID)


def fill_calm_soil(img: Image.Image, ox: int, oy: int, role: int, y_start: int, y_end: int, wrap_y: bool, variant: int = 0) -> None:
    """Fill soil area cleanly with undulating warm strata + staggered rounded clods."""
    for py in range(y_start, y_end):
        for px in range(TILE):
            if role == 0 and px == 0:
                put(img, ox + px, oy + py, D_OUTLINE)
            elif role == 2 and px == TILE - 1:
                put(img, ox + px, oy + py, D_OUTLINE)
            elif (role == 0 and px == 1) or (role == 2 and px == TILE - 2):
                put(img, ox + px, oy + py, D_SHAD)
            else:
                # Soft horizontal warm earth strata (period 22 vertically, 24 horizontally)
                wy = py % PERIOD_Y if wrap_y else py
                strata_wave = (wy + ((px // 6) % 2)) % 11
                put(img, ox + px, oy + py, D_SHAD if strata_wave in (9, 10) else D_MID)

    # Variant-staggered rounded clods so adjacent columns never line up mechanically
    shift_x = (variant * 5) % 11
    if wrap_y:
        clods = [
            ((2 + shift_x) % 19, 1, 6, 3),
            ((12 + shift_x) % 19, 4, 5, 2),
            ((6 + shift_x) % 19, 8, 6, 3),
            ((16 + shift_x) % 19, 12, 5, 2),
            ((3 + shift_x) % 19, 16, 6, 3),
        ]
        for cx, cy, w, ht in clods:
            stamp_oval_clod(img, ox, oy, cx, cy, w, ht, role, wrap_y=True)
    else:
        for cx, cy, w, ht in (
            ((3 + shift_x) % 18 + 1, 13, 6, 3),
            ((11 + shift_x) % 17 + 1, 17, 5, 3),
            (5, 5, 6, 3),
            (14, 9, 5, 2),
        ):
            if cy >= y_start + 1 and cy + ht <= y_end - 1:
                stamp_oval_clod(img, ox, oy, cx, cy, w, ht, role, wrap_y=False)


def draw_pebble(img: Image.Image, ox: int, oy: int, x: int, y: int, big: bool = True) -> None:
    """Draw a smooth rounded pebble cluster with top specular glint & dirt pocket shadow."""
    if big:
        # 5x3 pebble with bottom shadow
        for dx, dy, c in (
            (1, 0, PEB_HI), (2, 0, PEB_HI), (3, 0, PEB_MID),
            (0, 1, PEB_HI), (1, 1, PEB_MID), (2, 1, PEB_MID), (3, 1, PEB_SHAD), (4, 1, PEB_SHAD),
            (1, 2, PEB_SHAD), (2, 2, PEB_SHAD), (3, 2, D_SHADOW),
            (0, 2, D_SHADOW), (4, 2, D_SHADOW),
        ):
            put(img, ox + x + dx, oy + y + dy, c)
    else:
        # 3x2 smooth pebble
        for dx, dy, c in (
            (0, 0, PEB_HI), (1, 0, PEB_MID), (2, 0, PEB_SHAD),
            (0, 1, PEB_SHAD), (1, 1, D_SHADOW), (2, 1, D_SHADOW),
        ):
            put(img, ox + x + dx, oy + y + dy, c)


def draw_woodland_detail(img: Image.Image, ox: int, oy: int, ty: int, variant: int, role: int) -> None:
    """Deliberate hand-crafted pixel clusters per soil variant (safe from outer edges)."""
    if ty == 0:
        if variant == 1:
            # Tiny pastel wildflowers resting naturally in grass
            fx = 11 if role == 0 else (8 if role == 1 else 6)
            put(img, ox + fx, oy + 0, FLW_YEL if role % 2 == 0 else FLW_RED)
            put(img, ox + fx - 1, oy + 1, FLW_WHT)
            put(img, ox + fx + 1, oy + 1, FLW_WHT)
            put(img, ox + fx, oy + 2, FLW_YEL)
            if role == 1:
                put(img, ox + 18, oy + 1, FLW_BLU)
                put(img, ox + 17, oy + 2, FLW_WHT)
                put(img, ox + 19, oy + 2, FLW_WHT)
        elif variant == 2:
            # Three-leaf clover / bright sunlit blade tufts
            cx = 10 if role == 0 else (7 if role == 1 else 8)
            put(img, ox + cx, oy + 0, G_HI)
            put(img, ox + cx + 1, oy + 1, G_LIGHT)
            put(img, ox + cx + 7, oy + 0, G_HI)
            put(img, ox + cx + 8, oy + 0, G_LIGHT)
        elif variant == 3:
            # Extra lush moss lip pocket peeking onto upper dirt
            mx = 12 if role == 0 else (10 if role == 1 else 6)
            for dx in range(4):
                put(img, ox + mx + dx, oy + 8, G_MID if dx in (1, 2) else G_DARK)
                put(img, ox + mx + dx, oy + 9, G_DARK if dx in (1, 2) else D_SHADOW)
        elif variant == 4:
            # Twin warm sunlit blades & smooth tiny dirt pebble
            put(img, ox + 11, oy + 0, G_HI)
            put(img, ox + 14, oy + 14, PEB_HI)
            put(img, ox + 15, oy + 14, PEB_MID)
            put(img, ox + 14, oy + 15, D_SHADOW)
            put(img, ox + 15, oy + 15, D_SHADOW)
    elif ty == 1:
        if variant == 1:
            draw_pebble(img, ox, oy, 7 if role != 2 else 5, 5, big=True)
            draw_pebble(img, ox, oy, 15 if role != 2 else 11, 14, big=False)
        elif variant == 2:
            # Curving oak root cluster branching softly through earth
            root_pts = [
                (7, 3, WOOD_HI), (8, 4, WOOD_HI), (9, 4, WOOD_MID),
                (9, 5, WOOD_MID), (10, 6, WOOD_MID), (11, 6, WOOD_SHAD),
                (11, 7, WOOD_MID), (12, 8, WOOD_SHAD), (13, 9, WOOD_SHAD),
                (10, 7, WOOD_SHAD), (10, 8, WOOD_DARK), (14, 10, WOOD_DARK),
                (9, 6, D_SHADOW), (12, 9, D_SHADOW),
            ]
            x_shift = 2 if role == 0 else (-2 if role == 2 else 0)
            for px, py, c in root_pts:
                put(img, ox + px + x_shift, oy + py, c)
        elif variant == 3:
            # Moss-draped woodland boulder nestled in soil
            bx = 10 if role == 0 else (8 if role == 1 else 6)
            for dx, dy, c in (
                (1, 0, G_HI), (2, 0, G_LIGHT), (3, 0, G_MID), (4, 0, G_DARK),
                (0, 1, PEB_HI), (1, 1, G_MID), (2, 1, PEB_HI), (3, 1, PEB_MID), (4, 1, PEB_MID), (5, 1, PEB_SHAD),
                (0, 2, PEB_MID), (1, 2, PEB_MID), (2, 2, PEB_SHAD), (3, 2, PEB_SHAD), (4, 2, PEB_SHAD), (5, 2, D_SHADOW),
                (1, 3, D_SHADOW), (2, 3, D_SHADOW), (3, 3, D_SHADOW), (4, 3, D_SHADOW),
            ):
                put(img, ox + bx + dx, oy + 10 + dy, c)
        elif variant == 4:
            # Warm sunlit ochre stone & dual tiny pebbles
            draw_pebble(img, ox, oy, 11 if role != 2 else 7, 11, big=False)
            stamp_oval_clod(img, ox, oy, 5 if role != 2 else 4, 4, 6, 3, role, wrap_y=True)


def build_ground_atlas() -> Image.Image:
    img = Image.new("RGBA", (COLS * TILE, ROWS * TILE), TRANSP)

    # Asymmetric natural grass lip profile (repeating every 24 px with slight blade overhang y=0..1)
    GRASS_TOP = [
        2, 1, 2, 2, 1, 1, 2, 2, 1, 2, 2, 1,
        2, 1, 2, 2, 1, 2, 2, 1, 1, 2, 2, 1,
    ]
    GRASS_BOT = [
        6, 7, 8, 7, 6, 7, 8, 9, 8, 7, 6, 7,
        8, 7, 6, 7, 8, 9, 8, 7, 6, 7, 8, 7,
    ]

    for variant in range(5):
        for role in range(3):
            tx = variant * 3 + role

            # --- Row 0: Overhanging Grass + Cast Shadow + Soil ---
            ox, oy = tx * TILE, 0
            fill_calm_soil(img, ox, oy, role, y_start=6, y_end=TILE, wrap_y=False, variant=variant)
            for px in range(TILE):
                top_y = GRASS_TOP[px]
                bot_y = GRASS_BOT[px]
                if role == 0 and px == 0:
                    top_y = max(top_y, 4)
                elif role == 0 and px == 1:
                    top_y = max(top_y, 2)
                if role == 2 and px == TILE - 1:
                    top_y = max(top_y, 4)
                elif role == 2 and px == TILE - 2:
                    top_y = max(top_y, 2)

                is_l = (role == 0 and px == 0)
                is_r = (role == 2 and px == TILE - 1)
                for py in range(top_y - 1, bot_y + 3):
                    if py < 0:
                        continue
                    if py == top_y - 1:
                        put(img, ox + px, oy + py, G_OUTLINE)
                    elif py <= bot_y:
                        if is_l or is_r:
                            put(img, ox + px, oy + py, G_OUTLINE)
                        elif (role == 0 and px == 1) or (role == 2 and px == TILE - 2):
                            put(img, ox + px, oy + py, G_LIGHT if py <= top_y + 1 else G_DARK)
                        elif py == top_y:
                            put(img, ox + px, oy + py, G_HI if (px % 4 != 2) else G_LIGHT)
                        elif py == top_y + 1:
                            put(img, ox + px, oy + py, G_LIGHT)
                        elif py >= bot_y - 1:
                            put(img, ox + px, oy + py, G_DARK)
                        else:
                            put(img, ox + px, oy + py, G_MID)
                    elif py == bot_y + 1:
                        # 1-2px soft cast shadow onto warm dirt lip (deep umber outline at edge)
                        put(img, ox + px, oy + py, D_OUTLINE if (is_l or is_r) else D_SHADOW)
                    elif py == bot_y + 2 and not (is_l or is_r):
                        put(img, ox + px, oy + py, D_SHAD)

            draw_woodland_detail(img, ox, oy, 0, variant, role)

            # --- Row 1: Seamless Deep Soil Fill ---
            ox, oy = tx * TILE, TILE
            fill_calm_soil(img, ox, oy, role, y_start=0, y_end=TILE, wrap_y=True, variant=variant)
            draw_woodland_detail(img, ox, oy, 1, variant, role)

            # --- Row 2: Underside / Ceiling Cap ---
            ox, oy = tx * TILE, 2 * TILE
            fill_calm_soil(img, ox, oy, role, y_start=0, y_end=TILE - 2, wrap_y=False, variant=variant)
            for px in range(TILE):
                put(img, ox + px, oy + TILE - 3, D_SHAD if (0 < px < TILE - 1 or role == 1) else D_OUTLINE)
                put(img, ox + px, oy + TILE - 2, D_OUTLINE)

    # --- Row 3: Crisp 1:1 Moving Platforms & Tunnel Slab ---
    # Cols 0..2: FOREST_GRASS smooth rounded floating island (no jagged teeth!)
    # Smooth curved belly profile across 72 px (0..24..48..71)
    for role in range(3):
        ox, oy = role * TILE, 3 * TILE
        for px in range(TILE):
            gx = role * TILE + px  # 0..71 across whole platform cap pattern
            top_y = GRASS_TOP[px] - 1
            if role == 0 and px == 0:
                top_y = 2
            elif role == 2 and px == TILE - 1:
                top_y = 2
            # Smooth symmetrical curved underside belly (zero jagged bumps)
            dist_center = abs(gx - 35.5) / 35.5
            bot_y = int(round(16.0 - 6.0 * (dist_center ** 2.0)))
            if (role == 0 and px == 0) or (role == 2 and px == TILE - 1):
                bot_y = 9
            is_l = (role == 0 and px == 0)
            is_r = (role == 2 and px == TILE - 1)
            turf_bot = 5 + ((px // 4) % 2)
            for py in range(max(0, top_y), bot_y + 1):
                if is_l or is_r or py == top_y or py == bot_y:
                    put(img, ox + px, oy + py, G_OUTLINE if py <= turf_bot else D_OUTLINE)
                elif py <= turf_bot:
                    if py == top_y + 1:
                        put(img, ox + px, oy + py, G_HI)
                    elif py == turf_bot:
                        put(img, ox + px, oy + py, G_DARK)
                    else:
                        put(img, ox + px, oy + py, G_LIGHT if py == top_y + 2 else G_MID)
                elif py == turf_bot + 1:
                    put(img, ox + px, oy + py, D_SHADOW)
                elif py >= bot_y - 2:
                    put(img, ox + px, oy + py, D_SHAD)
                else:
                    put(img, ox + px, oy + py, D_HI if py == turf_bot + 2 and (gx % 6 != 0) else D_MID)

    # Cols 3..5: WOOD_BRIDGE warm oak planks + chamfered timber posts + iron bolts
    for role in range(3):
        ox, oy = (3 + role) * TILE, 3 * TILE
        for py in range(TILE):
            for px in range(TILE):
                in_post = (role == 0 and px <= 4) or (role == 2 and px >= TILE - 5)
                if in_post and 0 <= py <= 16:
                    if (py == 0 and (px in (0, 4) or px in (TILE - 5, TILE - 1))):
                        continue  # Chamfered top corners on posts
                    if py in (0, 16) or (role == 0 and px in (0, 4)) or (role == 2 and px in (TILE - 5, TILE - 1)):
                        put(img, ox + px, oy + py, WOOD_OUT)
                    elif py <= 2:
                        put(img, ox + px, oy + py, WOOD_HI)
                    else:
                        put(img, ox + px, oy + py, WOOD_MID if (px in (1, TILE - 4)) else WOOD_SHAD)
                elif 2 <= py <= 11:
                    seam = (px % 8 == 0) and not in_post
                    if py in (2, 11):
                        put(img, ox + px, oy + py, WOOD_OUT)
                    elif py == 3:
                        put(img, ox + px, oy + py, WOOD_HI if not seam else WOOD_SHAD)
                    elif py >= 9:
                        put(img, ox + px, oy + py, WOOD_DARK)
                    elif seam:
                        put(img, ox + px, oy + py, WOOD_DARK)
                    else:
                        put(img, ox + px, oy + py, WOOD_MID if py <= 6 else WOOD_SHAD)
                    if not in_post and (px % 8 == 4) and py in (5, 7):
                        put(img, ox + px, oy + py, C_LIGHT if py == 5 else C_SHAD)

    # Col 6: Mossy Tunnel Overhang lintel slab
    ox, oy = 6 * TILE, 3 * TILE
    fill_calm_soil(img, ox, oy, 1, y_start=2, y_end=TILE - 2, wrap_y=False)
    for px in range(TILE):
        put(img, ox + px, oy + 0, G_OUTLINE)
        put(img, ox + px, oy + 1, G_OUTLINE if px in (0, TILE - 1) else G_HI)
        put(img, ox + px, oy + 2, G_OUTLINE if px in (0, TILE - 1) else G_LIGHT)
        put(img, ox + px, oy + 3, G_OUTLINE if px in (0, TILE - 1) else G_DARK)
        put(img, ox + px, oy + 4, D_OUTLINE if px in (0, TILE - 1) else D_SHADOW)
        for py in range(5, TILE - 2):
            if px in (0, TILE - 1):
                put(img, ox + px, oy + py, D_OUTLINE)
        put(img, ox + px, oy + TILE - 3, D_OUTLINE if px in (0, TILE - 1) else D_SHAD)
        put(img, ox + px, oy + TILE - 2, D_OUTLINE)

    return img


def castle_brick_color(px: int, py: int, role: int, variant: int, is_top: bool, is_bot: bool) -> tuple[int, int, int, int]:
    """Asymmetric staggered ashlar limestone masonry with clean bevels & purple-slate ramp."""
    wx = px % TILE
    wy = py % PERIOD_Y

    if is_top and py == 0:
        return TRANSP
    if is_bot and py >= TILE - 1:
        return TRANSP
    if role == 0 and wx == 0:
        return C_OUTLINE
    if role == 2 and wx == TILE - 1:
        return C_OUTLINE
    if is_top and py == 1:
        return C_OUTLINE
    if is_bot and py == TILE - 2:
        return C_OUTLINE

    course = 0 if wy < 11 else 1
    cy = wy % 11

    # Asymmetric running-bond bricks (Course 0: 13+11 px split at x=0,13; Course 1: 10+14 px split at x=6,16)
    if course == 0:
        is_v_joint = ((wx == 0 and role != 0) or wx == 13) and not (is_top and py < 4)
        bx = wx if wx < 13 else (wx - 13)
        bw = 13 if wx < 13 else 11
        block_idx = 0 if wx < 13 else 1
    else:
        is_v_joint = (wx == 6 or wx == 16) and not (role == 0 and wx <= 1) and not (role == 2 and wx >= TILE - 2)
        if wx < 6:
            bx, bw, block_idx = wx + 8, 14, 2
        elif wx < 16:
            bx, bw, block_idx = wx - 6, 10, 3
        else:
            bx, bw, block_idx = wx - 16, 14, 2

    is_h_joint = (cy == 0) and not (is_top and py < 5)
    if is_h_joint or is_v_joint:
        return C_MORTAR

    # Strong cornice specular bevel on top row
    if is_top and py == 2:
        return C_HI
    if is_top and py == 3:
        return C_LIGHT

    # Clean beveled block highlights & violet-slate shadows (zero diagonal slash noise!)
    if cy == 1 or (bx == 1 and cy <= 8):
        return C_LIGHT
    if cy == 9 or bx >= bw - 1:
        return C_SHAD

    # Subtle deliberate per-block value shift so ashlar masonry feels hand-cut
    tone_pick = (block_idx + variant + role) % 3
    if tone_pick == 1 and not (is_top and py < 5):
        return C_MID_LT
    if tone_pick == 2:
        return C_MID_DK
    return C_MID


def build_castle_atlas() -> Image.Image:
    img = Image.new("RGBA", (COLS * TILE, ROWS * TILE), TRANSP)

    for variant in range(5):
        for role in range(3):
            tx = variant * 3 + role
            for ty in range(3):
                ox, oy = tx * TILE, ty * TILE
                for py in range(TILE):
                    for px in range(TILE):
                        c = castle_brick_color(px, py, role, variant, ty == 0, ty == 2)
                        if c[3] > 0:
                            put(img, ox + px, oy + py, c)

                # Clustered surface details (away from outer walls)
                safe_l = 3 if role == 0 else 2
                safe_r = TILE - 4 if role == 2 else TILE - 3

                def cput(px: int, py: int, col: tuple[int, int, int, int]) -> None:
                    if safe_l <= px <= safe_r and (ty != 0 or py >= 3) and (ty != 2 or py <= TILE - 4):
                        put(img, ox + px, oy + py, col)

                if variant == 1 and ty in (0, 1):
                    # Branched hairline mortar crack + small chipped corner
                    for px, py, col in (
                        (7, 5, C_MORTAR), (8, 6, C_MORTAR), (8, 7, C_MORTAR), (9, 8, C_MORTAR),
                        (7, 7, C_SHAD), (16, 15, C_MORTAR), (17, 16, C_MORTAR),
                    ):
                        cput(px, py, col)
                elif variant == 2 and ty in (0, 1):
                    # Hanging castle moss & ivy clusters tucked into mortar line
                    moss = (
                        (5, 3, C_MOSS_HI), (6, 3, C_MOSS_HI), (7, 3, C_MOSS_MD),
                        (5, 4, C_MOSS_MD), (6, 4, C_MOSS_DK), (7, 4, C_MOSS_MD),
                        (6, 5, C_MOSS_DK),
                        (15, 11, C_MOSS_HI), (16, 11, C_MOSS_MD), (17, 11, C_MOSS_HI),
                        (16, 12, C_MOSS_MD), (17, 12, C_MOSS_DK),
                    )
                    for px, py, col in moss:
                        cput(px, py, col)
                elif variant == 3:
                    if ty == 0:
                        # Royal gold keystone stud along cornice
                        cput(11, 4, C_GOLD_HI)
                        cput(12, 4, C_GOLD)
                        cput(11, 5, C_GOLD)
                        cput(12, 5, C_MORTAR)
                    elif ty == 1:
                        # Carved limestone diamond inset
                        for px, py, col in (
                            (11, 4, C_LIGHT), (10, 5, C_LIGHT), (11, 5, C_SHAD), (12, 5, C_LIGHT),
                            (11, 6, C_MORTAR),
                        ):
                            cput(px, py, col)
                elif variant == 4 and ty in (0, 1):
                    # Moss tuft + weathered joint shadow
                    for px, py, col in (
                        (14, 3, C_MOSS_HI), (15, 3, C_MOSS_MD), (15, 4, C_MOSS_DK),
                        (4, 14, C_SHAD), (5, 14, C_MORTAR), (5, 15, C_SHAD),
                    ):
                        cput(px, py, col)

    # --- Row 3: Castle Moving Platforms ---
    # Cols 0..2: CASTLE_STONE tapered purple-slate slab with tiny moss tuck
    for role in range(3):
        ox, oy = role * TILE, 3 * TILE
        for px in range(TILE):
            bot = 15
            if role == 0 and px < 7:
                bot = 9 + (px * 6) // 7
            elif role == 2 and px >= TILE - 7:
                bot = 9 + (((TILE - 1 - px) * 6) // 7)
            for py in range(1, bot + 1):
                if py in (1, bot) or (role == 0 and px == 0) or (role == 2 and px == TILE - 1):
                    put(img, ox + px, oy + py, C_OUTLINE)
                elif py == 2:
                    put(img, ox + px, oy + py, C_HI)
                elif py == 3:
                    put(img, ox + px, oy + py, C_LIGHT)
                elif (px in (11, 12) and py < 9 and role == 1) or (py == 9) or (px == 12 and py > 9):
                    put(img, ox + px, oy + py, C_MORTAR)
                elif py >= bot - 2:
                    put(img, ox + px, oy + py, C_SHAD)
                else:
                    put(img, ox + px, oy + py, C_MID_LT if (px % 11 < 5) else C_MID)
        if role == 1:
            for dx, dy, col in ((4, 3, C_MOSS_HI), (5, 3, C_MOSS_MD), (5, 4, C_MOSS_DK)):
                put(img, ox + dx, oy + dy, col)

    # Cols 3..5: CASTLE_BRIDGE royal oak + slate bracket & gold studs
    for role in range(3):
        ox, oy = (3 + role) * TILE, 3 * TILE
        for py in range(TILE):
            for px in range(TILE):
                in_cap = (role == 0 and px <= 3) or (role == 2 and px >= TILE - 4)
                if in_cap and 0 <= py <= 14:
                    if py in (0, 14) or (role == 0 and px in (0, 3)) or (role == 2 and px in (TILE - 4, TILE - 1)):
                        put(img, ox + px, oy + py, C_OUTLINE)
                    else:
                        put(img, ox + px, oy + py, C_HI if py < 3 else (C_SHAD if py > 10 else C_MID))
                elif 1 <= py <= 10:
                    seam = (px % 8 == 0) and not in_cap
                    if py in (1, 10):
                        put(img, ox + px, oy + py, C_OUTLINE)
                    elif py == 2:
                        put(img, ox + px, oy + py, WOOD_HI if not seam else WOOD_SHAD)
                    elif py >= 8:
                        put(img, ox + px, oy + py, C_SHAD if py == 9 else C_MORTAR)
                    elif seam:
                        put(img, ox + px, oy + py, WOOD_DARK)
                    else:
                        put(img, ox + px, oy + py, WOOD_MID if py <= 5 else WOOD_SHAD)
                    if not in_cap and (px % 8 == 4) and py == 8:
                        put(img, ox + px, oy + py, C_GOLD_HI)

    return img


def build_winter_atlas() -> Image.Image:
    """15x4 native 24x24 winter/Christmas terrain atlas + snow & candy-cane MovingPlatforms."""
    img = Image.new("RGBA", (COLS * TILE, ROWS * TILE), TRANSP)

    S_OUT   = h("#3e5b82")
    S_SHAD  = h("#8cb4dc")
    S_MID   = h("#cde4fa")
    S_LIGHT = h("#edf6ff")
    S_HI    = h("#ffffff")

    I_DARK  = h("#3c6e98")
    I_MID   = h("#6eb8ea")
    I_HI    = h("#c8f0ff")

    # Cozy frozen cocoa-slate earth
    E_OUT   = h("#2a223a")
    E_SHAD  = h("#443a5a")
    E_MID   = h("#5b5074")
    E_HI    = h("#786d94")

    # Pine-needle trim under snow
    P_DK    = h("#1c4a46")
    P_MD    = h("#2f7460")

    # Peppermint & Gingerbread platform palette
    GB_OUT  = h("#3e201e")
    GB_DK   = h("#7a4026")
    GB_MID  = h("#b46a3c")
    GB_HI   = h("#dda05e")
    CC_RED  = h("#dc324e")
    CC_DK   = h("#a01e3a")
    GOLD_HI = h("#ffe878")

    SNOW_TOP = [
        2, 1, 1, 2, 2, 1, 1, 2, 1, 2, 2, 1,
        2, 1, 1, 2, 2, 1, 2, 1, 1, 2, 2, 1,
    ]
    SNOW_BOT = [
        7, 8, 9, 8, 7, 6, 7, 8, 9, 8, 7, 6,
        7, 8, 8, 7, 6, 7, 8, 9, 8, 7, 6, 7,
    ]

    def fill_winter_earth(ox: int, oy: int, role: int, y0: int, y1: int, wrap_y: bool, variant: int) -> None:
        for py in range(y0, y1):
            for px in range(TILE):
                if (role == 0 and px == 0) or (role == 2 and px == TILE - 1):
                    put(img, ox + px, oy + py, E_OUT)
                elif (role == 0 and px == 1) or (role == 2 and px == TILE - 2):
                    put(img, ox + px, oy + py, E_SHAD)
                else:
                    wy = py % PERIOD_Y if wrap_y else py
                    band = (wy + ((px // 6) % 2)) % 11
                    put(img, ox + px, oy + py, E_SHAD if band in (9, 10) else E_MID)
        sx = (variant * 5) % 11
        clods = [((2 + sx) % 18 + 1, 4, 6, 3), ((11 + sx) % 17 + 1, 12, 5, 3)]
        for cx, cy, w, ht in clods:
            for dy in range(ht):
                for dx in range(w):
                    px = cx + dx
                    py = (cy + dy) % PERIOD_Y if wrap_y else (cy + dy)
                    if (2 if role == 0 else 0) <= px <= (TILE - 3 if role == 2 else TILE - 1) and y0 <= py < y1:
                        if (dx in (0, w - 1)) and (dy in (0, ht - 1)):
                            continue
                        put(img, ox + px, oy + py, E_HI if dy == 0 else (E_SHAD if dy == ht - 1 else E_MID))

    for variant in range(5):
        for role in range(3):
            tx = variant * 3 + role
            # Row 0: Thick fluffy snow cap over pine trim & frozen earth
            ox, oy = tx * TILE, 0
            fill_winter_earth(ox, oy, role, 6, TILE, False, variant)
            for px in range(TILE):
                ty = SNOW_TOP[px]
                by = SNOW_BOT[px]
                if role == 0 and px == 0:
                    ty = max(ty, 4)
                elif role == 2 and px == TILE - 1:
                    ty = max(ty, 4)
                is_edge = (role == 0 and px == 0) or (role == 2 and px == TILE - 1)
                for py in range(ty - 1, by + 3):
                    if py < 0:
                        continue
                    if py == ty - 1:
                        put(img, ox + px, oy + py, S_OUT)
                    elif py <= by:
                        if is_edge:
                            put(img, ox + px, oy + py, S_OUT)
                        elif py == ty:
                            put(img, ox + px, oy + py, S_HI)
                        elif py <= ty + 2:
                            put(img, ox + px, oy + py, S_LIGHT)
                        elif py >= by - 1:
                            put(img, ox + px, oy + py, S_SHAD)
                        else:
                            put(img, ox + px, oy + py, S_MID)
                    elif py == by + 1:
                        put(img, ox + px, oy + py, E_OUT if is_edge else (P_MD if variant in (1, 2) and px % 3 == 0 else S_OUT))
                    elif py == by + 2 and not is_edge:
                        put(img, ox + px, oy + py, P_DK if variant in (1, 2) and px % 3 == 0 else E_SHAD)
            if variant in (3, 4):
                # Tiny crystalline icicles hanging off snow lip
                for ix in (6, 15) if role == 1 else (10,):
                    by = SNOW_BOT[ix]
                    put(img, ox + ix, oy + by + 1, I_HI)
                    put(img, ox + ix, oy + by + 2, I_MID)
                    put(img, ox + ix, oy + by + 3, I_DARK)
            if variant == 4:
                put(img, ox + 11, oy + 3, S_HI)
                put(img, ox + 10, oy + 3, I_HI)
                put(img, ox + 12, oy + 3, I_HI)

            # Row 1: Deep frozen earth with crystalline ice seams
            ox, oy = tx * TILE, TILE
            fill_winter_earth(ox, oy, role, 0, TILE, True, variant)
            if variant in (2, 3):
                for dx, dy, c in ((7, 6, I_HI), (8, 6, I_MID), (8, 7, I_MID), (9, 8, I_DARK), (15, 14, I_HI), (16, 14, I_MID)):
                    if (2 if role == 0 else 0) <= dx <= (TILE - 3 if role == 2 else TILE - 1):
                        put(img, ox + dx, oy + dy, c)

            # Row 2: Underside cap with hanging frost icicles
            ox, oy = tx * TILE, 2 * TILE
            fill_winter_earth(ox, oy, role, 0, TILE - 2, False, variant)
            for px in range(TILE):
                put(img, ox + px, oy + TILE - 3, E_SHAD if (0 < px < TILE - 1 or role == 1) else E_OUT)
                put(img, ox + px, oy + TILE - 2, E_OUT)
            if variant in (1, 3, 4):
                for ix in (5, 14):
                    put(img, ox + ix, oy + TILE - 2, I_HI)
                    put(img, ox + ix, oy + TILE - 1, I_MID)

    # Row 3 cols 0..2: WINTER_SNOW MovingPlatform slab (fluffy snow over frost-timber)
    for role in range(3):
        ox, oy = role * TILE, 3 * TILE
        for px in range(TILE):
            bot = 15
            if role == 0 and px < 7:
                bot = 9 + (px * 6) // 7
            elif role == 2 and px >= TILE - 7:
                bot = 9 + (((TILE - 1 - px) * 6) // 7)
            for py in range(1, bot + 1):
                if py in (1, bot) or (role == 0 and px == 0) or (role == 2 and px == TILE - 1):
                    put(img, ox + px, oy + py, S_OUT if py <= 6 else E_OUT)
                elif py == 2:
                    put(img, ox + px, oy + py, S_HI)
                elif py <= 5:
                    put(img, ox + px, oy + py, S_LIGHT if py <= 4 else S_MID)
                elif py == 6:
                    put(img, ox + px, oy + py, S_SHAD)
                elif py >= bot - 2:
                    put(img, ox + px, oy + py, E_SHAD)
                else:
                    put(img, ox + px, oy + py, E_HI if (px % 8 in (1, 2) and py < 10) else E_MID)

    # Row 3 cols 3..5: CANDY_BRIDGE peppermint-striped gingerbread MovingPlatform
    for role in range(3):
        ox, oy = (3 + role) * TILE, 3 * TILE
        for py in range(TILE):
            for px in range(TILE):
                in_cap = (role == 0 and px <= 3) or (role == 2 and px >= TILE - 4)
                if in_cap and 0 <= py <= 13:
                    if py in (0, 13) or (role == 0 and px in (0, 3)) or (role == 2 and px in (TILE - 4, TILE - 1)):
                        put(img, ox + px, oy + py, GB_OUT)
                    else:
                        stripe = ((px + py) // 3) % 2 == 0
                        put(img, ox + px, oy + py, S_HI if stripe else CC_RED)
                elif 1 <= py <= 10:
                    if py in (1, 10):
                        put(img, ox + px, oy + py, GB_OUT)
                    elif py <= 3:
                        stripe = ((px + py) // 3) % 2 == 0
                        put(img, ox + px, oy + py, S_HI if stripe else (CC_RED if py == 2 else CC_DK))
                    elif py >= 8:
                        put(img, ox + px, oy + py, GB_DK)
                    else:
                        put(img, ox + px, oy + py, GB_HI if py == 4 else GB_MID)
                    if not in_cap and (px % 8 == 4) and py == 6:
                        put(img, ox + px, oy + py, GOLD_HI)

    # Row 3 col 6 (144, 72, 24, 24): Frosted snowdrift/gingerbread slab for low crawl overhang
    ox, oy = 6 * TILE, 3 * TILE
    for py in range(TILE):
        for px in range(TILE):
            if py in (0, TILE - 1) or px in (0, TILE - 1):
                put(img, ox + px, oy + py, S_OUT if py < 10 else GB_OUT)
            elif py <= 6:
                put(img, ox + px, oy + py, S_HI if py <= 2 else (S_LIGHT if py <= 4 else S_SHAD))
            elif py <= 9:
                put(img, ox + px, oy + py, S_HI if ((px // 3) % 2 == 0) else CC_RED)
            else:
                put(img, ox + px, oy + py, GB_HI if py <= 12 else (GB_DK if py >= TILE - 4 else GB_MID))

    return img


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    ground_path = OUT_DIR / "ground_tiles_24.png"
    castle_path = OUT_DIR / "castle_tiles_24.png"
    winter_path = OUT_DIR / "winter_tiles_24.png"

    ground_img = build_ground_atlas()
    castle_img = build_castle_atlas()
    winter_img = build_winter_atlas()

    ground_img.save(ground_path)
    castle_img.save(castle_path)
    winter_img.save(winter_path)
    print(f"Saved {ground_path} ({ground_img.size})")
    print(f"Saved {castle_path} ({castle_img.size})")
    print(f"Saved {winter_path} ({winter_img.size})")


if __name__ == "__main__":
    main()
