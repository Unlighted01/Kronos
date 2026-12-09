"""
Production Door-Accurate (~22px tall) High-Detail 6-Layer Modular Paper-Doll Hero Atlas
for Kronos RPG.

Outputs res://content/rpg/actors/heroes.png (52x48 cells, 38 cols x 41 modular rows)
preserving the strict 8-atlas ContentCatalog ceiling.

Design Spec:
  - Door-accurate heroic height (~22px base body, ~24-26px with wizard hats/plumes) matching
    the ~21-24px doorways of the Cottage, Blacksmith, Town Hall, Barracks, Med Camp & Tavern.
  - Clean classic pixel-RPG face: NO mouth pixel — expressive colored eyes + sculpted hair.
  - Full 4-tone volumetric shading, billowing animated capes, sculpted helms/hoods/diadems,
    beveled shields, floating grimoire, and luminous attack crescent/arrow/arcane VFX.
  - 6 independent composited paper-doll layers:
      [back/cape] -> [base_body] -> [armor/robe] -> [head/helm] -> [weapon] -> [offhand]
"""
from __future__ import annotations

import math
from pathlib import Path
from PIL import Image

CELL_W, CELL_H = 52, 48
CX, FOOT_Y = 24, 44  # Hero foot anchor inside 52x48 cell (generous room for capes & attack arcs!)

# Harmonized Kronos 4-Tone Volumetric Pixel Palette
INK       = (32, 22, 30, 255)

SKIN_SH   = (194, 134, 98, 255)
SKIN_MD   = (232, 178, 136, 255)
SKIN_LT   = (252, 214, 178, 255)
SKIN_HI   = (255, 238, 218, 255)

HAIR_BLD  = ((132, 82, 28, 255),  (192, 136, 48, 255), (238, 192, 82, 255), (255, 234, 152, 255))
HAIR_AUB  = ((86, 34, 28, 255),   (144, 62, 38, 255),  (196, 102, 58, 255), (236, 154, 102, 255))
HAIR_SLV  = ((86, 98, 122, 255),  (142, 158, 186, 255),(202, 216, 238, 255),(242, 248, 255, 255))

EYE_BL    = (42, 114, 218, 255)
EYE_EM    = (46, 168, 88, 255)
EYE_AM    = (164, 82, 236, 255)

ST_DK, ST_MD, ST_LT, ST_HI = (54, 62, 80, 255),  (102, 114, 138, 255), (166, 182, 206, 255), (234, 244, 255, 255)
OB_DK, OB_MD, OB_LT, OB_HI = (28, 24, 38, 255),  (54, 50, 74, 255),    (96, 94, 128, 255),   (160, 166, 204, 255)
GD_DK, GD_MD, GD_LT, GD_HI = (128, 76, 20, 255), (198, 138, 36, 255),  (246, 198, 72, 255),  (255, 244, 178, 255)
LT_DK, LT_MD, LT_LT, LT_HI = (64, 38, 26, 255),  (114, 68, 42, 255),   (166, 110, 66, 255),  (214, 160, 106, 255)
WD_DK, WD_MD, WD_LT, WD_HI = (72, 46, 28, 255),  (120, 78, 44, 255),   (168, 118, 68, 255),  (212, 166, 108, 255)

CR_DK, CR_MD, CR_LT, CR_HI = (92, 20, 32, 255),  (164, 36, 46, 255),   (222, 74, 72, 255),   (255, 148, 132, 255)
EM_DK, EM_MD, EM_LT, EM_HI = (24, 58, 40, 255),  (48, 108, 64, 255),   (94, 168, 88, 255),   (162, 226, 128, 255)
BL_DK, BL_MD, BL_LT, BL_HI = (24, 40, 86, 255),  (48, 82, 156, 255),   (94, 144, 222, 255),  (176, 218, 255, 255)
VL_DK, VL_MD, VL_LT, VL_HI = (42, 24, 68, 255),  (86, 48, 138, 255),   (150, 94, 214, 255),  (222, 184, 255, 255)
CN_DK, CN_MD, CN_LT, CN_HI = (20, 120, 168, 255),(52, 194, 242, 255),  (148, 238, 255, 255), (244, 254, 255, 255)
WH_DK, WH_MD, WH_LT, WH_HI = (140, 146, 164, 255),(194, 200, 216, 255),(232, 236, 246, 255),(255, 255, 255, 255)
SL_DK, SL_MD               = (68, 66, 82, 255),  (108, 108, 126, 255)
F_ORG, F_WHT               = (244, 126, 42, 255),(255, 248, 206, 255)

CLIP_DEFS = [
    ("idle",     6,  7, True,  -1),
    ("walk",     6, 10, True,  -1),
    ("attack01", 6, 12, False,  2),
    ("attack02", 6, 12, False,  2),
    ("attack03", 6, 11, False,  2),
    ("hurt",     4, 11, False, -1),
    ("death",    4,  8, False, -1),
]

LAYERS = [
    ("base", "alden"), ("base", "lyra"), ("base", "soren"),
    ("back", "crimson_cape"), ("back", "royal_mantle"), ("back", "oak_quiver"),
    ("back", "leaf_cloak"), ("back", "shadow_mantle"), ("back", "arcane_stole"), ("back", "sage_cloak"),
    ("armor", "paladin_t1"), ("armor", "paladin_t2"), ("armor", "paladin_t3"),
    ("armor", "ranger_t1"),  ("armor", "ranger_t2"),  ("armor", "ranger_t3"),
    ("armor", "mage_t1"),    ("armor", "mage_t2"),    ("armor", "mage_t3"),
    ("head", "paladin_t1"),  ("head", "paladin_t2"),  ("head", "paladin_t3"),
    ("head", "ranger_t1"),   ("head", "ranger_t2"),   ("head", "ranger_t3"),
    ("head", "mage_t1"),     ("head", "mage_t2"),     ("head", "mage_t3"),
    ("weapon", "iron_mace"),      ("weapon", "sunblade"),   ("weapon", "runehammer"),
    ("weapon", "oak_bow"),        ("weapon", "elven_bow"),  ("weapon", "void_bow"),
    ("weapon", "sapphire_staff"), ("weapon", "star_staff"), ("weapon", "astral_staff"),
    ("offhand", "sunshield"), ("offhand", "radiant_kite"), ("offhand", "aegis_tower"), ("offhand", "floating_tome"),
]


def px(im: Image.Image, x: int, y: int, c: tuple[int, int, int, int]) -> None:
    if 0 <= x < im.width and 0 <= y < im.height:
        im.putpixel((x, y), c)


def fill_rect(im: Image.Image, x0: int, y0: int, x1: int, y1: int, c: tuple[int, int, int, int]) -> None:
    for y in range(int(y0), int(y1) + 1):
        for x in range(int(x0), int(x1) + 1):
            px(im, x, y, c)


def hline(im: Image.Image, x0: int, x1: int, y: int, c: tuple[int, int, int, int]) -> None:
    if x0 > x1:
        x0, x1 = x1, x0
    for x in range(int(x0), int(x1) + 1):
        px(im, x, y, c)


