#!/usr/bin/env python3
"""Generate winter twilight sky backdrop and 1:1 pixel-art Christmas props atlas."""

from __future__ import annotations

import math
import random
from pathlib import Path
from PIL import Image

OUT_DIR = Path(__file__).resolve().parent.parent / "art" / "world"


def h(hex_str: str, a: int = 255) -> tuple[int, int, int, int]:
    s = hex_str.lstrip("#")
    return (int(s[0:2], 16), int(s[2:4], 16), int(s[4:6], 16), a)


def lerp_col(c0: tuple[int, int, int, int], c1: tuple[int, int, int, int], t: float) -> tuple[int, int, int, int]:
    return (
        int(round(c0[0] + (c1[0] - c0[0]) * t)),
        int(round(c0[1] + (c1[1] - c0[1]) * t)),
        int(round(c0[2] + (c1[2] - c0[2]) * t)),
        255,
    )


def build_winter_sky() -> Image.Image:
    w, ht = 896, 308
    img = Image.new("RGBA", (w, ht), (0, 0, 0, 255))
    px = img.load()
    stops = [
        (0.00, h("#131838")),
        (0.35, h("#1e2d5a")),
        (0.68, h("#2c507c")),
        (1.00, h("#5ca2ba")),
    ]
    for y in range(ht):
        u = y / max(1, ht - 1)
        col = stops[-1][1]
        for i in range(len(stops) - 1):
            t0, c0 = stops[i]
            t1, c1 = stops[i + 1]
            if t0 <= u <= t1:
                col = lerp_col(c0, c1, (u - t0) / max(0.001, t1 - t0))
                break
        for x in range(w):
            px[x, y] = col

    # Soft crescent/full moon halo
    mx, my = 690, 68
    for y in range(my - 36, my + 37):
        for x in range(mx - 36, mx + 37):
            if not (0 <= x < w and 0 <= y < ht):
                continue
            d = math.hypot(x - mx, y - my)
            if d <= 16:
                px[x, y] = h("#fff8dc")
            elif d <= 19:
                px[x, y] = h("#e8ecff")
            elif d <= 34:
                r, g, b, _ = px[x, y]
                k = (1.0 - (d - 19) / 15.0) * 0.25
                px[x, y] = (min(255, int(r + 120 * k)), min(255, int(g + 135 * k)), min(255, int(b + 150 * k)), 255)

    # Crisp pixel stars across upper 75% of sky
    rng = random.Random(1225)
    for _ in range(110):
        sx = rng.randrange(4, w - 4)
        sy = rng.randrange(4, int(ht * 0.72))
        if math.hypot(sx - mx, sy - my) < 28:
            continue
        kind = rng.random()
        if kind < 0.65:
            px[sx, sy] = h("#e8f4ff")
        elif kind < 0.90:
            px[sx, sy] = h("#ffffff")
            px[sx - 1, sy] = h("#9ec8f0")
            px[sx + 1, sy] = h("#9ec8f0")
            px[sx, sy - 1] = h("#9ec8f0")
            px[sx, sy + 1] = h("#9ec8f0")
        else:
            px[sx, sy] = h("#fff3a8")
            px[sx - 1, sy] = h("#ffd464")
            px[sx + 1, sy] = h("#ffd464")
            px[sx, sy - 1] = h("#ffd464")
            px[sx, sy + 1] = h("#ffd464")
    return img


def put(img: Image.Image, x: int, y: int, c: tuple[int, int, int, int]) -> None:
    if 0 <= x < img.width and 0 <= y < img.height:
        img.putpixel((x, y), c)


def rect_fill(img: Image.Image, x0: int, y0: int, x1: int, y1: int, c: tuple[int, int, int, int]) -> None:
    for y in range(y0, y1):
        for x in range(x0, x1):
            put(img, x, y, c)


def draw_tree(img: Image.Image, ox: int, oy: int, w: int, ht: int, grand: bool = False) -> None:
    OUT = h("#182c30")
    P_DK = h("#1f5048")
    P_MD = h("#2f7a5e")
    P_LT = h("#4ba472")
    SN_HI = h("#ffffff")
    SN_LT = h("#d8eeff")
    TR_DK = h("#5a3222")
    TR_MD = h("#844c30")
    GOLD = h("#ffe870")
    GOLD_DK = h("#e0a42e")
    RED = h("#e83e5e")
    CYAN = h("#72e8ff")

    cx = ox + w // 2
    trunk_w = max(8, w // 7)
    trunk_h = max(12, ht // 7)
    ty0 = oy + ht - trunk_h - 2
    rect_fill(img, cx - trunk_w // 2, ty0, cx + trunk_w // 2, oy + ht - 2, TR_MD)
    rect_fill(img, cx - trunk_w // 2, ty0, cx - trunk_w // 2 + 2, oy + ht - 2, TR_DK)
    rect_fill(img, cx - trunk_w // 2 - 1, ty0, cx - trunk_w // 2, oy + ht - 2, OUT)
    rect_fill(img, cx + trunk_w // 2, ty0, cx + trunk_w // 2 + 1, oy + ht - 2, OUT)

    tiers = 5 if grand else 4
    top_y = oy + (16 if grand else 12)
    bot_y = ty0 + 2
    tier_span = (bot_y - top_y) / tiers
    rng = random.Random(99 if grand else 42)
    lights = [RED, GOLD, CYAN]

    for t in range(tiers):
        y0 = int(top_y + t * tier_span * 0.85)
        y1 = int(top_y + (t + 1.25) * tier_span * 0.88)
        y1 = min(bot_y, y1)
        half_top = int(3 + t * (w * 0.08))
        half_bot = int(12 + (t + 1) * (w * 0.095))
        for y in range(y0, y1):
            u = (y - y0) / max(1, y1 - y0 - 1)
            hw = int(half_top + (half_bot - half_top) * u)
            for x in range(cx - hw, cx + hw + 1):
                if x == cx - hw or x == cx + hw or y == y1 - 1:
                    put(img, x, y, OUT)
                elif u < 0.25 or (x < cx - hw + 3 and u < 0.5):
                    put(img, x, y, SN_HI if u < 0.14 else SN_LT)
                elif x > cx + hw - 4:
                    put(img, x, y, P_DK)
                elif u > 0.72:
                    put(img, x, y, P_DK if (x + y) % 3 == 0 else P_MD)
                else:
                    put(img, x, y, P_LT if x < cx and u < 0.55 else P_MD)

        # Fairy lights & ornaments across tier
        for lx in range(cx - half_bot + 6, cx + half_bot - 5, 9 if grand else 8):
            ly = int(y0 + (y1 - y0) * (0.45 + 0.22 * math.sin(lx * 0.35)))
            lc = rng.choice(lights)
            rect_fill(img, lx - 1, ly - 1, lx + 2, ly + 2, lc)
            put(img, lx, ly - 1, h("#ffffff"))

    # Golden topper star
    sy = top_y - (8 if grand else 6)
    sr = 7 if grand else 5
    for dy in range(-sr, sr + 1):
        for dx in range(-sr, sr + 1):
            if abs(dx) + abs(dy) <= sr // 2 + 1 or (abs(dx) <= 1 and abs(dy) <= sr) or (abs(dy) <= 1 and abs(dx) <= sr):
                col = h("#fffce0") if abs(dx) + abs(dy) <= 1 else (GOLD if dy <= 0 else GOLD_DK)
                put(img, cx + dx, sy + dy, col)


def draw_lamppost(img: Image.Image, ox: int, oy: int) -> None:
    OUT = h("#1c1a2e")
    IRON = h("#3a3c58")
    HI = h("#6c7296")
    GLOW = h("#ffe98a")
    CORE = h("#fffde0")
    SN = h("#ffffff")
    cx = ox + 16
    # Soft warm halo
    for y in range(oy + 2, oy + 34):
        for x in range(ox + 2, ox + 30):
            d = math.hypot(x - cx, y - (oy + 18))
            if 6 < d <= 14:
                a = int((1.0 - (d - 6) / 8.0) * 95)
                put(img, x, y, (255, 224, 128, a))
    # Pole & base
    rect_fill(img, cx - 2, oy + 26, cx + 2, oy + 76, IRON)
    rect_fill(img, cx - 1, oy + 26, cx, oy + 76, HI)
    rect_fill(img, cx - 5, oy + 72, cx + 5, oy + 78, IRON)
    rect_fill(img, cx - 6, oy + 77, cx + 6, oy + 79, OUT)
    # Lantern glass & roof
    rect_fill(img, cx - 6, oy + 12, cx + 6, oy + 26, OUT)
    rect_fill(img, cx - 4, oy + 14, cx + 4, oy + 24, GLOW)
    rect_fill(img, cx - 2, oy + 16, cx + 2, oy + 22, CORE)
    rect_fill(img, cx - 7, oy + 9, cx + 7, oy + 12, IRON)
    rect_fill(img, cx - 5, oy + 7, cx + 5, oy + 9, SN)
    rect_fill(img, cx - 2, oy + 5, cx + 2, oy + 7, SN)


def draw_candy_post(img: Image.Image, ox: int, oy: int) -> None:
    OUT = h("#3e1c2e")
    RED = h("#e03452")
    WHT = h("#fff8f0")
    cx = ox + 12
    for y in range(oy + 10, oy + 62):
        for x in range(cx, cx + 8):
            if x in (cx, cx + 7) or y == oy + 61:
                put(img, x, y, OUT)
            else:
                put(img, x, y, WHT if ((x + y) // 4) % 2 == 0 else RED)
    # Curved top hook
    for y in range(oy + 4, oy + 16):
        for x in range(cx, cx + 18):
            d = math.hypot(x - (cx + 9), y - (oy + 13))
            if 5.2 <= d <= 9.2 and y <= oy + 15:
                put(img, x, y, OUT if (d < 6.1 or d > 8.3) else (WHT if ((x + y) // 4) % 2 == 0 else RED))


def draw_gift_box(img: Image.Image, ox: int, oy: int, squashed: bool = False) -> None:
    OUT = h("#3e1c2e")
    RED = h("#d83254")
    RED_HI = h("#ff6482")
    RED_DK = h("#9a1e3c")
    GOLD = h("#ffd44e")
    GOLD_HI = h("#fff4a8")
    top_y = oy + (22 if squashed else 14)
    bot_y = oy + 46
    x0 = ox + (4 if squashed else 8)
    x1 = ox + (44 if squashed else 40)
    cx = (x0 + x1) // 2
    # Box body
    rect_fill(img, x0, top_y + 4, x1, bot_y, OUT)
    rect_fill(img, x0 + 2, top_y + 6, x1 - 2, bot_y - 2, RED)
    rect_fill(img, x0 + 2, top_y + 6, x0 + 7, bot_y - 2, RED_HI)
    rect_fill(img, x1 - 7, top_y + 6, x1 - 2, bot_y - 2, RED_DK)
    # Lid
    rect_fill(img, x0 - 2, top_y, x1 + 2, top_y + 8, OUT)
    rect_fill(img, x0, top_y + 2, x1, top_y + 6, RED_HI)
    # Gold vertical & horizontal ribbon
    rect_fill(img, cx - 3, top_y + 2, cx + 3, bot_y - 2, GOLD)
    rect_fill(img, cx - 1, top_y + 2, cx + 1, bot_y - 2, GOLD_HI)
    # Bow loops on top
    rect_fill(img, cx - 9, top_y - 5, cx - 1, top_y + 2, GOLD)
    rect_fill(img, cx + 1, top_y - 5, cx + 9, top_y + 2, GOLD)
    rect_fill(img, cx - 7, top_y - 3, cx - 3, top_y, GOLD_HI)
    rect_fill(img, cx + 3, top_y - 3, cx + 7, top_y, GOLD_HI)


def draw_deco_snowman(img: Image.Image, ox: int, oy: int) -> None:
    OUT = h("#324264")
    SN = h("#f0f8ff")
    HI = h("#ffffff")
    SH = h("#b8d4ee")
    RED = h("#dc3250")
    ORG = h("#ff8a34")
    HAT = h("#302840")
    cx = ox + 24

    def disc(cy: int, r: int) -> None:
        for y in range(cy - r, cy + r + 1):
            for x in range(cx - r, cx + r + 1):
                d = math.hypot(x - cx, y - cy)
                if d <= r:
                    if d >= r - 1.3:
                        put(img, x, y, OUT)
                    elif x > cx + r * 0.35 or y > cy + r * 0.4:
                        put(img, x, y, SH)
                    elif x < cx - r * 0.25 and y < cy - r * 0.25:
                        put(img, x, y, HI)
                    else:
                        put(img, x, y, SN)

    disc(oy + 49, 13)
    disc(oy + 32, 10)
    disc(oy + 19, 8)
    # Scarf
    rect_fill(img, cx - 9, oy + 25, cx + 9, oy + 29, RED)
    rect_fill(img, cx + 3, oy + 29, cx + 7, oy + 36, RED)
    # Eyes & carrot nose
    put(img, cx - 3, oy + 17, OUT)
    put(img, cx + 3, oy + 17, OUT)
    rect_fill(img, cx, oy + 19, cx + 6, oy + 21, ORG)
    # Buttons
    put(img, cx, oy + 32, OUT)
    put(img, cx, oy + 37, OUT)
    put(img, cx, oy + 45, OUT)
    # Top hat
    rect_fill(img, cx - 9, oy + 10, cx + 9, oy + 13, HAT)
    rect_fill(img, cx - 6, oy + 2, cx + 6, oy + 10, HAT)
    rect_fill(img, cx - 6, oy + 8, cx + 6, oy + 10, RED)


def draw_cottage(img: Image.Image, ox: int, oy: int) -> None:
    OUT = h("#2c1e28")
    WOOD_DK = h("#60382a")
    WOOD_MD = h("#8a523c")
    WOOD_LT = h("#b07052")
    ROOF_DK = h("#7a1f36")
    ROOF_MD = h("#b8304c")
    SN_HI = h("#ffffff")
    SN_LT = h("#d4ecff")
    SN_SH = h("#a8c8e8")
    WIN_GLOW = h("#ffe87a")
    WIN_CORE = h("#fffce0")
    DOOR_RD = h("#c82848")
    DOOR_DK = h("#8a1834")
    WREATH = h("#2f8a52")
    WREATH_HI = h("#52b86e")
    RED = h("#ff4464")
    BRICK = h("#9a423a")
    BRICK_DK = h("#6a2826")
    ICE = h("#a8e8ff")

    # Chimney on right roof
    rect_fill(img, ox + 64, oy + 6, ox + 78, oy + 32, OUT)
    rect_fill(img, ox + 66, oy + 8, ox + 76, oy + 30, BRICK)
    rect_fill(img, ox + 72, oy + 8, ox + 76, oy + 30, BRICK_DK)
    rect_fill(img, ox + 63, oy + 4, ox + 79, oy + 9, SN_HI)
    rect_fill(img, ox + 64, oy + 9, ox + 78, oy + 11, SN_LT)

    # Log cabin walls
    rect_fill(img, ox + 14, oy + 42, ox + 82, oy + 86, OUT)
    rect_fill(img, ox + 16, oy + 44, ox + 80, oy + 84, WOOD_MD)
    for y in range(oy + 44, oy + 84, 6):
        rect_fill(img, ox + 16, y, ox + 80, y + 1, WOOD_DK)
        rect_fill(img, ox + 16, y + 1, ox + 46, y + 2, WOOD_LT)
    rect_fill(img, ox + 72, oy + 44, ox + 80, oy + 84, WOOD_DK)

    # Steep snow-capped gable roof
    cx = ox + 48
    rect_fill(img, cx - 7, oy + 11, cx + 8, oy + 12, OUT)
    for ry in range(34):
        y = oy + 12 + ry
        hw = int(6 + ry * 1.24)
        hw = min(44, hw)
        for x in range(cx - hw, cx + hw + 1):
            if x == cx - hw or x == cx + hw:
                put(img, x, y, OUT)
            elif ry < 13 or (x < cx - hw + 6) or (x > cx + hw - 6):
                put(img, x, y, SN_HI if ry < 8 else SN_LT)
            elif ry > 29:
                put(img, x, y, ROOF_DK)
            else:
                put(img, x, y, SN_LT if (ry + (x // 4)) % 5 < 3 else ROOF_MD)

    # Eave snow bank + icicles
    rect_fill(img, ox + 4, oy + 41, ox + 92, oy + 46, OUT)
    rect_fill(img, ox + 6, oy + 42, ox + 90, oy + 44, SN_HI)
    rect_fill(img, ox + 6, oy + 44, ox + 90, oy + 45, SN_SH)
    for ix in (ox + 10, ox + 22, ox + 70, ox + 82):
        for dy in range(5):
            put(img, ix, oy + 46 + dy, ICE if dy < 3 else SN_HI)

    # Door with wreath
    rect_fill(img, ox + 39, oy + 58, ox + 57, oy + 86, OUT)
    rect_fill(img, ox + 41, oy + 60, ox + 55, oy + 84, DOOR_RD)
    rect_fill(img, ox + 51, oy + 60, ox + 55, oy + 84, DOOR_DK)
    rect_fill(img, ox + 52, oy + 71, ox + 54, oy + 73, WIN_GLOW)
    # Wreath ring
    rect_fill(img, ox + 45, oy + 63, ox + 51, oy + 69, WREATH)
    rect_fill(img, ox + 47, oy + 65, ox + 49, oy + 67, DOOR_RD)
    put(img, ox + 46, oy + 64, WREATH_HI)
    put(img, ox + 48, oy + 63, RED)

    # Warm paned windows
    for wx in (ox + 21, ox + 61):
        rect_fill(img, wx, oy + 55, wx + 14, oy + 69, OUT)
        rect_fill(img, wx + 2, oy + 57, wx + 12, oy + 67, WIN_GLOW)
        rect_fill(img, wx + 4, oy + 59, wx + 10, oy + 65, WIN_CORE)
        rect_fill(img, wx + 6, oy + 57, wx + 8, oy + 67, OUT)
        rect_fill(img, wx + 2, oy + 61, wx + 12, oy + 63, OUT)
        rect_fill(img, wx - 1, oy + 68, wx + 15, oy + 71, SN_HI)

    # Snow foundation bank
    rect_fill(img, ox + 8, oy + 82, ox + 88, oy + 86, SN_HI)
    rect_fill(img, ox + 8, oy + 85, ox + 88, oy + 87, SN_SH)


def draw_sleigh(img: Image.Image, ox: int, oy: int) -> None:
    OUT = h("#3a1624")
    RED = h("#d82848")
    RED_HI = h("#ff5c78")
    RED_DK = h("#941834")
    GOLD = h("#ffd44e")
    GOLD_HI = h("#fff4aa")
    GREEN = h("#2c965c")
    BLUE = h("#48a4f0")
    WHT = h("#fff8f0")

    # Gift pile tucked inside sleigh
    rect_fill(img, ox + 22, oy + 14, ox + 44, oy + 32, OUT)
    rect_fill(img, ox + 24, oy + 16, ox + 42, oy + 30, GREEN)
    rect_fill(img, ox + 32, oy + 16, ox + 35, oy + 30, GOLD)
    rect_fill(img, ox + 42, oy + 8, ox + 62, oy + 30, OUT)
    rect_fill(img, ox + 44, oy + 10, ox + 60, oy + 28, BLUE)
    rect_fill(img, ox + 50, oy + 10, ox + 54, oy + 28, WHT)
    rect_fill(img, ox + 52, oy + 18, ox + 70, oy + 34, OUT)
    rect_fill(img, ox + 54, oy + 20, ox + 68, oy + 32, GOLD)
    rect_fill(img, ox + 60, oy + 20, ox + 62, oy + 32, RED)

    # Sleigh body
    rect_fill(img, ox + 14, oy + 28, ox + 76, oy + 48, OUT)
    rect_fill(img, ox + 16, oy + 30, ox + 74, oy + 46, RED)
    rect_fill(img, ox + 16, oy + 30, ox + 74, oy + 34, RED_HI)
    rect_fill(img, ox + 16, oy + 42, ox + 74, oy + 46, RED_DK)
    # High curved backrest on left
    rect_fill(img, ox + 10, oy + 20, ox + 22, oy + 42, OUT)
    rect_fill(img, ox + 12, oy + 22, ox + 20, oy + 40, RED)
    rect_fill(img, ox + 12, oy + 22, ox + 16, oy + 38, RED_HI)
    # Gold trim rail
    rect_fill(img, ox + 10, oy + 19, ox + 22, oy + 22, GOLD)
    rect_fill(img, ox + 20, oy + 27, ox + 78, oy + 30, GOLD_HI)
    rect_fill(img, ox + 70, oy + 24, ox + 80, oy + 32, GOLD)

    # Curved gold runners
    rect_fill(img, ox + 24, oy + 48, ox + 28, oy + 54, GOLD)
    rect_fill(img, ox + 60, oy + 48, ox + 64, oy + 54, GOLD)
    rect_fill(img, ox + 8, oy + 54, ox + 82, oy + 59, OUT)
    rect_fill(img, ox + 10, oy + 55, ox + 80, oy + 58, GOLD)
    rect_fill(img, ox + 10, oy + 55, ox + 80, oy + 56, GOLD_HI)
    # Front curl of runner
    rect_fill(img, ox + 76, oy + 49, ox + 84, oy + 58, OUT)
    rect_fill(img, ox + 78, oy + 50, ox + 82, oy + 56, GOLD)
    rect_fill(img, ox + 80, oy + 45, ox + 86, oy + 51, OUT)
    rect_fill(img, ox + 81, oy + 46, ox + 85, oy + 50, GOLD_HI)


def draw_north_pole_sign(img: Image.Image, ox: int, oy: int) -> None:
    OUT = h("#3a1c28")
    RED = h("#e03452")
    WHT = h("#fff8f2")
    GOLD = h("#ffd44e")
    WOOD = h("#a86a42")
    WOOD_DK = h("#744428")
    SN = h("#ffffff")

    cx = ox + 24
    # Candy-striped pole
    for y in range(oy + 12, oy + 69):
        for x in range(cx - 3, cx + 3):
            if x in (cx - 3, cx + 2):
                put(img, x, y, OUT)
            else:
                put(img, x, y, WHT if ((x + y) // 4) % 2 == 0 else RED)
    # Base snow mound
    rect_fill(img, cx - 10, oy + 65, cx + 10, oy + 71, OUT)
    rect_fill(img, cx - 9, oy + 66, cx + 9, oy + 70, SN)
    # Gold finial ball
    rect_fill(img, cx - 5, oy + 4, cx + 5, oy + 13, OUT)
    rect_fill(img, cx - 4, oy + 5, cx + 4, oy + 12, GOLD)
    put(img, cx - 2, oy + 6, WHT)
    # Top sign board pointing right
    rect_fill(img, ox + 8, oy + 16, ox + 42, oy + 29, OUT)
    rect_fill(img, ox + 10, oy + 18, ox + 40, oy + 27, WOOD)
    rect_fill(img, ox + 10, oy + 24, ox + 40, oy + 27, WOOD_DK)
    rect_fill(img, ox + 9, oy + 15, ox + 41, oy + 18, SN)
    # Lower sign board pointing left
    rect_fill(img, ox + 6, oy + 34, ox + 38, oy + 46, OUT)
    rect_fill(img, ox + 8, oy + 36, ox + 36, oy + 44, WOOD)
    rect_fill(img, ox + 8, oy + 41, ox + 36, oy + 44, WOOD_DK)
    rect_fill(img, ox + 7, oy + 33, ox + 37, oy + 36, SN)


def draw_chimney(img: Image.Image, ox: int, oy: int) -> None:
    OUT = h("#321a24")
    BRK = h("#aa423c")
    BRK_HI = h("#cc6456")
    BRK_DK = h("#74282a")
    MORT = h("#d8c8be")
    SN = h("#ffffff")
    SN_SH = h("#b8d8f2")
    GREEN = h("#2c8e52")
    RED = h("#ee3858")

    rect_fill(img, ox + 8, oy + 18, ox + 40, oy + 62, OUT)
    rect_fill(img, ox + 10, oy + 20, ox + 38, oy + 60, BRK)
    for row_y in range(oy + 20, oy + 60, 8):
        rect_fill(img, ox + 10, row_y, ox + 38, row_y + 1, MORT)
        off = 4 if ((row_y - oy) // 8) % 2 else 0
        for bx in range(ox + 10 + off, ox + 38, 9):
            rect_fill(img, bx, row_y, bx + 1, min(oy + 60, row_y + 8), MORT)
    rect_fill(img, ox + 10, oy + 20, ox + 16, oy + 60, BRK_HI)
    rect_fill(img, ox + 32, oy + 20, ox + 38, oy + 60, BRK_DK)
    # Thick snowy rim
    rect_fill(img, ox + 4, oy + 8, ox + 44, oy + 20, OUT)
    rect_fill(img, ox + 6, oy + 10, ox + 42, oy + 18, SN)
    rect_fill(img, ox + 6, oy + 15, ox + 42, oy + 18, SN_SH)
    # Dark soot flue inside top
    rect_fill(img, ox + 12, oy + 8, ox + 36, oy + 12, OUT)
    # Holly wreath on chimney front
    cx, cy = ox + 24, oy + 38
    rect_fill(img, cx - 6, cy - 6, cx + 6, cy + 6, OUT)
    rect_fill(img, cx - 5, cy - 5, cx + 5, cy + 5, GREEN)
    rect_fill(img, cx - 2, cy - 2, cx + 2, cy + 2, BRK)
    rect_fill(img, cx - 1, cy - 6, cx + 2, cy - 3, RED)


def draw_icicle(img: Image.Image, ox: int, oy: int) -> None:
    OUT = h("#223e68")
    ICE_DK = h("#5ca8e8")
    ICE_MD = h("#9ce0ff")
    ICE_HI = h("#ffffff")
    cx = ox + 12
    # Top frost cap
    rect_fill(img, ox + 2, oy + 1, ox + 22, oy + 6, OUT)
    rect_fill(img, ox + 3, oy + 2, ox + 21, oy + 5, ICE_HI)
    # Tapered crystal body
    for y in range(oy + 5, oy + 38):
        u = (y - (oy + 5)) / 33.0
        hw = max(0, int(round((1.0 - u) * 7.5)))
        for x in range(cx - hw, cx + hw + 1):
            if x == cx - hw or x == cx + hw or y == oy + 37:
                put(img, x, y, OUT)
            elif x < cx - 1:
                put(img, x, y, ICE_HI)
            elif x > cx + 1:
                put(img, x, y, ICE_DK)
            else:
                put(img, x, y, ICE_MD)


def draw_cocoa_mug(img: Image.Image, ox: int, oy: int) -> None:
    OUT = h("#3a1828")
    RED = h("#d83050")
    RED_HI = h("#ff6482")
    RED_DK = h("#941834")
    COCOA = h("#6e3a22")
    MARSH = h("#fffaf2")
    WHT = h("#ffffff")
    # Handle
    rect_fill(img, ox + 22, oy + 14, ox + 28, oy + 24, OUT)
    rect_fill(img, ox + 23, oy + 16, ox + 26, oy + 22, RED_DK)
    rect_fill(img, ox + 22, oy + 17, ox + 24, oy + 21, (0, 0, 0, 0))
    # Mug body
    rect_fill(img, ox + 6, oy + 10, ox + 24, oy + 29, OUT)
    rect_fill(img, ox + 8, oy + 12, ox + 22, oy + 27, RED)
    rect_fill(img, ox + 8, oy + 12, ox + 12, oy + 27, RED_HI)
    rect_fill(img, ox + 18, oy + 12, ox + 22, oy + 27, RED_DK)
    # White snowflake stripe
    rect_fill(img, ox + 8, oy + 19, ox + 22, oy + 21, WHT)
    # Rim & hot cocoa + marshmallows
    rect_fill(img, ox + 6, oy + 10, ox + 24, oy + 14, OUT)
    rect_fill(img, ox + 8, oy + 11, ox + 22, oy + 13, COCOA)
    rect_fill(img, ox + 10, oy + 9, ox + 14, oy + 12, MARSH)
    rect_fill(img, ox + 16, oy + 9, ox + 20, oy + 12, MARSH)
    # Tiny steam curls
    put(img, ox + 12, oy + 6, (255, 255, 255, 190))
    put(img, ox + 13, oy + 4, (255, 255, 255, 140))
    put(img, ox + 18, oy + 5, (255, 255, 255, 190))
    put(img, ox + 19, oy + 3, (255, 255, 255, 140))


def draw_present_pile(img: Image.Image, ox: int, oy: int) -> None:
    OUT = h("#321828")
    def box(bx: int, by: int, bw: int, bh: int, body: tuple[int, int, int, int], rib: tuple[int, int, int, int]) -> None:
        rect_fill(img, bx, by, bx + bw, by + bh, OUT)
        rect_fill(img, bx + 1, by + 1, bx + bw - 1, by + bh - 1, body)
        mx = bx + bw // 2
        my = by + bh // 2
        rect_fill(img, mx - 1, by + 1, mx + 1, by + bh - 1, rib)
        rect_fill(img, bx + 1, my - 1, bx + bw - 1, my + 1, rib)
        rect_fill(img, mx - 3, by - 2, mx + 3, by + 1, rib)
    box(ox + 2, oy + 20, 18, 18, h("#2c9c5e"), h("#ffd44e"))
    box(ox + 18, oy + 16, 20, 22, h("#d83254"), h("#fff4a8"))
    box(ox + 10, oy + 6, 15, 15, h("#4098f0"), h("#ff6482"))


def build_winter_props() -> Image.Image:
    img = Image.new("RGBA", (384, 256), (0, 0, 0, 0))
    # Row 1 (preserved exact rects)
    draw_tree(img, 0, 0, 64, 96, grand=False)
    draw_lamppost(img, 64, 0)
    draw_candy_post(img, 96, 0)
    draw_gift_box(img, 128, 0, squashed=False)
    draw_gift_box(img, 176, 0, squashed=True)
    draw_deco_snowman(img, 224, 0)
    draw_tree(img, 272, 0, 96, 128, grand=True)
    # Row 2 (new village & setpiece props)
    draw_cottage(img, 0, 128)
    draw_sleigh(img, 96, 128)
    draw_north_pole_sign(img, 192, 128)
    draw_chimney(img, 240, 128)
    draw_icicle(img, 288, 128)
    draw_cocoa_mug(img, 312, 128)
    draw_present_pile(img, 344, 128)
    return img


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    sky_path = OUT_DIR / "bg_winter_sky.png"
    props_path = OUT_DIR / "winter_props.png"
    build_winter_sky().save(sky_path)
    build_winter_props().save(props_path)
    print(f"Saved {sky_path} (896x308)")
    print(f"Saved {props_path} (384x256)")


if __name__ == "__main__":
    main()