def vline(im: Image.Image, x: int, y0: int, y1: int, c: tuple[int, int, int, int]) -> None:
    if y0 > y1:
        y0, y1 = y1, y0
    for y in range(int(y0), int(y1) + 1):
        px(im, x, y, c)


def line_px(im: Image.Image, x0: float, y0: float, x1: float, y1: float, c: tuple[int, int, int, int]) -> None:
    ix0, iy0, ix1, iy1 = int(round(x0)), int(round(y0)), int(round(x1)), int(round(y1))
    steps = max(abs(ix1 - ix0), abs(iy1 - iy0), 1)
    for i in range(steps + 1):
        px(im, int(round(ix0 + (ix1 - ix0) * i / steps)), int(round(iy0 + (iy1 - iy0) * i / steps)), c)


def outline_silhouette(im: Image.Image, col: tuple[int, int, int, int] = INK) -> Image.Image:
    w, h = im.size
    out = im.copy()
    src = im.load()
    dst = out.load()
    for y in range(h):
        for x in range(w):
            if src[x, y][3] == 0:
                for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                    nx, ny = x + dx, y + dy
                    if 0 <= nx < w and 0 <= ny < h and src[nx, ny][3] > 210:
                        dst[x, y] = col
                        break
    return out


def apply_crimson_tint(im: Image.Image, strong: bool) -> Image.Image:
    out = im.copy()
    p = out.load()
    w, h = out.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = p[x, y]
            if a > 200:
                if strong:
                    p[x, y] = (min(255, int(r * 0.78 + 72)), int(g * 0.56), int(b * 0.58), a)
                else:
                    p[x, y] = (min(255, int(r * 0.90 + 36)), int(g * 0.78), int(b * 0.80), a)
    return out


# =============================================================================
# 1. POSE KINEMATICS (door-accurate 22px chibi-RPG stride & action!)
# =============================================================================
def get_pose(clip: str, f: int) -> dict:
    if clip == "idle":
        bob = [0, 0, 1, 1, 0, 0][f]
        cape = [0, 1, 2, 1, 0, -1][f]
        return {
            "body_dx": 0, "body_dy": bob, "head_dx": 0, "head_dy": bob,
            "bl_x": -2, "bl_y": 0, "fl_x": 1, "fl_y": 0,
            "ba_dx": 0, "ba_dy": bob, "fa_dx": 0, "fa_dy": bob,
            "cape": cape, "atk": 0, "atk_heavy": False, "hurt": 0, "death": 0,
        }
    elif clip == "walk":
        bob  = [0, -1, -1, 0, -1, -1][f]
        bl_x = [-3, -1,  1,  3,  1, -1][f]
        bl_y = [ 0,  0, -1,  0, -1,  0][f]
        fl_x = [ 3,  1, -1, -3, -1,  1][f]
        fl_y = [ 0, -1,  0,  0,  0, -1][f]
        ba_dx = [ 2,  1, -1, -2, -1,  1][f]
        fa_dx = [-2, -1,  1,  2,  1, -1][f]
        cape = [1, 2, 3, 2, 3, 2][f]
        return {
            "body_dx": 0, "body_dy": bob, "head_dx": 0, "head_dy": bob,
            "bl_x": bl_x, "bl_y": bl_y, "fl_x": fl_x, "fl_y": fl_y,
            "ba_dx": ba_dx, "ba_dy": bob, "fa_dx": fa_dx, "fa_dy": bob,
            "cape": cape, "atk": 0, "atk_heavy": False, "hurt": 0, "death": 0,
        }
    elif clip in ("attack01", "attack02", "attack03"):
        heavy = (clip == "attack02")
        body_dx = [0, -1,  3 if heavy else 2,  2,  1, 0][f]
        body_dy = [0, -2 if heavy else -1,  1,  0,  0, 0][f]
        head_dx = [0, -1,  3 if heavy else 2,  2,  1, 0][f]
        bl_x    = [-2, -3, -2, -2, -2, -2][f]
        fl_x    = [ 1,  1,  4,  3,  2,  1][f]
        fa_dx   = [ 0, -2,  4,  3,  1,  0][f]
        fa_dy   = [ 0, -2,  1,  1,  0,  0][f]
        ba_dx   = [ 0, -1, -2, -1,  0,  0][f]
        cape    = [1, -1,  4,  3,  2,  1][f]
        return {
            "body_dx": body_dx, "body_dy": body_dy, "head_dx": head_dx, "head_dy": body_dy,
            "bl_x": bl_x, "bl_y": 0, "fl_x": fl_x, "fl_y": 0,
            "ba_dx": ba_dx, "ba_dy": body_dy, "fa_dx": fa_dx, "fa_dy": fa_dy,
            "cape": cape, "atk": f, "atk_heavy": heavy, "hurt": 0, "death": 0,
        }
    elif clip == "hurt":
        dx = [-3, -2, -1, 0][f]
        return {
            "body_dx": dx, "body_dy": 0, "head_dx": dx - 1, "head_dy": 0,
            "bl_x": -3, "bl_y": 0, "fl_x": 1, "fl_y": 0,
            "ba_dx": dx, "ba_dy": -1, "fa_dx": dx, "fa_dy": -1,
            "cape": -1 if f < 2 else 0, "atk": 0, "atk_heavy": False,
            "hurt": 2 if f == 0 else (1 if f == 1 else 0), "death": 0,
        }
    else:  # death (4 frames: stagger -> kneel -> slump -> downed)
        drop = [1, 4, 6, 7][f]
        dx   = [-1, -2, -3, -3][f]
        return {
            "body_dx": dx, "body_dy": drop, "head_dx": dx + (1 if f >= 2 else 0), "head_dy": drop + (1 if f >= 2 else 0),
            "bl_x": -3, "bl_y": 0, "fl_x": 2, "fl_y": 0,
            "ba_dx": 1, "ba_dy": drop, "fa_dx": -1, "fa_dy": drop,
            "cape": 2 if f < 2 else 3, "atk": 0, "atk_heavy": False, "hurt": 1 if f == 0 else 0, "death": f + 1,
        }


# =============================================================================
# 2. LAYER 0: BACK / BILLOWING CAPES / QUIVER / ARCHMAGE HALO (compact 22px scale)
# =============================================================================
def draw_back_piece(kind: str, pose: dict) -> Image.Image:
    im = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    if kind == "none":
        return im
    bx = CX + pose["body_dx"]
    by = FOOT_Y + pose["body_dy"]
    sw = pose["cape"]
    max_y = FOOT_Y - 1

    def draw_billowing_cape(c_dk, c_md, c_lt, c_hi, trim, length=12, width=7, split=False):
        top_y = by - 14
        for i in range(length):
            y = top_y + i
            if y > max_y:
                break
            t = i / max(1, length - 1)
            wave = int(round(math.sin(t * 2.4 + sw * 0.45) * (0.8 + t * 1.0)))
            left_x = bx - 4 - int(t * (width + 1 + sw * 0.55)) + wave
            right_x = bx + 1 - int(t * 1.5)
            for x in range(left_x, right_x + 1):
                if split and i > length - 4 and x == (left_x + right_x) // 2:
                    continue
                if (i >= length - 2 or y >= max_y - 1) and trim is not None:
                    px(im, x, y, trim)
                elif x <= left_x + 1:
                    px(im, x, y, c_lt if t < 0.7 else c_hi)
                elif (x + i) % 4 == 0 and x < right_x - 1:
                    px(im, x, y, c_dk)
                elif x >= right_x:
                    px(im, x, y, c_dk)
                else:
                    px(im, x, y, c_md if t < 0.6 else c_lt)

    if kind == "crimson_cape":
        draw_billowing_cape(CR_DK, CR_MD, CR_LT, CR_HI, GD_LT, length=11, width=6)
    elif kind == "royal_mantle":
        draw_billowing_cape(CR_DK, CR_MD, CR_LT, CR_HI, GD_HI, length=13, width=8)
        for dx in range(-6, 2):
            px(im, bx + dx, by - 14, WH_HI if dx % 2 == 0 else WH_LT)
    elif kind == "oak_quiver":
        qx, qy = bx - 5, by - 15
        for i in range(6):
            if qy + i <= max_y:
                px(im, qx + i // 3, qy + i, LT_DK)
                px(im, qx + 1 + i // 3, qy + i, LT_LT)
        px(im, qx - 1, qy - 2, CR_LT); px(im, qx, qy - 1, WD_LT)
        px(im, qx + 1, qy - 3, WH_HI); px(im, qx + 1, qy - 2, WD_LT)
    elif kind == "leaf_cloak":
        draw_billowing_cape(EM_DK, EM_MD, EM_LT, EM_HI, EM_HI, length=11, width=6, split=True)
        px(im, bx - 5, by - 17, WH_HI); px(im, bx - 4, by - 16, WD_LT)
        px(im, bx - 3, by - 17, CR_LT)
    elif kind == "shadow_mantle":
        draw_billowing_cape(OB_DK, VL_DK, VL_MD, VL_LT, CN_LT, length=13, width=8, split=True)
    elif kind == "arcane_stole":
        draw_billowing_cape(BL_DK, BL_MD, BL_LT, CN_LT, GD_LT, length=12, width=7)
    elif kind == "sage_cloak":
        draw_billowing_cape(CR_DK, CR_MD, CR_LT, GD_LT, GD_HI, length=13, width=8)
        if pose["death"] == 0:
            hc_x, hc_y = bx, by - 20
            for deg in range(-155, -20, 15):
                rad = math.radians(deg)
                hx = int(round(hc_x + math.cos(rad) * 7.5))
                hy = int(round(hc_y + math.sin(rad) * 6.0))
                px(im, hx, hy, GD_HI if (deg + sw * 15) % 30 == 0 else GD_MD)
                if deg in (-140, -95, -50):
                    px(im, hx, hy - 1, CN_HI)
    return outline_silhouette(im, INK)


# =============================================================================
# 3. LAYER 1: DOOR-ACCURATE 22PX SCULPTED 3/4 BASE BODY (EYES ONLY — NO MOUTH!)
# =============================================================================
def draw_base_body(hero: str, pose: dict) -> Image.Image:
    im = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    bx = CX + pose["body_dx"]
    by = FOOT_Y + pose["body_dy"]
    hx = CX + pose["head_dx"]
    hy = FOOT_Y + pose["head_dy"]

    if hero == "alden":
        hair, eye_c = HAIR_BLD, EYE_BL
        tunic = (WH_DK, WH_MD, WH_LT, WH_HI)
        pants = (SL_DK, SL_MD)
    elif hero == "lyra":
        hair, eye_c = HAIR_AUB, EYE_EM
        tunic = (EM_DK, EM_MD, EM_LT, EM_HI)
        pants = (LT_DK, LT_MD)
    else:
        hair, eye_c = HAIR_SLV, EYE_AM
        tunic = (BL_DK, BL_MD, BL_LT, BL_HI)
        pants = (OB_DK, OB_MD)

    # Back arm (peeking on right)
    bax = bx + 3 + pose["ba_dx"]
    bay = by - 13 + pose["ba_dy"]
    for i in range(4):
        if bay + i < FOOT_Y:
            px(im, bax, bay + i, tunic[1] if i < 2 else SKIN_MD)
            px(im, bax + 1, bay + i, tunic[0] if i < 2 else SKIN_LT)

    # Legs & boots (height 6px: FOOT_Y-6 .. FOOT_Y-1)
    if pose["death"] >= 2:
        fill_rect(im, bx - 4, FOOT_Y - 4, bx + 3, FOOT_Y - 2, pants[0])
        fill_rect(im, bx - 5, FOOT_Y - 3, bx - 3, FOOT_Y - 1, LT_DK)
        fill_rect(im, bx + 2, FOOT_Y - 3, bx + 4, FOOT_Y - 1, LT_MD)
    else:
        for lx, ly, front in ((bx + pose["bl_x"], FOOT_Y + pose["bl_y"], False), (bx + pose["fl_x"], FOOT_Y + pose["fl_y"], True)):
            # Thigh
            fill_rect(im, lx - 1, ly - 6, lx, ly - 4, pants[0] if not front else pants[1])
            px(im, lx, ly - 6, pants[1])
            # Boot with toe
            fill_rect(im, lx - 1, ly - 3, lx + 1, ly - 1, LT_DK)
            px(im, lx, ly - 3, LT_MD)
            px(im, lx, ly - 2, LT_MD if not front else LT_LT)
            px(im, lx + 1, ly - 2, LT_LT)

    # Tapered 3/4 torso (height 8px: by-14 .. by-7, width 7px)
    for dy, (xl, xr) in enumerate([(-3, 3), (-3, 3), (-3, 3), (-2, 3), (-2, 3), (-3, 3), (-3, 3), (-3, 3)]):
        y = by - 14 + dy
        if y >= FOOT_Y:
            continue
        for dx in range(xl, xr + 1):
            if dy == 5:  # belt
                px(im, bx + dx, y, GD_LT if dx in (0, 1) else LT_DK)
            elif dx == xl:
                px(im, bx + dx, y, tunic[0])
            elif dx in (0, 1) and dy < 5:
                px(im, bx + dx, y, tunic[3] if (dx == 1 and dy == 1) else tunic[2])
            else:
                px(im, bx + dx, y, tunic[1])

    # Front arm (left foreground shoulder + hand)
    fax, fay = bx - 4 + pose["fa_dx"], by - 13 + pose["fa_dy"]
    fill_rect(im, fax, fay, fax + 1, min(FOOT_Y - 1, fay + 1), tunic[1])
    px(im, fax + 1, fay, tunic[2])
    if fay + 2 < FOOT_Y:
        fill_rect(im, fax, fay + 2, fax + 1, min(FOOT_Y - 1, fay + 4), SKIN_MD)
        px(im, fax + 1, fay + 3, SKIN_LT)

    # Sculpted 3/4 Oval Head (8px tall: hy-22 .. hy-15, width 8px — NO MOUTH, JUST EXPRESSIVE EYES!)
    head_rows = [
        (-2, 2), (-3, 3), (-4, 3), (-4, 4), (-4, 4), (-4, 4), (-3, 3), (-2, 2),
    ]
    for i, (xl, xr) in enumerate(head_rows):
        y = hy - 22 + i
        for dx in range(xl, xr + 1):
            if i <= 1:
                px(im, hx + dx, y, hair[1])
            elif dx <= xl + 1:
                px(im, hx + dx, y, SKIN_SH)
            elif i == 7:
                px(im, hx + dx, y, SKIN_SH if dx < 0 else SKIN_MD)
            elif dx >= 0 and i in (3, 4):
                px(im, hx + dx, y, SKIN_HI if (dx == 1 and i == 3) else SKIN_LT)
            else:
                px(im, hx + dx, y, SKIN_MD)

    # Expressive 2px-tall colored RPG eyes (NO mouth, super clean pixel-art charm!)
    for ex in (hx + 0, hx + 3):
        if pose["death"] >= 2:
            px(im, ex, hy - 17, INK)
        else:
            px(im, ex, hy - 18, INK)
            px(im, ex, hy - 17, eye_c)
            if ex == hx + 0:
                px(im, ex - 1, hy - 18, WH_HI)  # subtle eye sparkle on near eye
    # Soft warm cheek blush only (zero mouth pixel!)
    px(im, hx - 1, hy - 16, (238, 162, 138, 255))

    # Class-distinct sculpted hair
    if hero == "alden":
        for dx in range(-3, 4):
            px(im, hx + dx, hy - 23, hair[2] if -1 <= dx <= 2 else hair[1])
            px(im, hx + dx, hy - 22, hair[3] if 0 <= dx <= 2 else hair[2])
        for dx in range(-4, 5):
            px(im, hx + dx, hy - 21, hair[1] if dx < -1 else (hair[2] if dx < 3 else hair[1]))
        px(im, hx - 1, hy - 20, hair[2]); px(im, hx + 1, hy - 20, hair[2])
        fill_rect(im, hx - 4, hy - 20, hx - 2, hy - 17, hair[0])
        vline(im, hx - 3, hy - 20, hy - 17, hair[1])
    elif hero == "lyra":
        for dx in range(-3, 4):
            px(im, hx + dx, hy - 23, hair[2] if dx >= -1 else hair[1])
            px(im, hx + dx, hy - 22, hair[3] if 0 <= dx <= 2 else hair[2])
        for dx in range(-4, 4):
            px(im, hx + dx, hy - 21, hair[1] if dx < 0 else hair[2])
        px(im, hx + 1, hy - 20, hair[2])
        fill_rect(im, hx - 4, hy - 20, hx - 2, hy - 16, hair[0])
        vline(im, hx - 3, hy - 20, hy - 17, hair[1])
        # Cute swaying ponytail + crimson ribbon!
        sw = pose["cape"] // 2
        px(im, hx - 5, hy - 19, CR_LT)
        for i in range(4):
            tx = hx - 6 - (i // 2) - (sw if i > 1 else 0)
            px(im, tx, hy - 18 + i, hair[1] if i < 3 else hair[0])
            px(im, tx + 1, hy - 18 + i, hair[2] if i < 2 else hair[1])
    else:
        for dx in range(-3, 4):
            px(im, hx + dx, hy - 23, hair[2] if dx > -2 else hair[1])
            px(im, hx + dx, hy - 22, hair[3] if -1 <= dx <= 2 else hair[2])
        for dx in range(-4, 5):
            px(im, hx + dx, hy - 21, hair[2] if dx > -2 else hair[1])
        px(im, hx + 1, hy - 20, hair[3]); px(im, hx + 2, hy - 19, hair[2])
        fill_rect(im, hx - 5, hy - 20, hx - 2, hy - 16, hair[0])
        vline(im, hx - 4, hy - 20, hy - 16, hair[1])
        vline(im, hx - 3, hy - 19, hy - 16, hair[2])

    return outline_silhouette(im, INK)


# =============================================================================
# 4. LAYER 2: HIGH-DETAIL 22PX CHEST ARMOR, PAULDRONS, ROBES & GREAVES
# =============================================================================
def draw_armor_piece(kind: str, pose: dict) -> Image.Image:
    im = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    if kind == "none":
        return im
    bx = CX + pose["body_dx"]
    by = FOOT_Y + pose["body_dy"]
    blx, bly = bx + pose["bl_x"], FOOT_Y + pose["bl_y"]
    flx, fly = bx + pose["fl_x"], FOOT_Y + pose["fl_y"]
    fax, fay = bx - 4 + pose["fa_dx"], by - 13 + pose["fa_dy"]
    max_y = FOOT_Y - 1

    def draw_plate_set(c_dk, c_md, c_lt, c_hi, trim, tabard_dk, tabard_lt, chest_gem=None):
        for dy in range(8):
            y = by - 14 + dy
            if y > max_y:
                continue
            xl = -3 if dy < 3 or dy > 5 else -2
            xr = 3
            for dx in range(xl, xr + 1):
                if dy == 5:
                    px(im, bx + dx, y, trim if dx in (0, 1) else c_dk)
                elif dy >= 6:
                    if dx in (0, 1):
                        px(im, bx + dx, y, tabard_lt if dx == 1 else tabard_dk)
                    else:
                        px(im, bx + dx, y, c_lt if dx > 0 else c_md)
                elif dx == xl:
                    px(im, bx + dx, y, c_dk)
                elif dy in (1, 2) and dx in (0, 1):
                    px(im, bx + dx, y, c_hi if dx == 1 else c_lt)
                else:
                    px(im, bx + dx, y, c_lt if dx >= 0 and dy < 4 else c_md)
        hline(im, bx - 2, bx + 2, by - 14, trim)
        if chest_gem:
            px(im, bx + 0, by - 12, chest_gem[0])
            px(im, bx + 1, by - 12, chest_gem[1])
            px(im, bx + 1, by - 11, chest_gem[0])
        else:
            vline(im, bx + 1, by - 13, by - 10, trim)
            hline(im, bx, bx + 2, by - 12, trim)
        # Sculpted layered shoulder pauldrons + gauntlet cuff
        fill_rect(im, fax - 1, fay - 1, fax + 2, min(max_y, fay + 1), c_md)
        hline(im, fax, fax + 1, fay - 1, c_hi)
        if fay + 1 <= max_y:
            hline(im, fax - 1, fax + 2, fay + 1, trim)
        fill_rect(im, bx + 3, by - 14, bx + 4, min(max_y, by - 12), c_lt)
        if by - 12 <= max_y:
            px(im, bx + 4, by - 12, trim)
        if fay + 3 <= max_y:
            fill_rect(im, fax, fay + 3, fax + 1, min(max_y, fay + 4), c_lt)
        # Armored knee-cops & sabatons
        if pose["death"] < 2:
            for lx, ly in ((blx, bly), (flx, fly)):
                fill_rect(im, lx - 1, ly - 5, lx + 1, ly - 1, c_dk)
                vline(im, lx, ly - 5, ly - 2, c_lt)
                px(im, lx, ly - 5, c_hi)
                px(im, lx + 1, ly - 2, trim)

    if kind == "paladin_t1":
        draw_plate_set(ST_DK, ST_MD, ST_LT, ST_HI, GD_MD, BL_DK, BL_LT)
    elif kind == "paladin_t2":
        draw_plate_set(ST_DK, ST_LT, WH_LT, WH_HI, GD_LT, CR_DK, CR_LT)
    elif kind == "paladin_t3":
        draw_plate_set(OB_DK, OB_MD, OB_LT, OB_HI, GD_HI, BL_DK, CN_LT, chest_gem=(CN_MD, CN_HI))
    elif kind in ("ranger_t1", "ranger_t2", "ranger_t3"):
        if kind == "ranger_t1":
            c_dk, c_md, c_lt, c_hi, trim, acc = EM_DK, EM_MD, EM_LT, EM_HI, LT_LT, GD_MD
        elif kind == "ranger_t2":
            c_dk, c_md, c_lt, c_hi, trim, acc = EM_DK, EM_MD, EM_LT, EM_HI, GD_LT, GD_HI
        else:
            c_dk, c_md, c_lt, c_hi, trim, acc = OB_DK, VL_DK, VL_MD, VL_LT, CN_LT, CN_HI
        for dy in range(8):
            y = by - 14 + dy
            if y > max_y:
                continue
            xl = -3 if dy < 3 or dy > 5 else -2
            xr = 3
            for dx in range(xl, xr + 1):
                if dy == 5:
                    px(im, bx + dx, y, acc if dx in (0, 1) else LT_DK)
                elif dy >= 6 and dx == 0:
                    continue
                elif dx == xl:
                    px(im, bx + dx, y, c_dk)
                elif dx in (0, 1) and dy < 5:
                    px(im, bx + dx, y, c_lt if dy < 3 else c_md)
                else:
                    px(im, bx + dx, y, c_md)
        for i in range(5):
            if by - 13 + i <= max_y:
                px(im, bx - 2 + i, by - 13 + i, trim)
        fill_rect(im, fax - 1, fay - 1, fax + 1, min(max_y, fay + 1), LT_MD)
        hline(im, fax, fax + 1, fay - 1, LT_HI)
        if fay + 1 <= max_y:
            px(im, fax + 1, fay + 1, acc)
        if pose["death"] < 2:
            for lx, ly in ((blx, bly), (flx, fly)):
                fill_rect(im, lx - 1, ly - 4, lx + 1, ly - 1, LT_DK if kind != "ranger_t3" else OB_DK)
                hline(im, lx - 1, lx, ly - 4, trim)
                px(im, lx, ly - 3, LT_MD if kind != "ranger_t3" else VL_DK)
                px(im, lx + 1, ly - 2, LT_LT if kind != "ranger_t3" else CN_LT)
    elif kind in ("mage_t1", "mage_t2", "mage_t3"):
        if kind == "mage_t1":
            c_dk, c_md, c_lt, c_hi, trim, stole = BL_DK, BL_MD, BL_LT, BL_HI, GD_LT, BL_LT
        elif kind == "mage_t2":
            c_dk, c_md, c_lt, c_hi, trim, stole = BL_DK, BL_MD, CN_MD, CN_HI, GD_HI, WH_LT
        else:
            c_dk, c_md, c_lt, c_hi, trim, stole = CR_DK, CR_MD, CR_LT, CR_HI, GD_HI, OB_MD
        for dy in range(12):
            y = by - 14 + dy
            if y > max_y:
                continue
            t = dy / 11.0
            xl = -3 - int(t * 1.8)
            xr = 3 + int(t * 1.5)
            for dx in range(xl, xr + 1):
                if dy == 11 or y == max_y:
                    px(im, bx + dx, y, trim)
                elif dy == 5:
                    px(im, bx + dx, y, trim if dx in (-1, 0, 1) else c_dk)
                elif dx == 1:
                    px(im, bx + dx, y, trim)
                elif dx == xl or dx == xr:
                    px(im, bx + dx, y, c_dk)
                elif dx == 0 and dy < 10:
                    px(im, bx + dx, y, c_lt)
                else:
                    px(im, bx + dx, y, c_md)
        fill_rect(im, bx - 4, by - 14, bx + 4, min(max_y, by - 12), stole)
        hline(im, bx - 3, bx + 3, by - 14, trim)
        if by - 12 <= max_y:
            hline(im, bx - 4, bx + 4, by - 12, trim)
        px(im, bx + 1, by - 13, CN_HI if kind != "mage_t3" else VL_HI)
        fill_rect(im, fax - 1, fay, fax + 1, min(max_y, fay + 3), c_md)
        if fay + 3 <= max_y:
            hline(im, fax - 1, fax + 1, fay + 3, trim)

    return outline_silhouette(im, INK)


# =============================================================================
# 5. LAYER 3: SCULPTED 22PX HELMS, HOODS, HATS & DIADEMS
# =============================================================================
def draw_head_piece(kind: str, pose: dict) -> Image.Image:
    im = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    if kind == "none":
        return im
    hx = CX + pose["head_dx"]
    hy = FOOT_Y + pose["head_dy"]
    sw = pose["cape"] // 2

    if kind == "paladin_t1":
        for dy, (xl, xr) in enumerate([(-2, 3), (-3, 4), (-4, 4), (-4, 5), (-4, 5), (-4, 4), (-4, 4), (-3, 3), (-2, 2)]):
            y = hy - 23 + dy
            for dx in range(xl, xr + 1):
                if dy == 3 and 0 <= dx <= 4:
                    px(im, hx + dx, y, INK)
                elif dy == 0:
                    px(im, hx + dx, y, ST_HI if dx >= 0 else ST_LT)
                elif dy in (1, 2):
                    px(im, hx + dx, y, ST_HI if dx == 1 else (ST_LT if dx > -2 else ST_MD))
                elif dy >= 7:
                    px(im, hx + dx, y, ST_DK if dx < 0 else ST_MD)
                else:
                    px(im, hx + dx, y, ST_LT if dx > 0 else (ST_MD if dx > -3 else ST_DK))
        for i in range(4):
            px(im, hx - 2 - i, hy - 24 - (i % 2), CR_HI if i < 2 else CR_MD)

    elif kind == "paladin_t2":
        for dy, (xl, xr) in enumerate([(-2, 3), (-4, 4), (-4, 4), (-4, 4), (-4, 4), (-4, 4), (-4, 4), (-3, 3), (-2, 2)]):
            y = hy - 23 + dy
            for dx in range(xl, xr + 1):
                if dx == 2 or (dy == 3 and -1 <= dx <= 4):
                    px(im, hx + dx, y, GD_HI if dy < 3 else GD_LT)
                elif dy == 4 and dx in (0, 1, 3):
                    px(im, hx + dx, y, INK)
                elif dy == 8:
                    px(im, hx + dx, y, GD_MD if dx >= 0 else ST_DK)
                elif dy <= 1:
                    px(im, hx + dx, y, WH_HI if dx >= 0 else ST_LT)
                else:
                    px(im, hx + dx, y, WH_LT if dx >= 0 else ST_MD)
        for i in range(5):
            py = hy - 25 - (1 if i in (1, 2) else 0) + (1 if i >= 4 else 0)
            px(im, hx - 1 - i, py, CR_HI if i < 2 else CR_LT)
            px(im, hx - 1 - i, py + 1, CR_MD)

    elif kind == "paladin_t3":
        for dy, (xl, xr) in enumerate([(-2, 3), (-4, 4), (-4, 4), (-4, 4), (-4, 4), (-4, 4), (-4, 4), (-3, 3), (-2, 2)]):
            y = hy - 23 + dy
            for dx in range(xl, xr + 1):
                if dy == 3 and 0 <= dx <= 3:
                    px(im, hx + dx, y, CN_HI if dx in (1, 2) else CN_MD)
                elif dy == 0 or dy == 8:
                    px(im, hx + dx, y, GD_LT if dx % 2 == 0 else OB_LT)
                elif dy == 6 and dx in (0, 2):
                    px(im, hx + dx, y, OB_DK)
                else:
                    px(im, hx + dx, y, OB_LT if dx >= 1 else (OB_MD if dx > -2 else OB_DK))
        for i in range(4):
            px(im, hx - 3 - i, hy - 23 - i, GD_HI if i > 1 else GD_LT)
            px(im, hx - 2 - i, hy - 23 - i, GD_MD)
            px(im, hx + 3 + (i // 2), hy - 23 - i, GD_HI if i > 1 else GD_LT)

    elif kind == "ranger_t1":
        for dx in range(-4, 4):
            px(im, hx + dx, hy - 23, EM_LT if dx >= 0 else EM_MD)
            px(im, hx + dx, hy - 22, EM_HI if dx in (0, 1) else EM_LT)
        hline(im, hx - 4, hx + 4, hy - 21, EM_MD)
        fill_rect(im, hx - 5, hy - 21, hx - 2, hy - 16, EM_DK)
        vline(im, hx - 3, hy - 21, hy - 16, EM_LT)
        px(im, hx - 6, hy - 21 + (sw // 2), EM_MD)

    elif kind == "ranger_t2":
        for dx in range(-4, 4):
            px(im, hx + dx, hy - 23, EM_LT if dx >= 0 else EM_MD)
            px(im, hx + dx, hy - 22, EM_HI if dx in (0, 1) else EM_LT)
        hline(im, hx - 4, hx + 4, hy - 21, GD_LT)
        px(im, hx + 1, hy - 21, GD_HI)
        fill_rect(im, hx - 5, hy - 20, hx - 2, hy - 16, EM_DK)
        vline(im, hx - 3, hy - 20, hy - 16, EM_LT)
        for i in range(6):
            px(im, hx - 1 - i, hy - 23 - i, CR_HI if i > 3 else CR_LT)

    elif kind == "ranger_t3":
        for dx in range(-4, 4):
            px(im, hx + dx, hy - 23, VL_MD if dx >= 0 else OB_MD)
            px(im, hx + dx, hy - 22, VL_LT if dx in (0, 1) else VL_MD)
        hline(im, hx - 4, hx + 4, hy - 21, CN_LT)
        fill_rect(im, hx - 5, hy - 20, hx - 2, hy - 16, OB_DK)
        vline(im, hx - 3, hy - 20, hy - 16, VL_MD)
        fill_rect(im, hx - 1, hy - 16, hx + 3, hy - 15, VL_DK)
        hline(im, hx - 1, hx + 3, hy - 16, VL_LT)
        if pose["death"] < 2:
            px(im, hx, hy - 18, CN_HI)
            px(im, hx + 3, hy - 18, CN_HI)

    elif kind == "mage_t1":
        hline(im, hx - 6, hx + 6, hy - 21, BL_DK)
        hline(im, hx - 5, hx + 6, hy - 22, BL_MD)
        hline(im, hx - 4, hx + 4, hy - 23, GD_LT)
        cone = [(-3, 3), (-3, 2), (-2, 2), (-2, 1), (-3, 0), (-4, -2)]
        for i, (xl, xr) in enumerate(cone):
            y = hy - 24 - i
            for dx in range(xl, xr + 1):
                px(im, hx + dx, y, BL_HI if dx == xr else (BL_LT if dx > xl else BL_MD))

    elif kind == "mage_t2":
        hline(im, hx - 7, hx + 6, hy - 21, BL_DK)
        hline(im, hx - 6, hx + 7, hy - 22, BL_LT)
        hline(im, hx - 4, hx + 5, hy - 23, GD_HI)
        px(im, hx + 1, hy - 23, CN_HI)
        cone = [(-3, 3), (-3, 3), (-2, 2), (-2, 1), (-3, 0), (-5, -2)]
        for i, (xl, xr) in enumerate(cone):
            y = hy - 24 - i
            for dx in range(xl, xr + 1):
                c = CN_LT if dx == xr else (BL_LT if dx > xl else BL_MD)
                if (i == 1 and dx == 0) or (i == 4 and dx == -2):
                    c = GD_HI
                px(im, hx + dx, y, c)

    elif kind == "mage_t3":
        for dx in range(-4, 4):
            px(im, hx + dx, hy - 23, CR_LT if dx >= 0 else CR_MD)
            px(im, hx + dx, hy - 22, CR_HI if dx in (0, 1) else CR_LT)
        fill_rect(im, hx - 5, hy - 21, hx - 2, hy - 15, CR_DK)
        vline(im, hx - 3, hy - 21, hy - 16, CR_LT)
        hline(im, hx - 3, hx + 4, hy - 21, GD_LT)
        for sx, sh in ((-2, 2), (0, 3), (2, 2)):
            for k in range(sh):
                px(im, hx + sx, hy - 22 - k, GD_HI if k == sh - 1 else GD_LT)
        px(im, hx + 0, hy - 22, VL_HI)

    return outline_silhouette(im, INK)


# =============================================================================
# 6. LAYER 4: ICONIC MULTI-POSE WEAPONS + LUMINOUS ATTACK ARCS (22px scaled!)
# =============================================================================
def draw_weapon_piece(kind: str, pose: dict) -> Image.Image:
    im = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    if kind == "none" or pose["death"] >= 3:
        return im
    bx = CX + pose["body_dx"]
    by = FOOT_Y + pose["body_dy"]
    atk = pose["atk"]
    wx = bx + 4 + pose["ba_dx"]
    wy = by - 9 + pose["ba_dy"]

    if kind in ("iron_mace", "sunblade", "runehammer"):
        if atk == 1:
            angle = -2.22 if pose["atk_heavy"] else -2.10
            hx, hy = bx + 1, by - 16
        elif atk == 2:
            angle = 0.22 if pose["atk_heavy"] else 0.16
            hx, hy = bx + 6, by - 10
        elif atk == 3:
            angle = 0.65
            hx, hy = bx + 6, by - 8
        elif pose["death"] > 0:
            angle = 0.70
            hx, hy = bx + 4, by - 7
        else:
            angle = -0.82
            hx, hy = wx, wy

        ca, sa = math.cos(angle), math.sin(angle)
        nx, ny = -sa, ca

        if kind == "iron_mace":
            for i in range(-2, 10):
                px(im, int(round(hx + ca * i)), int(round(hy + sa * i)), WD_LT if i < 7 else ST_MD)
            mx, my = int(round(hx + ca * 11)), int(round(hy + sa * 11))
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    if dx * dx + dy * dy <= 5:
                        px(im, mx + dx, my + dy, ST_HI if dx + dy < 0 else (ST_LT if dx + dy <= 1 else ST_DK))
            for sx, sy in ((0, -3), (0, 3), (-3, 0), (3, 0)):
                px(im, mx + sx, my + sy, ST_HI)
        elif kind == "sunblade":
            for i in range(-3, 2):
                px(im, int(round(hx + ca * i)), int(round(hy + sa * i)), LT_MD)
            px(im, int(round(hx - ca * 3)), int(round(hy - sa * 3)), GD_HI)
            for k in range(-3, 4):
                px(im, int(round(hx + ca * 2 + nx * k)), int(round(hy + sa * 2 + ny * k)), GD_HI if abs(k) <= 1 else GD_LT)
            for i in range(3, 16):
                w_rad = 1 if i < 13 else 0
                for k in range(-w_rad, w_rad + 1):
                    c = WH_HI if k == -1 else (GD_HI if (k == 0 and i < 11) else ST_LT)
                    px(im, int(round(hx + ca * i + nx * k)), int(round(hy + sa * i + ny * k)), c)
        else:
            for i in range(-3, 11):
                px(im, int(round(hx + ca * i)), int(round(hy + sa * i)), OB_LT if i % 3 == 0 else OB_MD)
            for i in range(9, 15):
                for k in range(-4, 5):
                    if abs(k) == 4 or i in (9, 14):
                        c = GD_LT
                    elif abs(k) <= 1 and i in (11, 12):
                        c = CN_HI if k == 0 else CN_MD
                    elif k < 0:
                        c = OB_LT
                    else:
                        c = OB_MD
                    px(im, int(round(hx + ca * i + nx * k)), int(round(hy + sa * i + ny * k)), c)

        out = outline_silhouette(im, INK)
        if atk == 2:
            sc_main = (232, 252, 255, 245) if kind == "runehammer" else ((255, 248, 198, 245) if kind == "sunblade" else (246, 250, 255, 240))
            sc_mid  = (78, 214, 255, 210) if kind == "runehammer" else ((252, 186, 68, 210) if kind == "sunblade" else (186, 206, 232, 200))
            sc_fade = (38, 148, 214, 125) if kind == "runehammer" else ((236, 114, 42, 125) if kind == "sunblade" else (120, 140, 176, 115))
            vfx = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
            for deg in range(-100, 34, 2):
                t = (deg + 100) / 134.0
                rad = math.radians(deg)
                thick = 0.8 + math.sin(t * math.pi) * (2.4 if pose["atk_heavy"] else 2.0)
                for dr in range(-2, 3):
                    if abs(dr) > thick:
                        continue
                    r = 15.0 + dr * 0.85
                    sx = int(round(bx + 4 + math.cos(rad) * r))
                    sy = int(round(by - 10 + math.sin(rad) * r * 0.88))
                    c = sc_main if dr >= 0 and t > 0.3 else (sc_mid if t > 0.15 else sc_fade)
                    px(vfx, sx, sy, c)
            out.alpha_composite(vfx)
        return out

    elif kind in ("oak_bow", "elven_bow", "void_bow"):
        if kind == "oak_bow":
            b_dk, b_md, b_lt, tip, arr_c = WD_DK, WD_MD, WD_LT, WH_LT, ST_HI
        elif kind == "elven_bow":
            b_dk, b_md, b_lt, tip, arr_c = EM_DK, EM_LT, GD_LT, GD_HI, EM_HI
        else:
            b_dk, b_md, b_lt, tip, arr_c = OB_DK, VL_MD, VL_LT, CN_HI, CN_HI

        bow_x = bx + 6 + (2 if atk in (1, 2) else 0)
        bow_y = min(FOOT_Y - 7, by - 11)
        pull = 3 if atk == 1 else (1 if atk == 2 else 0)
        for dy in range(-6, 7):
            curve = int(round(math.cos(dy / 6.0 * 1.45) * 3.4))
            x = bow_x + curve
            y = bow_y + dy
            c = tip if abs(dy) >= 5 else (b_lt if abs(dy) <= 1 else b_md)
            px(im, x, y, c)
            px(im, x - 1, y, b_dk if abs(dy) > 2 else b_md)
        line_px(im, bow_x + 1, bow_y - 6, bow_x - 1 - pull, bow_y, WH_LT)
        line_px(im, bow_x - 1 - pull, bow_y, bow_x + 1, bow_y + 6, WH_LT)
        if atk != 2:
            ax0 = bow_x - 1 - pull
            ax1 = bow_x + 7 - pull
            hline(im, ax0, ax1, bow_y, WD_LT if kind == "oak_bow" else arr_c)
            px(im, ax1 + 1, bow_y, WH_HI)
            px(im, ax1, bow_y - 1, arr_c); px(im, ax1, bow_y + 1, arr_c)
            return outline_silhouette(im, INK)
        else:
            out = outline_silhouette(im, INK)
            vfx = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
            hline(vfx, bow_x + 2, bow_x + 14, bow_y, arr_c)
            hline(vfx, bow_x + 7, bow_x + 15, bow_y, WH_HI)
            px(vfx, bow_x + 13, bow_y - 1, arr_c); px(vfx, bow_x + 13, bow_y + 1, arr_c)
            hline(vfx, bow_x + 1, bow_x + 7, bow_y - 2, (arr_c[0], arr_c[1], arr_c[2], 140))
            out.alpha_composite(vfx)
            return out

    elif kind in ("sapphire_staff", "star_staff", "astral_staff"):
        st_x = bx + 7 + (2 if atk == 2 else (1 if atk == 3 else 0))
        st_top = by - 22 - (3 if atk == 1 else (1 if atk == 2 else 0))
        st_bot = min(FOOT_Y - 1, by - 1 - (2 if atk == 1 else 0))
        shaft_c = WD_MD if kind == "sapphire_staff" else (GD_MD if kind == "star_staff" else OB_MD)
        shaft_hi = WD_LT if kind == "sapphire_staff" else (GD_HI if kind == "star_staff" else GD_LT)
        vline(im, st_x, st_top + 3, st_bot, shaft_c)
        vline(im, st_x + 1, st_top + 3, st_bot, shaft_hi)
        if kind == "sapphire_staff":
            hline(im, st_x - 1, st_x + 2, st_top + 3, GD_LT)
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    if dx * dx + dy * dy <= 5:
                        px(im, st_x + dx, st_top + dy, CN_HI if dx + dy < 0 else (CN_LT if dx + dy <= 1 else BL_MD))
        elif kind == "star_staff":
            for i in range(-3, 4):
                px(im, st_x + i, st_top, GD_HI if abs(i) < 2 else GD_LT)
                px(im, st_x, st_top + i, GD_HI if abs(i) < 2 else GD_LT)
            px(im, st_x, st_top, WH_HI)
            px(im, st_x - 1, st_top - 1, GD_HI); px(im, st_x + 1, st_top + 1, GD_MD)
            px(im, st_x + 1, st_top - 1, GD_MD); px(im, st_x - 1, st_top + 1, GD_MD)
        else:
            for deg in range(0, 360, 30):
                rad = math.radians(deg)
                px(im, int(round(st_x + math.cos(rad) * 3.8)), int(round(st_top + math.sin(rad) * 3.8)), CN_LT if deg % 60 == 0 else GD_LT)
            for dy in range(-1, 2):
                for dx in range(-1, 2):
                    px(im, st_x + dx, st_top + dy, WH_HI if dx == 0 and dy == 0 else VL_LT)
        out = outline_silhouette(im, INK)
        if atk == 2:
            bc = CN_HI if kind == "sapphire_staff" else (GD_HI if kind == "star_staff" else VL_HI)
            vfx = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
            for dx, dy in ((5, -3), (8, -1), (10, 1), (7, 3), (11, -2), (6, 0)):
                px(vfx, st_x + dx, st_top + dy, bc)
                px(vfx, st_x + dx + 1, st_top + dy, WH_HI)
            out.alpha_composite(vfx)
        return out

    return outline_silhouette(im, INK)


# =============================================================================
# 7. LAYER 5: OFFHANDS (COMPACT BEVELED SHIELDS & FLOATING GRIMOIRE)
# =============================================================================
def draw_offhand_piece(kind: str, pose: dict) -> Image.Image:
    im = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
    if kind == "none" or pose["death"] >= 3:
        return im
    bx = CX + pose["body_dx"]
    by = FOOT_Y + pose["body_dy"]
    sx = bx - 5 + pose["fa_dx"]
    sy = min(FOOT_Y - 8, by - 11 + pose["fa_dy"])

    if kind == "sunshield":
        rows = [(-2, 2), (-2, 2), (-2, 2), (-2, 2), (-2, 2), (-1, 1), (0, 0)]
        for i, (xl, xr) in enumerate(rows):
            for dx in range(xl, xr + 1):
                if dx in (xl, xr) or i == 0:
                    c = ST_HI if dx == xl or i == 0 else ST_DK
                elif dx == 0 or i == 2:
                    c = GD_HI if i == 2 and dx == 0 else GD_LT
                else:
                    c = BL_LT if dx < 0 else BL_MD
                px(im, sx + dx, sy + i, c)
    elif kind == "radiant_kite":
        rows = [(-3, 2), (-3, 2), (-3, 2), (-2, 2), (-2, 1), (-1, 1), (-1, 0), (0, 0)]
        for i, (xl, xr) in enumerate(rows):
            for dx in range(xl, xr + 1):
                if dx in (xl, xr) or i == 0:
                    c = GD_HI if dx == xl or i == 0 else GD_MD
                elif dx in (-1, 0) and i in (2, 3):
                    c = F_WHT if (dx == 0 and i == 2) else F_ORG
                else:
                    c = WH_HI if dx < 0 else WH_LT
                px(im, sx + dx, sy + i, c)
    elif kind == "aegis_tower":
        for i in range(9):
            xl = -3 if i < 8 else -2
            xr = 2 if i < 8 else 1
            for dx in range(xl, xr + 1):
                if dx in (xl, xr) or i in (0, 8):
                    c = GD_HI if (i == 0 or dx == xl) else GD_MD
                elif dx in (-1, 0) and 2 <= i <= 6:
                    c = CN_HI if dx == 0 else CN_MD
                else:
                    c = OB_LT if dx < 0 else OB_DK
                px(im, sx + dx, sy - 1 + i, c)
    elif kind == "floating_tome":
        tx = bx - 9
        ty = by - 17 + int(round(math.sin(pose["cape"] * 0.8) * 1.2))
        fill_rect(im, tx - 3, ty - 2, tx + 3, ty + 2, VL_DK)
        fill_rect(im, tx - 2, ty - 1, tx - 1, ty + 1, WH_LT)
        fill_rect(im, tx + 1, ty - 1, tx + 2, ty + 1, WH_HI)
        vline(im, tx, ty - 1, ty + 1, GD_LT)
        px(im, tx - 1, ty, CN_HI); px(im, tx + 1, ty, GD_HI)
        px(im, tx - 4, ty - 3, CN_HI); px(im, tx + 4, ty - 2, GD_HI)

    return outline_silhouette(im, INK)


def _render_layer_frame(slot: str, name: str, pose: dict) -> Image.Image:
    if slot == "base":
        cell = draw_base_body(name, pose)
    elif slot == "back":
        cell = draw_back_piece(name, pose)
    elif slot == "armor":
        cell = draw_armor_piece(name, pose)
    elif slot == "head":
        cell = draw_head_piece(name, pose)
    elif slot == "weapon":
        cell = draw_weapon_piece(name, pose)
    else:
        cell = draw_offhand_piece(name, pose)
    if pose["hurt"] > 0:
        cell = apply_crimson_tint(cell, pose["hurt"] >= 2)
    return cell


def build_heroic_paperdoll_atlas(out_path: Path) -> dict[str, dict]:
    """Build res://content/rpg/actors/heroes.png and return manifest actor entries for all hero classes."""
    total_cols = sum(frames for _, frames, _, _, _ in CLIP_DEFS)
    atlas = Image.new("RGBA", (total_cols * CELL_W, len(LAYERS) * CELL_H), (0, 0, 0, 0))
    rows_map: dict[str, int] = {}

    clips_meta: dict[str, dict] = {}
    col_cursor = 0
    for cname, frames, fps, loop, hit_frame in CLIP_DEFS:
        entry: dict = {"col_start": col_cursor, "frames": frames, "fps": fps, "loop": loop}
        if hit_frame >= 0:
            entry["hit_frame"] = hit_frame
        clips_meta[cname] = entry
        col_cursor += frames

    for row_idx, (slot, name) in enumerate(LAYERS):
        rows_map[f"{slot}:{name}"] = row_idx
        col_cursor = 0
        for cname, frames, _, _, _ in CLIP_DEFS:
            for fi in range(frames):
                pose = get_pose(cname, fi)
                cell = _render_layer_frame(slot, name, pose)
                atlas.paste(cell, ((col_cursor + fi) * CELL_W, row_idx * CELL_H))
            col_cursor += frames

    out_path.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(out_path)

    tex_path = "res://content/rpg/actors/heroes.png"
    actors: dict[str, dict] = {}
    for cls_id, base_key in (("paladin", "alden"), ("ranger", "lyra"), ("mage", "soren"), ("civilian", "alden")):
        actors[cls_id] = {
            "texture": tex_path,
            "mode": "paperdoll_6layer",
            "cell": [CELL_W, CELL_H],
            "foot_y": FOOT_Y,
            "center_x": CX,
            "base_row": rows_map[f"base:{base_key}"],
            "rows": rows_map,
            "clips": clips_meta,
        }
    return actors
