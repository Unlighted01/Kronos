"""
Handcrafted high-detail pixel-art Town Buildings for Kronos (strictly curated palettes,
zero anti-alias noise, exact 3/4 Kronos perspective, plum-ink outlines).
- Enhanced Blacksmith (92x87, 8 idle + 8 active forge surge frames, anchor [46, 85])
- Redesigned 2-Story Tudor Tavern (104x92, 8 cozy idle + 8 lively open-door frames, anchor [52, 89])
"""
from PIL import Image, ImageDraw
import math

# Shared Kronos warm plum-ink linework
INK       = (43, 30, 36, 255)
INK_SOFT  = (62, 45, 52, 255)
DEEP      = (32, 22, 26, 255)
BAY_WALL  = (58, 39, 34, 255)
BAY_LIT   = (86, 52, 40, 255)

# Stone masonry & chimney
ST_DK     = (84, 84, 96, 255)
ST_MD     = (114, 115, 128, 255)
ST_LT     = (149, 149, 160, 255)
ST_HI     = (186, 184, 190, 255)
ST_SOOT   = (66, 61, 68, 255)

# Blacksmith weathered blue-green slate shingles
SL_SEAM   = (46, 59, 64, 255)
SL_DK     = (62, 79, 84, 255)
SL_MD     = (82, 102, 106, 255)
SL_LT     = (104, 125, 128, 255)
SL_HI     = (128, 148, 147, 255)
MOSS_DK   = (68, 92, 54, 255)
MOSS_LT   = (106, 134, 72, 255)

# Tavern warm terracotta/cedar hip roof
RF_SEAM    = (78, 34, 34, 255)
RF_DK      = (114, 48, 42, 255)
RF_MD      = (152, 68, 52, 255)
RF_LT      = (188, 92, 64, 255)
RF_HI      = (218, 124, 84, 255)
RF_RIDGE   = (124, 92, 74, 255)
RF_RIDGE_H = (176, 138, 108, 255)

# Timber framing & plaster
WD_DK     = (86, 54, 42, 255)
WD_MD     = (134, 86, 58, 255)
WD_LT     = (178, 122, 80, 255)
WD_HI     = (216, 162, 112, 255)
WD_WARM   = (236, 152, 82, 255)
PL_DK     = (176, 144, 114, 255)
PL_MD     = (216, 184, 144, 255)
PL_LT     = (242, 214, 170, 255)
PL_GLOW   = (254, 214, 148, 255)

# Wrought iron & steel
IR_DK     = (50, 54, 64, 255)
IR_MD     = (86, 94, 108, 255)
IR_LT     = (136, 146, 162, 255)
IR_HI     = (200, 210, 224, 255)

# Blacksmith crimson awning & leather bellows
AWN_DK    = (94, 38, 44, 255)
AWN_MD    = (136, 56, 56, 255)
AWN_LT    = (174, 80, 72, 255)
LTH_DK    = (98, 52, 36, 255)
LTH_MD    = (144, 80, 50, 255)
LTH_LT    = (186, 116, 76, 255)

# Forge fire & glowing metal
F_DEEP    = (110, 26, 24, 255)
F_RED     = (188, 50, 30, 255)
F_ORG     = (238, 116, 38, 255)
F_GLD     = (252, 196, 68, 255)
F_WHT     = (255, 248, 206, 255)

# Quench water, steam, chimney smoke, coal
WAT_DK    = (54, 96, 118, 255)
WAT_LT    = (108, 170, 192, 255)
SMK_DK    = (96, 104, 114, 230)
SMK_MD    = (138, 146, 156, 220)
SMK_LT    = (184, 192, 200, 200)
STM_MD    = (192, 212, 224, 210)
STM_HI    = (242, 249, 255, 230)
COAL_DK   = (38, 34, 42, 255)
COAL_HI   = (76, 70, 82, 255)

# Tavern forest-emerald awning, vines, blooms & warm lantern light
GRN_DK    = (38, 78, 56, 255)
GRN_MD    = (58, 116, 76, 255)
GRN_LT    = (96, 154, 94, 255)
GRN_HI    = (146, 190, 108, 255)
FLW_RED   = (224, 92, 96, 255)
FLW_GLD   = (248, 206, 88, 255)
GLW_DEEP  = (146, 72, 36, 255)
GLW_ORG   = (226, 132, 48, 255)
GLW_AMB   = (250, 192, 72, 255)
GLW_HI    = (255, 240, 168, 255)
GLW_WHT   = (255, 252, 226, 255)
BTL_GRN   = (88, 186, 122, 255)
BTL_AMB   = (232, 156, 62, 255)
BTL_RED   = (204, 72, 84, 255)
TSMK_DK   = (142, 146, 154, 210)
TSMK_MD   = (186, 190, 196, 200)
TSMK_LT   = (228, 232, 236, 185)


def _blend_over(img: Image.Image, x: int, y: int, col: tuple[int, int, int, int]) -> None:
    if x < 0 or y < 0 or x >= img.width or y >= img.height:
        return
    if col[3] >= 255:
        img.putpixel((x, y), col)
        return
    dst = img.getpixel((x, y))
    a = col[3] / 255.0
    da = dst[3] / 255.0
    out_a = a + da * (1.0 - a)
    if out_a <= 0:
        return
    r = int(round((col[0] * a + dst[0] * da * (1.0 - a)) / out_a))
    g = int(round((col[1] * a + dst[1] * da * (1.0 - a)) / out_a))
    b = int(round((col[2] * a + dst[2] * da * (1.0 - a)) / out_a))
    img.putpixel((x, y), (r, g, b, int(round(out_a * 255))))


def _rect(d: ImageDraw.ImageDraw, x0: int, y0: int, x1: int, y1: int, fill, outline=None) -> None:
    d.rectangle((x0, y0, x1, y1), fill=fill, outline=outline)


def _draw_clipped_slate_roof(im: Image.Image) -> None:
    W, H = im.size
    roof_pts = [(32, 23), (66, 20), (89, 49), (88, 53), (56, 55)]
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon(roof_pts, fill=255)

    roof = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(roof)
    rd.polygon(roof_pts, fill=SL_MD)

    for y in range(20, 56):
        for x in range(32, 90):
            if mask.getpixel((x, y)) == 0:
                continue
            slope_y = y + (x - 32) * 0.08
            row = int(slope_y // 4)
            in_row = int(slope_y) % 4
            stagger = (row % 2) * 3
            col_x = (x + stagger) // 6
            in_col = (x + stagger) % 6
            if in_row == 3:
                c = SL_SEAM
            elif in_col == 0:
                c = SL_DK
            else:
                hv = (row * 7 + col_x * 13 + row * col_x * 3) % 11
                if in_row == 0:
                    c = SL_HI if hv in (1, 5, 9) else SL_LT
                elif hv in (0, 6):
                    c = SL_DK
                elif hv in (2, 7, 10):
                    c = SL_LT
                else:
                    c = SL_MD
            if y >= 51:
                c = SL_SEAM if in_row >= 2 else SL_DK
            roof.putpixel((x, y), c)

    for mx, my in [(52, 27), (53, 27), (54, 28), (66, 36), (67, 36), (68, 37), (76, 44), (77, 44)]:
        if mask.getpixel((mx, my)):
            roof.putpixel((mx, my), MOSS_LT if mx % 2 == 0 else MOSS_DK)

    rd.polygon(roof_pts, outline=INK)
    rd.polygon([(30, 22), (66, 19), (68, 22), (33, 25)], fill=SL_LT, outline=INK)
    rd.line([(32, 22), (65, 20)], fill=SL_HI)
    rd.line([(57, 54), (88, 52)], fill=INK)
    im.alpha_composite(roof)


def draw_enhanced_blacksmith_frame(frame: int = 0, active_forge: bool = False) -> Image.Image:
    """92x87 pixel-art Blacksmith (anchor [46, 85]); idle hearth or roaring active forge surge."""
    W, H = 92, 87
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    phase = (frame % 8) / 8.0
    flare = 0.5 + 0.5 * math.sin(phase * math.tau)
    if active_forge:
        flare = 0.6 + 0.4 * math.sin(phase * 2.0 * math.tau)
    hot_peak = active_forge and (frame in (2, 3, 6, 7))
    bellows_press = (3 if frame in (1, 2, 5, 6) else (1 if frame in (3, 7) else 0)) if active_forge else (1 if frame in (2, 3, 4) else 0)

    # Rear right stone chimney
    _rect(d, 71, 20, 82, 46, ST_MD, INK)
    d.line([(72, 21), (72, 45)], fill=ST_LT)
    d.line([(81, 21), (81, 45)], fill=ST_DK)
    for cy, off in [(25, 0), (29, 4), (33, 1), (37, 5), (41, 2)]:
        d.line([(72, cy), (81, cy)], fill=ST_SOOT)
        d.line([(72 + off, cy - 3), (72 + off, cy)], fill=ST_SOOT)
        d.point((73 + (off % 3), cy - 2), fill=ST_HI)
    _rect(d, 69, 17, 84, 21, ST_LT, INK)
    d.line([(70, 18), (83, 18)], fill=ST_HI)
    d.line([(70, 20), (83, 20)], fill=ST_DK)
    _rect(d, 72, 16, 81, 17, ST_SOOT, INK)
    if active_forge or flare > 0.65:
        d.line([(74, 17), (79, 17)], fill=F_ORG if active_forge else F_RED)
        if hot_peak:
            d.line([(75, 17), (78, 17)], fill=F_GLD)

    # Plaster walls & stone foundation
    _rect(d, 7, 53, 56, 83, PL_MD, INK)
    _rect(d, 56, 53, 86, 83, PL_DK, INK)
    _rect(d, 8, 54, 55, 57, PL_DK)
    _rect(d, 57, 54, 85, 58, (148, 118, 92, 255))
    _rect(d, 10, 58, 17, 77, PL_LT)
    _rect(d, 46, 58, 53, 77, PL_GLOW if hot_peak else PL_LT)
    for sx, sy in [(27, 56), (30, 55), (33, 55), (36, 56), (31, 56), (34, 56)]:
        d.point((sx, sy), fill=ST_SOOT)

    _rect(d, 6, 78, 87, 84, ST_MD, INK)
    d.line([(7, 79), (86, 79)], fill=ST_HI)
    d.line([(7, 83), (86, 83)], fill=ST_DK)
    d.line([(7, 81), (20, 81)], fill=INK_SOFT)
    d.line([(44, 81), (86, 81)], fill=INK_SOFT)
    for bx in [11, 17, 46, 53, 60, 68, 76, 82]:
        d.line([(bx, 79), (bx, 81)], fill=INK_SOFT)
        d.point((bx + 1, 80), fill=ST_LT)
    for bx in [9, 15, 49, 57, 65, 73, 80]:
        d.line([(bx, 81), (bx, 83)], fill=INK_SOFT)
        d.point((bx + 1, 82), fill=ST_DK)

    _rect(d, 19, 81, 45, 84, ST_LT, INK)
    d.line([(20, 82), (44, 82)], fill=ST_HI)
    bounce_col = F_GLD if hot_peak else (F_ORG if active_forge else (206, 134, 80, 255))
    d.line([(24, 82), (40, 82)], fill=bounce_col)
    if active_forge:
        d.line([(27, 83), (37, 83)], fill=F_ORG if hot_peak else F_RED)

    # Vaulted stone forge hearth & roaring organic fire
    d.polygon([(19, 81), (19, 64), (24, 58), (40, 58), (45, 64), (45, 81)], fill=ST_MD, outline=INK)
    for vx, vy in [(21, 63), (24, 60), (28, 59), (32, 59), (36, 59), (40, 60), (43, 63)]:
        d.point((vx, vy), fill=ST_HI)
    for sy in (67, 72, 77):
        d.line([(20, sy), (22, sy)], fill=INK_SOFT)
        d.line([(42, sy), (44, sy)], fill=INK_SOFT)

    d.polygon([(22, 81), (22, 65), (26, 61), (38, 61), (42, 65), (42, 81)], fill=DEEP, outline=INK)
    rim_col = F_GLD if hot_peak else (F_ORG if (active_forge or flare > 0.55) else (152, 68, 42, 255))
    d.line([(23, 66), (26, 62), (38, 62), (41, 66)], fill=rim_col)
    d.line([(23, 67), (23, 79)], fill=(124, 50, 34, 255))
    d.line([(41, 67), (41, 79)], fill=(104, 42, 30, 255))

    _rect(d, 23, 76, 41, 80, ST_SOOT, INK)
    d.line([(24, 77), (40, 77)], fill=ST_MD)
    d.polygon([(24, 76), (26, 72), (38, 72), (40, 76)], fill=F_DEEP)
    d.polygon([(25, 76), (27, 73), (37, 73), (39, 76)], fill=F_RED)

    sway_x = [0, 1, 1, 0, -1, -1, 0, 1][frame % 8]
    peak_h = ([8, 9, 10, 9, 8, 9, 8, 7][frame % 8]) + (3 if active_forge else 0)
    left_h = ([5, 6, 5, 7, 6, 5, 6, 5][frame % 8]) + (2 if active_forge else 0)
    right_h = ([6, 5, 7, 5, 6, 7, 5, 6][frame % 8]) + (2 if active_forge else 0)
    d.polygon([
        (25, 75), (25, 74 - left_h + 2), (27 + sway_x, 74 - left_h),
        (29, 74 - peak_h + 4), (32 + sway_x, 74 - peak_h),
        (35, 74 - right_h + 3), (37 + sway_x, 74 - right_h),
        (39, 74 - right_h + 3), (39, 75),
    ], fill=F_ORG)
    d.polygon([
        (26, 75), (28 + sway_x, 75 - max(3, left_h - 2)),
        (32 + sway_x, 75 - max(4, peak_h - 2)),
        (36 + sway_x, 75 - max(3, right_h - 2)),
        (38, 75),
    ], fill=F_GLD)
    d.polygon([
        (28, 75), (30, 73 - (2 if active_forge else 0)),
        (32 + sway_x, 72 - (3 if hot_peak else 1)),
        (34, 73 - (2 if active_forge else 0)), (36, 75),
    ], fill=F_WHT)
    d.point((32 + sway_x, 73 - peak_h - 1), fill=F_GLD if hot_peak else F_ORG)

    d.line([(28, 74), (38, 71)], fill=F_WHT if active_forge else F_GLD)
    d.line([(28, 75), (37, 72)], fill=F_ORG)
    d.line([(39, 69), (41, 72)], fill=IR_HI if hot_peak else IR_LT)
    d.line([(40, 71), (42, 70)], fill=WD_HI)
    for gx in (26, 30, 34, 38):
        d.line([(gx, 74), (gx, 76)], fill=IR_DK)

    # Timber framing & gable anvil sign
    d.polygon([(11, 52), (32, 27), (53, 52)], fill=PL_LT)
    d.line([(13, 51), (32, 30), (51, 51)], fill=PL_MD, width=2)
    for px0, py0, py1 in [(7, 52, 81), (17, 53, 78), (46, 53, 78), (54, 52, 81), (84, 52, 81)]:
        _rect(d, px0, py0, px0 + 2, py1, WD_MD, INK)
        d.line([(px0 + 1, py0 + 1), (px0 + 1, py1 - 1)], fill=WD_LT)
    _rect(d, 7, 51, 56, 54, WD_MD, INK)
    d.line([(8, 52), (55, 52)], fill=WD_HI)
    if active_forge or flare > 0.45:
        d.line([(22, 53), (42, 53)], fill=WD_WARM)
    _rect(d, 56, 52, 86, 55, WD_DK, INK)
    d.line([(57, 53), (85, 53)], fill=WD_MD)

    for gx0, gy0 in [(31, 30), (23, 39), (39, 39)]:
        _rect(d, gx0, gy0, gx0 + 2, 51, WD_MD, INK)
        d.line([(gx0 + 1, gy0 + 1), (gx0 + 1, 50)], fill=WD_LT)
    _rect(d, 12, 55, 13, 77, WD_MD)
    _rect(d, 50, 55, 51, 77, WD_MD)

    sign_sway = 1 if frame in (3, 4, 5) else 0
    _rect(d, 25, 38, 41, 40, WD_DK, INK)
    d.line([(26, 39), (40, 39)], fill=WD_HI)
    d.line([(36, 40), (39, 43)], fill=WD_DK, width=2)
    d.point((38, 41), fill=IR_LT)
    d.point((28, 41), fill=IR_LT)
    d.point((35, 41), fill=IR_LT)
    sx0 = 25 + sign_sway
    _rect(d, sx0, 42, sx0 + 13, 50, WD_DK, INK)
    _rect(d, sx0 + 1, 43, sx0 + 12, 49, (74, 48, 38, 255))
    d.line([(sx0 + 1, 43), (sx0 + 12, 43)], fill=WD_MD)
    scol = F_GLD if (active_forge and flare > 0.55) else (234, 188, 96, 255)
    d.line([(sx0 + 3, 45), (sx0 + 10, 45)], fill=scol)
    d.line([(sx0 + 4, 46), (sx0 + 9, 46)], fill=scol)
    d.line([(sx0 + 5, 47), (sx0 + 8, 47)], fill=WD_HI)
    d.line([(sx0 + 4, 48), (sx0 + 9, 48)], fill=scol)
    d.point((sx0 + 2, 45), fill=F_WHT)

    # Wall lantern, pumping bellows & tool rack
    _rect(d, 10, 57, 15, 63, IR_DK, INK)
    l_col = F_WHT if (frame % 4 == 0) else (F_GLD if frame % 2 == 0 else F_ORG)
    _rect(d, 11, 59, 14, 61, l_col)
    d.point((12, 60), fill=F_WHT)

    bp = bellows_press
    d.polygon([(2, 64 + bp), (14, 68), (14, 75), (2, 76)], fill=LTH_MD, outline=INK)
    d.line([(3, 65 + bp), (13, 69)], fill=LTH_LT)
    d.line([(3, 75), (13, 74)], fill=LTH_DK)
    for rx in (5, 8, 11):
        d.line([(rx, 67 + bp), (rx, 74)], fill=INK)
        d.line([(rx + 1, 67 + bp), (rx + 1, 74)], fill=LTH_DK)
    _rect(d, 14, 70, 19, 73, IR_MD, INK)
    d.line([(15, 71), (18, 71)], fill=IR_HI)
    d.line([(1, 63 + bp), (4, 65 + bp)], fill=WD_HI, width=2)

    _rect(d, 48, 58, 53, 59, IR_DK)
    d.line([(49, 60), (49, 67)], fill=WD_LT)
    _rect(d, 48, 59, 50, 61, IR_HI if hot_peak else IR_LT)
    d.line([(52, 60), (52, 68)], fill=IR_LT)
    d.point((52, 60), fill=IR_HI)
    _rect(d, 48, 70, 53, 76, COAL_DK, INK)
    d.point((49, 74), fill=COAL_HI)
    d.point((51, 73), fill=F_RED if active_forge else COAL_HI)
    d.point((52, 74), fill=F_ORG if hot_peak else COAL_HI)

    # Right open workshop bay: weapons, mini anvil, crimson awning, quench barrel & ingots
    _rect(d, 60, 61, 82, 74, BAY_WALL, INK)
    for bx in (65, 70, 75, 80):
        d.line([(bx, 62), (bx, 73)], fill=DEEP)
    d.line([(61, 63), (61, 72)], fill=BAY_LIT)
    if active_forge:
        d.line([(62, 65), (62, 71)], fill=(124, 64, 42, 255))
    d.line([(66, 63), (66, 70)], fill=IR_HI if hot_peak else IR_LT)
    d.line([(65, 65), (67, 65)], fill=WD_HI)
    d.ellipse((70, 64, 76, 70), fill=WD_MD, outline=IR_LT)
    d.point((73, 67), fill=IR_HI)
    d.arc((77, 64, 80, 68), 180, 360, fill=IR_LT)

    _rect(d, 59, 72, 83, 75, WD_MD, INK)
    d.line([(60, 73), (82, 73)], fill=WD_HI)
    d.line([(72, 70), (77, 70)], fill=IR_HI if hot_peak else IR_LT)
    _rect(d, 73, 71, 76, 72, IR_MD)
    if active_forge:
        d.line([(73, 69), (76, 69)], fill=F_WHT if hot_peak else F_ORG)

    d.polygon([(58, 57), (83, 57), (87, 63), (61, 63)], fill=AWN_MD, outline=INK)
    for ax in range(60, 84, 4):
        d.line([(ax, 58), (ax + 3, 62)], fill=AWN_DK)
        d.line([(ax + 1, 58), (ax + 4, 62)], fill=AWN_LT)
    d.line([(61, 63), (86, 63)], fill=AWN_DK)
    d.line([(62, 63), (59, 68)], fill=WD_LT)

    _rect(d, 57, 71, 65, 83, WD_MD, INK)
    d.line([(58, 72), (58, 82)], fill=WD_LT)
    d.line([(61, 72), (61, 82)], fill=WD_HI)
    d.line([(64, 72), (64, 82)], fill=WD_DK)
    d.line([(57, 75), (65, 75)], fill=IR_MD)
    d.line([(57, 80), (65, 80)], fill=IR_MD)
    d.point((61, 75), fill=IR_HI)
    d.line([(58, 71), (64, 71)], fill=WAT_DK)
    d.line([(59, 71), (63, 71)], fill=WAT_LT)
    if frame % 4 == 0:
        d.point((61, 71), fill=STM_HI)

    d.polygon([(70, 83), (73, 78), (82, 78), (85, 83)], fill=COAL_DK, outline=INK)
    for cx, cy in [(74, 80), (77, 79), (80, 81), (75, 82), (82, 80)]:
        d.point((cx, cy), fill=COAL_HI)
    if active_forge:
        d.point((77, 80), fill=F_RED)
    _rect(d, 82, 77, 86, 82, IR_MD, INK)
    d.line([(83, 78), (83, 81)], fill=IR_HI)

    # Clipped slate roof & bargeboard V-gable
    _draw_clipped_slate_roof(im)
    barge = [(3, 52), (30, 21), (34, 21), (60, 52), (59, 56), (55, 56), (32, 28), (8, 56), (4, 56)]
    d.polygon(barge, fill=WD_MD, outline=INK)
    d.line([(5, 52), (31, 23), (33, 23), (58, 52)], fill=WD_HI)
    d.line([(7, 54), (32, 26), (56, 54)], fill=WD_DK)
    d.line([(32, 16), (32, 21)], fill=IR_DK, width=2)
    d.point((32, 16), fill=IR_HI)
    d.line([(31, 19), (33, 19)], fill=IR_LT)

    # Chimney smoke + active forge sparks, embers & quench steam
    for puff_idx in range(3):
        t = ((frame + puff_idx * 3) % 8) / 8.0
        px = int(round(76 + math.sin(t * math.pi * 1.4 + puff_idx) * 2.2 + t * 2.8))
        py = int(round(15 - t * 12.5))
        rad = 1 if t < 0.22 else (2 if t < 0.72 else 1)
        col_s = SMK_DK if t < 0.35 else (SMK_MD if t < 0.75 else SMK_LT)
        for dy in range(-rad, rad + 1):
            for dx in range(-rad, rad + 1):
                if abs(dx) + abs(dy) <= rad + (1 if rad == 2 else 0):
                    _blend_over(im, px + dx, py + dy, col_s)
        if rad >= 2:
            _blend_over(im, px - 1, py - 1, SMK_LT)

    if active_forge:
        for e_idx in range(2):
            et = ((frame + e_idx * 4) % 8) / 8.0
            ex = int(round(75 + (e_idx * 3) + math.sin(et * math.tau) * 2.0))
            ey = int(round(15 - et * 11.0))
            _blend_over(im, ex, ey, F_WHT if et < 0.25 else (F_GLD if et < 0.6 else F_ORG))

        for sx0, sy0, vx, vy, offset in [
            (28, 71, -11, -9, 0), (36, 70, 12, -10, 2), (32, 69, -6, -12, 4),
            (34, 71, 9, -8, 6), (74, 69, -7, -6, 1), (75, 69, 6, -7, 5),
        ]:
            st = ((frame + offset) % 8) / 8.0
            if st < 0.75:
                spx = int(round(sx0 + vx * st))
                spy = int(round(sy0 + vy * st + 15.0 * st * st))
                _blend_over(im, spx, spy, F_WHT if st < 0.22 else (F_GLD if st < 0.5 else F_ORG))

        for q_idx in range(3):
            qt = ((frame + q_idx * 3) % 8) / 8.0
            qx = int(round(61 + math.sin(qt * math.tau + q_idx) * 1.8))
            qy = int(round(70 - qt * 11.0))
            qcol = STM_HI if qt < 0.45 else STM_MD
            _blend_over(im, qx, qy, qcol)
            if qt < 0.65:
                _blend_over(im, qx + 1, qy, STM_MD)
                _blend_over(im, qx, qy - 1, qcol)
    return im


def _draw_terracotta_hip_roof(im: Image.Image) -> None:
    W, H = im.size
    roof_pts = [(22, 16), (80, 16), (94, 39), (93, 42), (10, 42), (9, 39)]
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon(roof_pts, fill=255)

    roof = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(roof)
    rd.polygon(roof_pts, fill=RF_MD)

    for y in range(16, 43):
        for x in range(9, 95):
            if mask.getpixel((x, y)) == 0:
                continue
            row = (y - 16) // 4
            in_row = (y - 16) % 4
            stagger = (row % 2) * 3
            col_x = (x + stagger) // 6
            in_col = (x + stagger) % 6
            right_shade = x > (74 + (y - 16) * 0.65)
            left_lit = x < (24 - (y - 16) * 0.45)
            if in_row == 3:
                c = RF_SEAM
            elif in_col == 0:
                c = RF_DK
            else:
                hv = (row * 5 + col_x * 11 + row * col_x) % 9
                if right_shade:
                    c = RF_DK if hv % 2 == 0 else RF_MD
                elif in_row == 0:
                    c = RF_HI if (left_lit or hv in (1, 4, 7)) else RF_LT
                elif hv in (0, 5):
                    c = RF_DK
                elif hv in (2, 6):
                    c = RF_LT
                else:
                    c = RF_MD
            if y >= 40:
                c = RF_SEAM if in_row >= 2 else RF_DK
            roof.putpixel((x, y), c)

    rd.polygon(roof_pts, outline=INK)
    rd.rectangle((21, 14, 81, 17), fill=RF_RIDGE, outline=INK)
    rd.line([(22, 15), (80, 15)], fill=RF_RIDGE_H)
    rd.rectangle((21, 11, 23, 14), fill=GLW_AMB, outline=INK)
    rd.point((22, 12), fill=GLW_WHT)
    rd.rectangle((79, 11, 81, 14), fill=GLW_AMB, outline=INK)
    rd.point((80, 12), fill=GLW_WHT)
    rd.line([(22, 17), (12, 39)], fill=RF_HI)
    rd.line([(80, 17), (90, 39)], fill=RF_SEAM)
    rd.rectangle((9, 39, 94, 42), fill=WD_MD, outline=INK)
    rd.line([(10, 40), (93, 40)], fill=WD_HI)
    im.alpha_composite(roof)


def _draw_center_dormer(im: Image.Image, frame: int, lively: bool) -> None:
    d = ImageDraw.Draw(im)
    d.polygon([(42, 39), (42, 27), (51, 19), (60, 27), (60, 39)], fill=PL_LT, outline=INK)
    d.line([(43, 28), (51, 21), (59, 28)], fill=PL_MD)
    d.polygon([(38, 28), (50, 17), (52, 17), (64, 28), (62, 30), (51, 20), (40, 30)], fill=WD_MD, outline=INK)
    d.line([(40, 27), (51, 18), (62, 27)], fill=WD_HI)
    _rect(d, 46, 26, 56, 36, WD_DK, INK)
    w_base = GLW_HI if (lively or frame % 4 in (1, 2)) else GLW_AMB
    _rect(d, 47, 27, 55, 35, w_base)
    _rect(d, 48, 28, 54, 32, GLW_WHT if lively else GLW_HI)
    d.line([(51, 27), (51, 35)], fill=WD_DK)
    d.line([(47, 31), (55, 31)], fill=WD_DK)
    _rect(d, 45, 36, 57, 38, WD_MD, INK)
    d.line([(46, 37), (56, 37)], fill=WD_HI)
    for fx, fcol in [(47, GRN_LT), (49, FLW_RED), (51, GRN_HI), (53, FLW_GLD), (55, GRN_LT)]:
        d.point((fx, 35), fill=fcol)


def draw_redesigned_tavern_frame(frame: int = 0, lively: bool = False) -> Image.Image:
    """104x92 2-story Tudor Tavern & Inn (anchor [52, 89]); cozy closed idle or lively open bar."""
    W, H = 104, 92
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    phase = (frame % 8) / 8.0
    pulse = 0.5 + 0.5 * math.sin(phase * math.tau)
    warm_tick = (frame % 4) in (1, 2)

    # Cozy left stone chimney
    _rect(d, 15, 16, 25, 39, ST_MD, INK)
    d.line([(16, 17), (16, 38)], fill=ST_LT)
    d.line([(24, 17), (24, 38)], fill=ST_DK)
    for cy, off in [(21, 1), (25, 4), (29, 2), (33, 5)]:
        d.line([(16, cy), (24, cy)], fill=INK_SOFT)
        d.line([(16 + off, cy - 3), (16 + off, cy)], fill=INK_SOFT)
        d.point((17 + (off % 3), cy - 2), fill=ST_HI)
    _rect(d, 13, 13, 27, 17, ST_LT, INK)
    d.line([(14, 14), (26, 14)], fill=ST_HI)
    d.line([(14, 16), (26, 16)], fill=ST_DK)
    _rect(d, 16, 12, 24, 13, DEEP, INK)

    # Ground floor recessed under 2nd-story overhang
    _rect(d, 15, 60, 88, 89, PL_MD, INK)
    _rect(d, 16, 60, 87, 64, (144, 114, 88, 255))
    _rect(d, 18, 65, 34, 83, PL_LT)
    _rect(d, 63, 65, 85, 83, PL_MD)
    _rect(d, 14, 83, 89, 89, ST_MD, INK)
    d.line([(15, 84), (88, 84)], fill=ST_HI)
    d.line([(15, 88), (88, 88)], fill=ST_DK)
    d.line([(15, 86), (36, 86)], fill=INK_SOFT)
    d.line([(61, 86), (88, 86)], fill=INK_SOFT)
    for bx in [20, 27, 33, 65, 72, 79, 85]:
        d.line([(bx, 84), (bx, 86)], fill=INK_SOFT)
        d.point((bx + 1, 85), fill=ST_LT)
    for bx in [17, 24, 31, 68, 76, 83]:
        d.line([(bx, 86), (bx, 88)], fill=INK_SOFT)
        d.point((bx + 1, 87), fill=ST_DK)
    for gx in [15, 35, 61, 86]:
        _rect(d, gx, 61, gx + 2, 86, WD_MD, INK)
        d.line([(gx + 1, 62), (gx + 1, 85)], fill=WD_LT)
    _rect(d, 36, 86, 62, 89, ST_LT, INK)
    d.line([(37, 87), (61, 87)], fill=ST_HI)
    if lively:
        d.line([(40, 87), (58, 87)], fill=GLW_AMB)
        d.line([(43, 88), (55, 88)], fill=GLW_ORG)

    # Arched tavern doorway (closed idle vs. lively open bar)
    d.polygon([(37, 86), (37, 69), (42, 64), (56, 64), (61, 69), (61, 86)], fill=WD_MD, outline=INK)
    d.line([(38, 70), (42, 65), (56, 65), (60, 70)], fill=WD_HI)
    if not lively:
        d.polygon([(39, 86), (39, 70), (43, 66), (55, 66), (59, 70), (59, 86)], fill=WD_DK, outline=INK)
        _rect(d, 40, 70, 48, 85, WD_MD)
        _rect(d, 50, 70, 58, 85, WD_MD)
        d.line([(49, 67), (49, 85)], fill=INK)
        d.line([(41, 71), (41, 84)], fill=WD_LT)
        d.line([(51, 71), (51, 84)], fill=WD_LT)
        win_c = GLW_HI if warm_tick else GLW_AMB
        _rect(d, 42, 71, 46, 75, win_c, INK)
        _rect(d, 52, 71, 56, 75, win_c, INK)
        d.point((44, 72), fill=GLW_WHT)
        d.point((54, 72), fill=GLW_WHT)
        d.line([(40, 81), (48, 81)], fill=IR_DK)
        d.line([(50, 81), (58, 81)], fill=IR_DK)
        d.point((47, 78), fill=GLW_AMB)
        d.point((51, 78), fill=GLW_AMB)
    else:
        d.polygon([(39, 86), (39, 70), (43, 66), (55, 66), (59, 70), (59, 86)], fill=(68, 42, 34, 255), outline=INK)
        _rect(d, 40, 68, 58, 85, (108, 64, 42, 255))
        _rect(d, 42, 69, 56, 77, (146, 88, 52, 255))
        d.line([(41, 74), (56, 74)], fill=WD_DK)
        for bx, bcol in [(43, BTL_GRN), (45, BTL_AMB), (47, BTL_RED), (50, BTL_GRN), (52, BTL_AMB)]:
            d.line([(bx, 71), (bx, 73)], fill=bcol)
            d.point((bx, 71), fill=GLW_WHT if (bx + frame) % 3 == 0 else bcol)
        _rect(d, 53, 76, 58, 83, ST_DK, INK)
        _rect(d, 54, 78, 57, 82, GLW_ORG)
        _rect(d, 55, 79, 56, 81, GLW_WHT if warm_tick else GLW_AMB)
        _rect(d, 40, 79, 52, 85, WD_MD, INK)
        d.line([(41, 80), (51, 80)], fill=WD_HI)
        _rect(d, 43, 77, 45, 79, GLW_AMB)
        d.point((44, 77), fill=GLW_WHT)
        _rect(d, 42, 83, 44, 85, WD_DK)
        _rect(d, 48, 83, 50, 85, WD_DK)
        _rect(d, 38, 70, 40, 85, WD_DK, INK)
        _rect(d, 58, 70, 60, 85, WD_DK, INK)

    # Ground-left warm bay window + flower box + climbing vines
    _rect(d, 20, 67, 32, 78, WD_DK, INK)
    _rect(d, 21, 68, 31, 77, GLW_HI if (lively or pulse > 0.5) else GLW_AMB)
    _rect(d, 22, 69, 30, 74, GLW_WHT if (lively and warm_tick) else GLW_HI)
    d.line([(26, 68), (26, 77)], fill=WD_DK)
    d.line([(21, 72), (31, 72)], fill=WD_DK)
    _rect(d, 19, 78, 33, 81, WD_MD, INK)
    d.line([(20, 79), (32, 79)], fill=WD_HI)
    for fx, fy, fc in [
        (20, 77, GRN_MD), (22, 76, FLW_RED), (24, 77, GRN_HI), (26, 76, FLW_GLD),
        (28, 77, GRN_LT), (30, 76, FLW_RED), (32, 77, GRN_MD),
    ]:
        d.point((fx, fy), fill=fc)
        d.point((fx, fy + 1), fill=GRN_DK)
    for vx, vy in [(15, 82), (16, 79), (15, 76), (17, 73), (15, 70), (16, 66), (14, 62), (13, 58)]:
        d.point((vx, vy), fill=GRN_MD)
        d.point((vx + 1, vy - 1), fill=GRN_HI if vy % 2 == 0 else GRN_LT)

    # Ground-right outdoor patio: emerald-gold striped awning, oak ale keg & mug table
    _rect(d, 69, 68, 81, 77, WD_DK, INK)
    _rect(d, 70, 69, 80, 76, GLW_HI if lively else GLW_AMB)
    d.line([(75, 69), (75, 76)], fill=WD_DK)
    d.line([(70, 72), (80, 72)], fill=WD_DK)
    d.polygon([(63, 62), (89, 62), (93, 69), (66, 69)], fill=GRN_MD, outline=INK)
    for ax in range(65, 89, 5):
        d.line([(ax, 63), (ax + 3, 68)], fill=GRN_DK)
        d.line([(ax + 1, 63), (ax + 4, 68)], fill=GRN_LT)
        d.line([(ax + 3, 63), (ax + 6, 68)], fill=GLW_AMB)
    d.line([(66, 69), (92, 69)], fill=GRN_DK)
    d.line([(66, 69), (63, 74)], fill=WD_LT)

    _rect(d, 63, 79, 71, 88, WD_MD, INK)
    d.line([(64, 80), (64, 87)], fill=WD_LT)
    d.line([(67, 80), (67, 87)], fill=WD_HI)
    d.line([(63, 82), (71, 82)], fill=IR_MD)
    d.line([(63, 86), (71, 86)], fill=IR_MD)
    d.line([(71, 84), (73, 84)], fill=GLW_AMB)

    _rect(d, 76, 81, 91, 83, WD_LT, INK)
    d.line([(77, 82), (90, 82)], fill=WD_HI)
    _rect(d, 78, 83, 80, 89, WD_DK, INK)
    _rect(d, 87, 83, 89, 89, WD_DK, INK)
    _rect(d, 79, 78, 82, 81, GLW_AMB, INK)
    d.line([(80, 78), (81, 78)], fill=GLW_WHT)
    _rect(d, 85, 78, 88, 81, GLW_AMB, INK)
    d.line([(86, 78), (87, 78)], fill=GLW_WHT)
    if lively and frame % 4 == 0:
        d.point((80, 77), fill=GLW_WHT)

    # Jettied 2nd-story symmetric 5-bay Tudor inn floor
    for cx in [14, 34, 62, 87]:
        d.polygon([(cx, 60), (cx + 4, 60), (cx + 2, 64), (cx, 64)], fill=WD_DK, outline=INK)
        d.point((cx + 1, 61), fill=WD_LT)
    _rect(d, 11, 41, 92, 60, PL_LT, INK)
    _rect(d, 12, 42, 91, 44, PL_DK)
    _rect(d, 78, 44, 91, 59, PL_MD)
    _rect(d, 10, 58, 93, 61, WD_MD, INK)
    d.line([(11, 59), (92, 59)], fill=WD_HI)
    for tx in [11, 29, 43, 58, 72, 90]:
        _rect(d, tx, 42, tx + 2, 58, WD_MD, INK)
        d.line([(tx + 1, 43), (tx + 1, 57)], fill=WD_LT)
    d.line([(32, 57), (42, 44)], fill=WD_MD, width=2)
    d.line([(32, 56), (41, 44)], fill=WD_LT)
    d.line([(61, 44), (71, 57)], fill=WD_MD, width=2)
    d.line([(62, 44), (71, 56)], fill=WD_LT)
    for wr_x in [37, 66]:
        d.ellipse((wr_x - 2, 49, wr_x + 2, 53), fill=GRN_MD, outline=INK)
        d.point((wr_x - 1, 50), fill=GRN_HI)
        d.point((wr_x + 1, 51), fill=FLW_GLD)

    for idx, wx0 in enumerate([16, 46, 76]):
        _rect(d, wx0, 45, wx0 + 9, 55, WD_DK, INK)
        lit = lively or ((frame + idx) % 6 != 0)
        wc = GLW_HI if (lively and ((frame + idx) % 3 != 0)) else (GLW_AMB if lit else GLW_DEEP)
        _rect(d, wx0 + 1, 46, wx0 + 8, 54, wc)
        if lit:
            _rect(d, wx0 + 2, 47, wx0 + 7, 51, GLW_WHT if lively else GLW_HI)
        d.line([(wx0 + 4, 46), (wx0 + 4, 54)], fill=WD_DK)
        d.line([(wx0 + 1, 50), (wx0 + 8, 50)], fill=WD_DK)
        _rect(d, wx0 - 1, 55, wx0 + 10, 56, WD_LT, INK)
    for fx, fc in [(47, GRN_LT), (49, FLW_GLD), (51, GRN_HI), (53, FLW_RED), (54, GRN_LT)]:
        d.point((fx, 54), fill=fc)

    # Terracotta hip roof + center attic dormer
    _draw_terracotta_hip_roof(im)
    _draw_center_dormer(im, frame, lively)

    # Cantilevered foamy ale-mug sign on left corner
    sway = 1 if frame in (3, 4, 5) else 0
    d.line([(1, 47), (12, 47)], fill=IR_DK, width=2)
    d.line([(2, 47), (11, 47)], fill=IR_LT)
    d.line([(8, 48), (11, 51)], fill=IR_DK)
    d.point((3, 46), fill=IR_LT)
    d.point((3, 49), fill=IR_LT)
    d.point((9, 49), fill=IR_LT)
    bx0 = 1 + sway
    _rect(d, bx0, 50, bx0 + 10, 60, WD_DK, INK)
    _rect(d, bx0 + 1, 51, bx0 + 9, 59, (74, 46, 36, 255))
    _rect(d, bx0 + 3, 53, bx0 + 7, 58, GLW_AMB)
    d.line([(bx0 + 4, 54), (bx0 + 4, 57)], fill=GLW_HI)
    d.line([(bx0 + 8, 54), (bx0 + 8, 57)], fill=GLW_ORG)
    d.line([(bx0 + 2, 52), (bx0 + 7, 52)], fill=GLW_WHT)
    d.point((bx0 + 3, 53), fill=GLW_WHT)

    # Festive warm string lanterns along 2nd-story overhang
    lantern_xs = [24, 38, 49, 60, 74]
    for i in range(len(lantern_xs) - 1):
        x0, x1 = lantern_xs[i], lantern_xs[i + 1]
        d.line([(x0, 61), ((x0 + x1) // 2, 63), (x1, 61)], fill=IR_DK)
    for idx, lx in enumerate(lantern_xs):
        bright = lively or ((frame + idx) % 3 == 0)
        l_outer = GLW_ORG if bright else GLW_DEEP
        l_core = GLW_WHT if (lively and (frame + idx) % 2 == 0) else (GLW_HI if bright else GLW_AMB)
        if lively:
            for hx, hy in [(lx - 2, 63), (lx + 2, 63), (lx - 1, 65), (lx + 1, 65), (lx, 66)]:
                _blend_over(im, hx, hy, (255, 196, 82, 125))
        _rect(d, lx - 1, 61, lx + 1, 65, l_outer, INK)
        d.point((lx, 62), fill=l_core)
        d.point((lx, 63), fill=GLW_HI if bright else GLW_AMB)
        d.point((lx, 64), fill=GLW_AMB if bright else GLW_ORG)

    # Cozy white chimney smoke & lively doorway cheer sparkles
    for puff_idx in range(3):
        t = ((frame + puff_idx * 3) % 8) / 8.0
        px = int(round(20 + math.sin(t * math.pi * 1.3 + puff_idx) * 2.0 + t * 2.5))
        py = int(round(11 - t * 9.5))
        rad = 1 if t < 0.25 else (2 if t < 0.7 else 1)
        col_s = TSMK_DK if t < 0.35 else (TSMK_MD if t < 0.72 else TSMK_LT)
        for dy in range(-rad, rad + 1):
            for dx in range(-rad, rad + 1):
                if abs(dx) + abs(dy) <= rad + (1 if rad == 2 else 0):
                    _blend_over(im, px + dx, py + dy, col_s)
        if rad >= 2:
            _blend_over(im, px - 1, py - 1, TSMK_LT)

    if lively:
        for s_idx, (sx0, sy0, dx_s) in enumerate([(44, 72, -3), (52, 70, 4), (48, 76, 1)]):
            st = ((frame + s_idx * 3) % 8) / 8.0
            if st < 0.75:
                spx = int(round(sx0 + dx_s * st + math.sin(st * math.tau) * 1.5))
                spy = int(round(sy0 - st * 8.0))
                _blend_over(im, spx, spy, GLW_WHT if st < 0.3 else (GLW_HI if st < 0.6 else (255, 198, 86, 170)))
    return im


# =============================================================================
# SHARED TILED ROOF HELPER & UPGRADED TOWN HALL, BARRACKS, MEDICAL CAMP, COTTAGE
# =============================================================================
MARB_DK   = (146, 144, 152, 255)
MARB_LT   = (194, 192, 198, 255)
MARB_HI   = (226, 224, 226, 255)
RY_SEAM   = (34, 46, 72, 255)
RY_DK     = (48, 66, 102, 255)
RY_MD     = (64, 88, 134, 255)
RY_LT     = (88, 116, 168, 255)
RY_HI     = (124, 152, 200, 255)
GLD_DK    = (148, 102, 34, 255)
GLD_MD    = (214, 156, 52, 255)
GLD_LT    = (248, 204, 84, 255)
GLD_HI    = (255, 244, 178, 255)
IR_SEAM   = (38, 42, 50, 255)
CR_DK     = (114, 30, 38, 255)
CR_MD     = (174, 44, 52, 255)
CR_LT     = (224, 76, 76, 255)
CN_SHD    = (172, 160, 142, 255)
CN_MD     = (218, 206, 184, 255)
CN_LT     = (244, 236, 218, 255)
CN_HI     = (255, 252, 242, 255)
POT_GRN   = (84, 212, 128, 255)
POT_CYN   = (86, 218, 238, 255)
POT_HI    = (216, 255, 232, 255)
TH_SEAM   = (108, 74, 34, 255)
TH_DK     = (144, 102, 46, 255)
TH_MD     = (184, 134, 62, 255)
TH_LT     = (218, 168, 86, 255)
TH_HI     = (242, 202, 118, 255)
FLW_PNK   = (232, 108, 124, 255)
FLW_BLU   = (124, 186, 242, 255)
PL_HI     = (254, 238, 204, 255)


def _clipped_tiled_roof(im: Image.Image, pts: list[tuple[int, int]], seam, dk, md, lt, hi, slope: float = 0.0, tile_w: int = 6, tile_h: int = 4) -> None:
    W, H = im.size
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon(pts, fill=255)
    roof = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(roof)
    rd.polygon(pts, fill=md)
    xs = [p[0] for p in pts]
    ys = [p[1] for p in pts]
    x_min, x_max = max(0, min(xs)), min(W - 1, max(xs))
    y_min, y_max = max(0, min(ys)), min(H - 1, max(ys))
    for y in range(y_min, y_max + 1):
        for x in range(x_min, x_max + 1):
            if mask.getpixel((x, y)) == 0:
                continue
            sy = (y - y_min) + (x - x_min) * slope
            row = int(sy // tile_h)
            ir = int(sy) % tile_h
            stagger = (row % 2) * (tile_w // 2)
            col = (x + stagger) // tile_w
            ic = (x + stagger) % tile_w
            if ir == tile_h - 1:
                c = seam
            elif ic == 0:
                c = dk
            else:
                hv = (row * 7 + col * 11 + row * col * 3) % 10
                if ir == 0:
                    c = hi if hv in (1, 4, 8) else lt
                elif hv in (0, 5):
                    c = dk
                elif hv in (2, 7):
                    c = lt
                else:
                    c = md
            roof.putpixel((x, y), c)
    rd.polygon(pts, outline=INK)
    im.alpha_composite(roof)


def draw_enhanced_town_hall_frame(frame: int = 0, lively: bool = False) -> Image.Image:
    """116x92 Royal Cobalt-Slate Civic Clock Hall (anchor [58, 89]); closed idle or open golden hall."""
    W, H = 116, 92
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    wave1 = [0, 1, 1, 0, -1, -1, 0, 1][frame % 8]
    wave2 = [1, 0, -1, -1, 0, 1, 1, 0][frame % 8]
    warm = (frame % 4) in (1, 2)

    _rect(d, 8, 52, 108, 87, PL_MD, INK)
    _rect(d, 9, 53, 107, 57, PL_DK)
    _rect(d, 11, 57, 35, 78, PL_LT)
    _rect(d, 38, 57, 77, 84, PL_HI if lively else PL_LT)
    _rect(d, 81, 57, 105, 78, PL_MD)

    _rect(d, 7, 78, 109, 87, ST_MD, INK)
    d.line([(8, 79), (108, 79)], fill=ST_HI)
    d.line([(8, 86), (108, 86)], fill=ST_DK)
    d.line([(8, 82), (34, 82)], fill=INK_SOFT)
    d.line([(81, 82), (108, 82)], fill=INK_SOFT)
    for bx in [14, 22, 30, 86, 94, 102]:
        d.line([(bx, 79), (bx, 82)], fill=INK_SOFT)
        d.point((bx + 1, 80), fill=ST_LT)
    for bx in [11, 19, 27, 83, 91, 99]:
        d.line([(bx, 82), (bx, 86)], fill=INK_SOFT)
        d.point((bx + 1, 84), fill=ST_DK)

    _rect(d, 38, 83, 77, 85, MARB_HI, INK)
    _rect(d, 35, 85, 80, 87, MARB_LT, INK)
    _rect(d, 32, 87, 83, 89, MARB_DK, INK)
    d.line([(39, 84), (76, 84)], fill=CN_HI)
    d.line([(36, 86), (79, 86)], fill=MARB_HI)
    if lively:
        d.line([(46, 84), (69, 84)], fill=GLD_LT)
        d.line([(48, 86), (67, 86)], fill=GLD_MD)

    for px in [8, 35, 78, 106]:
        _rect(d, px, 52, px + 2, 84, WD_MD, INK)
        d.line([(px + 1, 53), (px + 1, 83)], fill=WD_LT)
    for cx in [41, 71]:
        _rect(d, cx, 55, cx + 3, 83, MARB_LT, INK)
        d.line([(cx + 1, 56), (cx + 1, 82)], fill=MARB_HI)
        _rect(d, cx - 1, 54, cx + 4, 56, MARB_HI, INK)
        _rect(d, cx - 1, 81, cx + 4, 83, MARB_DK, INK)

    for wx in [14, 24, 83, 94]:
        d.polygon([(wx, 75), (wx, 64), (wx + 2, 60), (wx + 6, 60), (wx + 8, 64), (wx + 8, 75)], fill=WD_DK, outline=INK)
        wc = F_GLD if (lively or (frame + wx) % 6 != 0) else GLD_MD
        d.polygon([(wx + 1, 74), (wx + 1, 64), (wx + 3, 61), (wx + 5, 61), (wx + 7, 64), (wx + 7, 74)], fill=wc)
        _rect(d, wx + 2, 63, wx + 6, 70, F_WHT if lively else GLD_HI)
        d.line([(wx + 4, 61), (wx + 4, 74)], fill=WD_DK)
        d.line([(wx + 1, 68), (wx + 7, 68)], fill=WD_DK)
        _rect(d, wx - 1, 75, wx + 9, 77, MARB_LT, INK)

    d.polygon([(46, 83), (46, 64), (51, 59), (64, 59), (69, 64), (69, 83)], fill=MARB_LT, outline=INK)
    if not lively:
        d.polygon([(48, 83), (48, 65), (52, 61), (63, 61), (67, 65), (67, 83)], fill=WD_DK, outline=INK)
        _rect(d, 49, 65, 57, 82, WD_MD)
        _rect(d, 58, 65, 66, 82, WD_MD)
        d.line([(57, 62), (57, 82)], fill=INK)
        d.line([(50, 66), (50, 81)], fill=WD_LT)
        d.line([(59, 66), (59, 81)], fill=WD_LT)
        _rect(d, 52, 67, 54, 70, GLD_LT, INK)
        _rect(d, 61, 67, 63, 70, GLD_LT, INK)
        d.point((56, 75), fill=GLD_HI)
        d.point((59, 75), fill=GLD_HI)
    else:
        d.polygon([(48, 83), (48, 65), (52, 61), (63, 61), (67, 65), (67, 83)], fill=(96, 62, 42, 255), outline=INK)
        _rect(d, 50, 66, 65, 82, (148, 98, 56, 255))
        d.line([(57, 61), (57, 66)], fill=GLD_MD)
        _rect(d, 53, 66, 62, 68, GLD_LT)
        for lx in [53, 57, 62]:
            d.point((lx, 65), fill=F_WHT if warm else GLD_HI)
        _rect(d, 52, 76, 63, 81, RY_MD, INK)
        d.line([(53, 77), (62, 77)], fill=GLD_LT)
        _rect(d, 47, 65, 49, 82, WD_DK, INK)
        _rect(d, 66, 65, 68, 82, WD_DK, INK)

    _clipped_tiled_roof(im, [(18, 32), (97, 32), (112, 52), (111, 55), (4, 55), (3, 52)], RY_SEAM, RY_DK, RY_MD, RY_LT, RY_HI, 0.0, 6, 4)
    _rect(d, 17, 30, 98, 33, GLD_MD, INK)
    d.line([(18, 31), (97, 31)], fill=GLD_HI)
    _rect(d, 4, 52, 111, 55, WD_MD, INK)
    d.line([(5, 53), (110, 53)], fill=WD_HI)

    d.polygon([(35, 54), (35, 42), (57, 20), (58, 20), (80, 42), (80, 54)], fill=PL_LT, outline=INK)
    d.line([(37, 43), (57, 23), (78, 43)], fill=PL_MD, width=2)
    # Regal marble & gold civic frieze band beneath clock face
    _rect(d, 36, 48, 79, 53, MARB_LT, INK)
    d.line([(37, 49), (78, 49)], fill=MARB_HI)
    d.line([(38, 51), (77, 51)], fill=GLD_MD)
    for mx in range(40, 76, 5):
        d.point((mx, 51), fill=GLD_HI)
    # Mini royal crest plaque centered on frieze
    _rect(d, 55, 47, 60, 53, RY_MD, INK)
    d.point((57, 49), fill=GLD_HI)
    d.point((58, 50), fill=GLD_LT)

    d.polygon([(30, 44), (56, 17), (59, 17), (85, 44), (83, 47), (57, 22), (32, 47)], fill=RY_DK, outline=INK)
    d.line([(32, 43), (57, 19), (83, 43)], fill=GLD_LT)
    d.line([(33, 44), (57, 20), (82, 44)], fill=RY_HI)

    d.ellipse((50, 30, 65, 45), fill=GLD_MD, outline=INK)
    d.ellipse((52, 32, 63, 43), fill=CN_HI, outline=GLD_DK)
    for hx, hy in [(57, 33), (62, 37), (57, 42), (53, 37)]:
        d.point((hx, hy), fill=INK)
    d.line([(57, 37), (57, 33)], fill=INK)
    d.line([(57, 37), (61, 36 if frame < 4 else 38)], fill=RY_DK)
    d.point((57, 37), fill=GLD_LT)
    if lively and frame % 2 == 0:
        d.point((53, 33), fill=F_WHT)

    _rect(d, 52, 11, 63, 18, MARB_LT, INK)
    _rect(d, 54, 12, 61, 17, DEEP)
    bell_x = 57 + (1 if (lively and frame in (1, 2)) else (-1 if (lively and frame in (5, 6)) else 0))
    d.polygon([(bell_x - 2, 16), (bell_x - 1, 13), (bell_x + 1, 13), (bell_x + 2, 16)], fill=GLD_LT)
    d.point((bell_x, 14), fill=GLD_HI)
    d.polygon([(50, 11), (57, 5), (58, 5), (65, 11)], fill=RY_MD, outline=INK)
    d.line([(52, 10), (57, 6), (63, 10)], fill=RY_HI)
    d.line([(57, 2), (57, 5)], fill=GLD_LT, width=2)
    d.point((57, 1), fill=GLD_HI)
    if lively and frame in (2, 6):
        _blend_over(im, 50, 14, (255, 232, 120, 210))
        _blend_over(im, 65, 14, (255, 232, 120, 210))

    for bx, wv in [(37, wave1), (75, wave2)]:
        _rect(d, bx - 1, 56, bx + 4, 57, GLD_LT, INK)
        pts = [(bx, 58), (bx + 3, 58), (bx + 3 + wv, 70), (bx + 1 + wv, 73), (bx + wv, 70)]
        d.polygon(pts, fill=RY_MD, outline=INK)
        d.line([(bx + 1, 59), (bx + 1 + wv, 70)], fill=GLD_LT)
        d.point((bx + 2, 63), fill=GLD_HI)

    _rect(d, 56, 54, 59, 58, GLD_DK, INK)
    d.rectangle((57, 55, 58, 57), fill=F_WHT if (lively or warm) else F_GLD)
    return im


def draw_enhanced_barracks_frame(frame: int = 0, active: bool = False) -> Image.Image:
    """108x90 Fortified Stone Garrison Keep & Watchtower (anchor [54, 87]); idle or active training hall."""
    W, H = 108, 90
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    sway = [0, 1, 1, 0, -1, 0, 1, 0][frame % 8]
    peak = ([6, 7, 8, 7, 6, 8, 7, 6][frame % 8]) + (2 if active else 0)

    _rect(d, 6, 51, 66, 87, ST_MD, INK)
    for sy in range(55, 86, 5):
        d.line([(7, sy), (65, sy)], fill=INK_SOFT)
        off = 4 if (sy // 5) % 2 == 0 else 0
        for sx in range(11 + off, 64, 9):
            d.line([(sx, sy - 4), (sx, sy)], fill=INK_SOFT)
            d.point((sx + 1, sy - 3), fill=ST_LT)
    _rect(d, 5, 82, 67, 87, ST_DK, INK)
    d.line([(6, 83), (66, 83)], fill=ST_LT)
    for bx in [6, 63]:
        _rect(d, bx, 51, bx + 2, 85, WD_DK, INK)
        d.line([(bx + 1, 52), (bx + 1, 84)], fill=WD_MD)

    d.polygon([(20, 87), (20, 64), (25, 58), (45, 58), (50, 64), (50, 87)], fill=ST_LT, outline=INK)
    for vx, vy in [(22, 62), (27, 59), (35, 59), (43, 59), (48, 62)]:
        d.point((vx, vy), fill=ST_HI)
    if not active:
        d.polygon([(23, 87), (23, 66), (27, 61), (43, 61), (47, 66), (47, 87)], fill=WD_DK, outline=INK)
        _rect(d, 24, 65, 34, 86, WD_MD)
        _rect(d, 36, 65, 46, 86, WD_MD)
        d.line([(35, 62), (35, 86)], fill=INK)
        for iy in [68, 75, 82]:
            d.line([(24, iy), (46, iy)], fill=IR_DK, width=2)
            for ix in [26, 31, 39, 44]:
                d.point((ix, iy), fill=IR_HI)
    else:
        d.polygon([(23, 87), (23, 66), (27, 61), (43, 61), (47, 66), (47, 87)], fill=(56, 36, 32, 255), outline=INK)
        _rect(d, 25, 66, 45, 86, (94, 58, 42, 255))
        for rx in [28, 32, 36]:
            d.line([(rx, 68), (rx, 84)], fill=WD_HI)
            d.point((rx, 67), fill=IR_HI)
        d.ellipse((39, 71, 44, 77), fill=CR_MD, outline=GLD_LT)
        d.point((41, 74), fill=GLD_HI)
        for px in range(25, 46, 4):
            d.line([(px, 61), (px, 65)], fill=IR_LT)
        _rect(d, 21, 85, 49, 87, ST_HI, INK)
        d.line([(25, 86), (45, 86)], fill=F_GLD)

    d.polygon([(11, 63), (17, 63), (17, 70), (14, 74), (11, 70)], fill=CR_MD, outline=INK)
    d.line([(14, 64), (14, 72)], fill=GLD_LT)
    d.line([(12, 67), (16, 67)], fill=GLD_LT)
    for sx in [53, 56, 59]:
        d.line([(sx, 62), (sx, 83)], fill=WD_LT)
        d.polygon([(sx - 1, 62), (sx, 57), (sx + 1, 62)], fill=IR_HI if (active and (sx + frame) % 3 == 0) else IR_LT)
    _rect(d, 51, 75, 61, 77, WD_DK, INK)

    _clipped_tiled_roof(im, [(12, 32), (65, 32), (67, 51), (4, 51)], IR_SEAM, IR_DK, IR_MD, IR_LT, IR_HI, 0.0, 6, 4)
    _rect(d, 11, 30, 66, 33, CR_MD, INK)
    d.line([(12, 31), (65, 31)], fill=CR_LT)
    _rect(d, 4, 50, 67, 53, IR_DK, INK)
    d.line([(5, 51), (66, 51)], fill=IR_LT)

    _rect(d, 64, 29, 100, 87, ST_MD, INK)
    d.line([(65, 30), (65, 86)], fill=ST_HI)
    d.line([(99, 30), (99, 86)], fill=ST_DK)
    for ty in range(34, 86, 5):
        d.line([(65, ty), (99, ty)], fill=INK_SOFT)
        off = 5 if (ty // 5) % 2 == 0 else 1
        for tx in range(66 + off, 98, 9):
            d.line([(tx, ty - 4), (tx, ty)], fill=INK_SOFT)
            d.point((tx + 1, ty - 3), fill=ST_LT)
    _rect(d, 63, 82, 101, 87, ST_DK, INK)
    d.line([(64, 83), (100, 83)], fill=ST_LT)

    for ay in [40, 58]:
        _rect(d, 72, ay, 75, ay + 9, DEEP, INK)
        d.line([(71, ay + 3), (76, ay + 3)], fill=DEEP)
        if active:
            d.line([(73, ay + 2), (74, ay + 7)], fill=F_ORG)
    _rect(d, 82, 41, 93, 43, GLD_LT, INK)
    b_pts = [(83, 44), (92, 44), (92, 62), (87 + sway, 68), (83, 62)]
    d.polygon(b_pts, fill=CR_MD, outline=INK)
    d.line([(87, 45), (87, 65)], fill=GLD_LT, width=2)
    d.line([(84, 52), (91, 52)], fill=GLD_LT)
    d.point((87, 52), fill=GLD_HI)

    _rect(d, 62, 26, 102, 30, ST_LT, INK)
    d.line([(63, 27), (101, 27)], fill=ST_HI)
    for mx in [62, 72, 82, 92]:
        _rect(d, mx, 21, mx + 7, 26, ST_LT, INK)
        d.line([(mx + 1, 22), (mx + 6, 22)], fill=ST_HI)

    d.polygon([(70, 22), (68, 17), (79, 17), (77, 22)], fill=IR_DK, outline=INK)
    d.line([(69, 18), (78, 18)], fill=IR_LT)
    d.polygon([(70, 17), (71, 17 - peak + 3), (73 + sway, 17 - peak), (76, 17 - peak + 3), (77, 17)], fill=F_ORG)
    d.polygon([(71, 17), (73 + sway, 17 - max(3, peak - 2)), (76, 17)], fill=F_GLD)
    d.rectangle((73, 15, 74, 17), fill=F_WHT)
    d.line([(66, 22), (79, 22)], fill=F_ORG if active else GLD_MD)
    if active:
        for e_i in range(2):
            et = ((frame + e_i * 4) % 8) / 8.0
            ex = int(round(73 + math.sin(et * math.tau + e_i) * 3.0))
            ey = int(round(14 - et * 10.0))
            _blend_over(im, ex, ey, F_WHT if et < 0.3 else F_GLD)

    d.line([(91, 6), (91, 21)], fill=WD_HI, width=2)
    d.point((91, 5), fill=GLD_HI)
    w_mid = [0, 1, 1, 0, -1, -1, 0, 1][frame % 8]
    w_tip = [1, 1, 0, -1, -1, 0, 1, 1][frame % 8]
    p_pts = [(92, 7), (99, 8 + w_mid), (106, 9 + w_tip), (103, 11 + w_tip), (106, 13 + w_tip), (99, 13 + w_mid), (92, 14)]
    d.polygon(p_pts, fill=CR_MD, outline=INK)
    d.line([(93, 10), (102, 11 + w_tip)], fill=GLD_LT)
    return im


def draw_enhanced_medical_camp_frame(frame: int = 0, active: bool = False) -> Image.Image:
    """98x82 Ivory & Crimson Apothecary Pavilion (anchor [49, 79]); idle or active healing glow."""
    W, H = 98, 82
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    ripple = [0, 1, 1, 0, -1, -1, 0, 1][frame % 8]
    warm = (frame % 4) in (1, 2)

    d.line([(12, 48), (4, 77)], fill=WD_MD)
    d.line([(85, 48), (94, 77)], fill=WD_MD)
    _rect(d, 3, 75, 5, 79, WD_LT, INK)
    _rect(d, 93, 75, 95, 79, WD_LT, INK)

    _rect(d, 12, 46, 60, 78, CN_LT, INK)
    _rect(d, 60, 46, 87, 78, CN_MD, INK)
    for fx in [17, 23, 50, 56]:
        d.line([(fx, 49), (fx, 77)], fill=CN_SHD)
    d.line([(61, 48), (86, 48)], fill=CN_SHD)
    _rect(d, 11, 75, 88, 79, WD_MD, INK)
    d.line([(12, 76), (87, 76)], fill=WD_LT)
    for px in [12, 58, 85]:
        _rect(d, px, 46, px + 2, 78, WD_MD, INK)
        d.line([(px + 1, 47), (px + 1, 77)], fill=WD_HI)

    open_w = 2 if active else 0
    _rect(d, 25 - open_w, 52, 47 + open_w, 78, (54, 38, 36, 255), INK)
    _rect(d, 27 - open_w, 54, 45 + open_w, 77, (84, 56, 44, 255))
    d.line([(28, 61), (44, 61)], fill=WD_HI)
    for idx, (vx, vc) in enumerate([(29, POT_GRN), (32, CR_LT), (35, POT_CYN), (38, POT_GRN), (41, GLD_LT)]):
        d.rectangle((vx, 57, vx + 1, 60), fill=vc)
        if active or (frame + idx) % 4 == 0:
            d.point((vx, 57), fill=POT_HI)
    _rect(d, 28, 69, 44, 76, WD_MD, INK)
    _rect(d, 29, 67, 43, 72, CN_HI, INK)
    _rect(d, 29, 67, 33, 70, CN_LT)
    _rect(d, 34, 68, 43, 72, CR_MD)
    d.line([(34, 68), (43, 68)], fill=CR_LT)
    d.polygon([(22, 50), (27 - open_w, 50), (25 - open_w, 64), (27 - open_w, 78), (20, 78)], fill=CN_HI, outline=INK)
    d.polygon([(45 + open_w, 50), (50, 50), (52, 78), (45 + open_w, 78), (47 + open_w, 64)], fill=CN_HI, outline=INK)
    d.line([(21, 64), (26 - open_w, 64)], fill=CR_MD, width=2)
    d.line([(46 + open_w, 64), (51, 64)], fill=CR_MD, width=2)

    d.line([(14, 52), (20, 52)], fill=WD_DK)
    for hx in [15, 18]:
        d.line([(hx, 53), (hx, 58)], fill=GRN_MD, width=2)
        d.point((hx, 55), fill=GRN_HI)
    _rect(d, 51, 55, 55, 61, GLD_DK, INK)
    _rect(d, 52, 56, 54, 60, F_WHT if (active or warm) else F_GLD)
    if active:
        _blend_over(im, 53, 62, (255, 224, 128, 120))

    _rect(d, 64, 63, 83, 66, WD_LT, INK)
    d.line([(65, 64), (82, 64)], fill=WD_HI)
    _rect(d, 65, 66, 67, 78, WD_DK, INK)
    _rect(d, 80, 66, 82, 78, WD_DK, INK)
    _rect(d, 67, 71, 80, 73, WD_MD, INK)
    _rect(d, 66, 59, 69, 63, POT_GRN, INK)
    d.point((67, 60), fill=POT_HI)
    _rect(d, 71, 60, 73, 63, POT_CYN, INK)
    _rect(d, 76, 60, 80, 63, ST_LT, INK)
    d.line([(79, 58), (81, 60)], fill=ST_HI)

    roof_pts = [(36, 20), (68, 18), (91, 45), (90, 49), (58, 51)]
    mask = Image.new("L", (W, H), 0)
    ImageDraw.Draw(mask).polygon(roof_pts, fill=255)
    roof = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    rd = ImageDraw.Draw(roof)
    for y in range(18, 52):
        for x in range(36, 92):
            if mask.getpixel((x, y)) == 0:
                continue
            stripe = ((x - (y - 18)) // 6) % 2
            c = CN_HI if stripe == 0 else CN_MD
            if y >= 45:
                c = CR_MD if ((x // 5) % 2 == 0) else CN_HI
            roof.putpixel((x, y), c)
    rd.polygon(roof_pts, outline=INK)
    rd.line([(36, 20), (68, 18)], fill=WD_HI, width=2)
    im.alpha_composite(roof)

    d.polygon([(11, 48), (36, 21), (61, 48)], fill=CN_HI, outline=INK)
    d.line([(13, 47), (36, 24), (59, 47)], fill=CN_LT, width=2)
    d.polygon([(7, 48), (34, 19), (38, 19), (64, 48), (62, 51), (36, 24), (10, 51)], fill=WD_MD, outline=INK)
    d.line([(9, 48), (36, 21), (62, 48)], fill=WD_HI)
    _rect(d, 33, 30, 39, 44, CR_MD, INK)
    _rect(d, 29, 34, 43, 40, CR_MD, INK)
    _rect(d, 34, 31, 38, 43, CR_LT)
    _rect(d, 30, 35, 42, 39, CR_LT)
    d.rectangle((34, 35, 37, 38), fill=CR_MD)

    d.line([(36, 8), (36, 19)], fill=WD_HI, width=2)
    d.point((36, 7), fill=GLD_HI)
    f_pts = [(37, 9), (44, 10 + ripple), (51, 11 - ripple), (44, 14 + ripple), (37, 15)]
    d.polygon(f_pts, fill=CN_HI, outline=INK)
    d.line([(40, 12), (44, 12 + ripple)], fill=CR_MD)
    d.line([(42, 10), (42, 14)], fill=CR_MD)

    if active:
        for idx, (sx0, sy0) in enumerate([(34, 62), (40, 66), (68, 57), (31, 68)]):
            st = ((frame + idx * 2) % 8) / 8.0
            if st < 0.8:
                spx = int(round(sx0 + math.sin(st * math.tau + idx) * 2.0))
                spy = int(round(sy0 - st * 11.0))
                sc = POT_HI if st < 0.35 else (POT_GRN if idx % 2 == 0 else POT_CYN)
                _blend_over(im, spx, spy, sc)
                if st < 0.45:
                    _blend_over(im, spx - 1, spy, (140, 244, 180, 140))
                    _blend_over(im, spx + 1, spy, (140, 244, 180, 140))
    return im


def draw_enhanced_cottage(stage: int = 4, frame: int = 0, lively: bool = False) -> Image.Image:
    """96x86 Golden-Thatch Woodland Cottage stages 0..4 (anchor [48, 83]); Stage 4 has 8f smoke + open-door hover."""
    W, H = 96, 86
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    warm = (frame % 4) in (1, 2)

    if stage <= 0:
        d.line([(24, 62), (14, 81)], fill=WD_MD)
        d.line([(72, 62), (82, 81)], fill=WD_MD)
        _rect(d, 13, 79, 15, 83, WD_LT, INK)
        _rect(d, 81, 79, 83, 83, WD_LT, INK)
        _rect(d, 19, 78, 77, 83, ST_MD, INK)
        d.line([(20, 79), (76, 79)], fill=ST_LT)
        d.polygon([(22, 80), (48, 45), (74, 80)], fill=CN_MD, outline=INK)
        d.polygon([(26, 80), (48, 50), (66, 80)], fill=CN_LT)
        d.line([(28, 79), (48, 52)], fill=CN_HI)
        d.polygon([(38, 80), (48, 60), (58, 80)], fill=DEEP, outline=INK)
        _rect(d, 42, 75, 54, 79, F_ORG, INK)
        d.line([(43, 76), (53, 76)], fill=F_GLD)
        d.polygon([(35, 80), (44, 61), (47, 61), (39, 80)], fill=CN_HI, outline=INK)
        d.polygon([(61, 80), (52, 61), (49, 61), (57, 80)], fill=CN_HI, outline=INK)
        d.line([(48, 41), (48, 46)], fill=WD_HI, width=2)
        d.line([(76, 62), (76, 82)], fill=WD_MD, width=2)
        d.line([(76, 63), (80, 63)], fill=WD_LT)
        _rect(d, 78, 64, 81, 68, IR_DK, INK)
        d.rectangle((79, 65, 80, 67), fill=F_WHT if warm else F_GLD)
        _rect(d, 63, 73, 73, 81, WD_MD, INK)
        d.line([(64, 74), (72, 80)], fill=WD_DK)
        d.line([(64, 74), (72, 74)], fill=WD_HI)
        return im

    if stage == 1:
        _rect(d, 11, 76, 85, 83, ST_MD, INK)
        d.line([(12, 77), (84, 77)], fill=ST_HI)
        d.line([(12, 79), (84, 79)], fill=INK_SOFT)
        for bx in [18, 28, 38, 48, 58, 68, 78]:
            d.line([(bx, 77), (bx, 82)], fill=INK_SOFT)
        for px in [14, 34, 57, 81]:
            _rect(d, px, 50, px + 2, 77, WD_MD, INK)
            d.line([(px + 1, 51), (px + 1, 76)], fill=WD_HI)
        _rect(d, 13, 49, 84, 52, WD_MD, INK)
        d.line([(14, 50), (83, 50)], fill=WD_HI)
        d.line([(13, 51), (36, 26), (59, 51)], fill=WD_LT, width=3)
        d.line([(14, 50), (36, 27), (58, 50)], fill=WD_HI)
        d.line([(36, 26), (68, 25), (84, 50)], fill=WD_LT, width=2)
        for rx in [46, 56, 66]:
            d.line([(rx, 26), (rx + 14, 50)], fill=WD_MD)
        d.line([(16, 75), (34, 53)], fill=WD_DK, width=2)
        d.line([(59, 53), (80, 75)], fill=WD_DK, width=2)
        _rect(d, 20, 73, 40, 77, WD_LT, INK)
        _rect(d, 22, 69, 38, 73, WD_HI, INK)
        _rect(d, 63, 73, 77, 75, WD_LT, INK)
        d.line([(65, 75), (63, 81)], fill=WD_DK, width=2)
        d.line([(75, 75), (77, 81)], fill=WD_DK, width=2)
        return im

    if stage >= 3:
        _rect(d, 69, 22, 79, 46, ST_MD, INK)
        d.line([(70, 23), (70, 45)], fill=ST_LT)
        d.line([(78, 23), (78, 45)], fill=ST_DK)
        for cy, off in [(27, 2), (32, 5), (37, 1), (42, 4)]:
            d.line([(70, cy), (78, cy)], fill=INK_SOFT)
            d.line([(70 + off, cy - 4), (70 + off, cy)], fill=INK_SOFT)
        _rect(d, 67, 19, 81, 23, ST_LT, INK)
        d.line([(68, 20), (80, 20)], fill=ST_HI)
        _rect(d, 69, 18, 79, 19, DEEP, INK)

    _rect(d, 12, 52, 58, 82, PL_MD, INK)
    _rect(d, 58, 52, 85, 82, PL_DK, INK)
    _rect(d, 14, 55, 56, 77, PL_HI if (stage >= 4 and lively) else PL_LT)
    _rect(d, 13, 53, 57, 56, PL_DK)
    _rect(d, 11, 77, 86, 83, ST_MD, INK)
    d.line([(12, 78), (85, 78)], fill=ST_HI)
    d.line([(12, 80), (85, 80)], fill=INK_SOFT)
    for bx in [18, 26, 48, 56, 65, 74]:
        d.line([(bx, 78), (bx, 82)], fill=INK_SOFT)
        d.point((bx + 1, 79), fill=ST_LT)
    for px in [12, 56, 83]:
        _rect(d, px, 52, px + 2, 80, WD_MD, INK)
        d.line([(px + 1, 53), (px + 1, 79)], fill=WD_LT)
    _rect(d, 12, 51, 85, 54, WD_MD, INK)
    d.line([(13, 52), (84, 52)], fill=WD_HI)

    d.polygon([(14, 52), (35, 30), (56, 52)], fill=PL_LT)
    d.line([(16, 51), (35, 33), (54, 51)], fill=PL_MD, width=2)
    _rect(d, 34, 33, 36, 51, WD_MD, INK)
    d.line([(23, 43), (47, 43)], fill=WD_MD, width=2)
    if stage >= 4:
        d.line([(22, 51), (34, 43)], fill=WD_MD, width=2)
        d.line([(48, 51), (36, 43)], fill=WD_MD, width=2)
        d.ellipse((30, 36, 40, 46), fill=WD_DK, outline=INK)
        d.ellipse((31, 37, 39, 45), fill=F_GLD if (lively or warm) else GLD_MD)
        d.ellipse((33, 39, 37, 43), fill=F_WHT if lively else GLD_HI)
        d.line([(35, 37), (35, 45)], fill=WD_DK)
        d.line([(31, 41), (39, 41)], fill=WD_DK)

    d.polygon([(31, 82), (31, 66), (35, 61), (41, 61), (45, 66), (45, 82)], fill=WD_DK, outline=INK)
    if stage >= 4 and lively:
        d.polygon([(33, 82), (33, 66), (36, 63), (40, 63), (43, 66), (43, 82)], fill=(96, 58, 38, 255), outline=INK)
        _rect(d, 34, 67, 42, 81, (132, 82, 48, 255))
        _rect(d, 36, 72, 41, 78, ST_DK, INK)
        _rect(d, 37, 74, 40, 77, F_ORG)
        _rect(d, 38, 75, 39, 76, F_WHT if warm else F_GLD)
        _rect(d, 31, 66, 33, 81, WD_MD, INK)
        _rect(d, 30, 80, 46, 83, ST_HI, INK)
        d.line([(33, 81), (43, 81)], fill=F_GLD)
    else:
        _rect(d, 33, 65, 43, 81, WD_MD)
        d.line([(36, 64), (36, 81)], fill=WD_DK)
        d.line([(40, 64), (40, 81)], fill=WD_DK)
        d.line([(34, 66), (34, 80)], fill=WD_LT)
        if stage >= 3:
            _rect(d, 36, 67, 40, 70, F_GLD if warm else GLD_MD, INK)
        d.point((42, 73), fill=GLD_HI)
        _rect(d, 30, 80, 46, 83, ST_LT, INK)

    if stage >= 3:
        d.line([(45, 62), (50, 62)], fill=WD_DK)
        _rect(d, 47, 63, 51, 68, IR_DK, INK)
        d.rectangle((48, 64, 50, 67), fill=F_GLD)
        d.point((49, 65), fill=F_WHT if (lively or warm) else F_GLD)
        if lively:
            _blend_over(im, 49, 69, (255, 210, 96, 120))

    for wx, wy in [(17, 61), (66, 59)]:
        _rect(d, wx, wy, wx + 9, wy + 10, WD_DK, INK)
        _rect(d, wx + 1, wy + 1, wx + 8, wy + 9, F_GLD if (stage >= 3 and (lively or warm)) else GLD_LT)
        _rect(d, wx + 2, wy + 2, wx + 7, wy + 6, F_WHT if (stage >= 4 or lively) else GLD_HI)
        d.line([(wx + 4, wy + 1), (wx + 4, wy + 9)], fill=WD_DK)
        d.line([(wx + 1, wy + 5), (wx + 8, wy + 5)], fill=WD_DK)
        if stage >= 3:
            _rect(d, wx - 1, wy + 10, wx + 10, wy + 12, WD_MD, INK)
            for fx, fc in [(wx, GRN_LT), (wx + 2, FLW_PNK), (wx + 5, GRN_HI), (wx + 7, FLW_BLU), (wx + 9, GRN_LT)]:
                d.point((fx, wy + 9), fill=fc)

    if stage >= 3:
        _rect(d, 63, 74, 79, 81, WD_DK, INK)
        for lx in range(65, 78, 3):
            for ly in (76, 79):
                d.rectangle((lx, ly, lx + 1, ly + 1), fill=WD_HI if (lx + ly) % 2 == 0 else WD_LT)
    if stage >= 4:
        for vx, vy in [(13, 76), (14, 72), (12, 68), (14, 64), (13, 59), (15, 55)]:
            d.point((vx, vy), fill=GRN_MD)
            d.point((vx + 1, vy - 1), fill=GRN_HI)
        for gx, gy in [(12, 78), (17, 79), (23, 79), (81, 78)]:
            d.ellipse((gx - 2, gy - 2, gx + 3, gy + 3), fill=GRN_MD, outline=INK)
            d.point((gx, gy - 1), fill=GRN_HI)
            d.point((gx + 1, gy), fill=FLW_PNK if gx % 2 == 0 else FLW_BLU)

    _clipped_tiled_roof(im, [(35, 25), (69, 23), (89, 50), (88, 54), (57, 55)], TH_SEAM, TH_DK, TH_MD, TH_LT, TH_HI, 0.06, 5, 4)
    d.polygon([(33, 24), (69, 22), (71, 25), (36, 27)], fill=TH_LT, outline=INK)
    d.line([(35, 24), (68, 23)], fill=TH_HI)
    barge = [(8, 52), (33, 24), (37, 24), (61, 52), (60, 55), (56, 55), (35, 30), (12, 55), (9, 55)]
    d.polygon(barge, fill=WD_MD, outline=INK)
    d.line([(10, 52), (35, 26), (59, 52)], fill=WD_HI)

    if stage >= 4:
        for puff_idx in range(3):
            t = ((frame + puff_idx * 3) % 8) / 8.0
            px = int(round(74 + math.sin(t * math.pi * 1.4 + puff_idx) * 2.0 + t * 2.5))
            py = int(round(17 - t * 13.0))
            rad = 1 if t < 0.25 else (2 if t < 0.7 else 1)
            cs = TSMK_DK if t < 0.35 else (TSMK_MD if t < 0.72 else TSMK_LT)
            for dy in range(-rad, rad + 1):
                for dx in range(-rad, rad + 1):
                    if abs(dx) + abs(dy) <= rad + (1 if rad == 2 else 0):
                        _blend_over(im, px + dx, py + dy, cs)
            if rad >= 2:
                _blend_over(im, px - 1, py - 1, TSMK_LT)
    return im


def draw_upgraded_portal_frame(frame: int = 0, variant: str = "expedition") -> Image.Image:
    """68x74 carved monolith portal (anchor [34, 70]) with 8-frame spiral vortex & themed landmarks."""
    W, H = 68, 74
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    phase = (frame % 8) / 8.0
    bob = [0, -1, -2, -1, 0, 1, 1, 0][frame % 8]
    cx, cy = 34, 41

    if variant == "monster":
        st_dk, st_md, st_lt, st_hi = (40, 26, 36, 255), (64, 40, 56, 255), (92, 58, 78, 255), (126, 82, 108, 255)
        v_deep, v_outer, v_mid, v_core, v_wht = (58, 12, 34, 255), (128, 20, 56, 255), (218, 42, 86, 255), (255, 162, 194, 255), (255, 238, 246, 255)
        rune, rune_hi, trim = (255, 72, 108, 255), (255, 224, 232, 255), (118, 32, 52, 255)
    elif variant == "return":
        st_dk, st_md, st_lt, st_hi = (74, 80, 86, 255), (108, 114, 118, 255), (144, 148, 148, 255), (182, 184, 178, 255)
        v_deep, v_outer, v_mid, v_core, v_wht = (20, 62, 48, 255), (36, 118, 78, 255), (96, 212, 134, 255), (242, 246, 168, 255), (255, 254, 226, 255)
        rune, rune_hi, trim = (250, 206, 92, 255), (255, 248, 206, 255), GLD_MD
    else:
        st_dk, st_md, st_lt, st_hi = (70, 76, 92, 255), (104, 112, 132, 255), (142, 152, 172, 255), (186, 196, 212, 255)
        v_deep, v_outer, v_mid, v_core, v_wht = (18, 48, 92, 255), (26, 118, 168, 255), (64, 218, 252, 255), (204, 250, 255, 255), (252, 255, 255, 255)
        rune, rune_hi, trim = (92, 228, 255, 255), (232, 252, 255, 255), GLD_MD

    d.polygon([(3, 71), (8, 64), (60, 64), (65, 71)], fill=st_dk, outline=INK)
    d.polygon([(8, 65), (12, 60), (56, 60), (60, 65)], fill=st_md, outline=INK)
    d.line([(13, 61), (55, 61)], fill=st_hi)
    for sx in [18, 34, 50]:
        d.line([(sx, 65), (sx, 70)], fill=INK_SOFT)
    if variant == "monster":
        c_col = rune_hi if frame % 4 in (1, 2) else rune
        d.line([(16, 67), (22, 69), (26, 68)], fill=c_col)
        d.line([(44, 68), (50, 66), (54, 69)], fill=c_col)
    else:
        d.line([(21, 63), (47, 63)], fill=rune if frame % 2 == 0 else trim)

    rx_max, ry_max = 17.5, 22.5
    for y in range(18, 64):
        for x in range(16, 52):
            nx = (x - cx) / rx_max
            ny = (y - cy) / ry_max
            dist = math.hypot(nx, ny)
            if dist > 1.0:
                continue
            ang = math.atan2(ny, nx)
            spin = phase * math.tau * (-1.0 if variant == "monster" else 1.0)
            arm = math.sin(ang * 3.0 + dist * 5.2 + spin)
            if dist > 0.88:
                c = v_deep
            elif dist > 0.62:
                c = v_mid if arm > 0.35 else v_outer
            elif dist > 0.34:
                c = v_core if arm > 0.25 else v_mid
            else:
                c = v_wht if (dist < 0.18 or arm > 0.15) else v_core
            im.putpixel((x, y), c)
    d.ellipse((16, 18, 52, 64), outline=INK)

    if variant == "monster":
        a_off = (frame % 4) * 3
        d.line([(21, 30 + a_off), (28, 35 + a_off), (25, 42 + a_off), (33, 47)], fill=v_wht if frame % 2 == 0 else rune)
        d.line([(46, 46 - a_off), (40, 40 - a_off), (43, 33 - a_off)], fill=rune_hi if frame % 2 == 1 else v_mid)
    else:
        for s_i in range(4):
            a = phase * math.tau + s_i * (math.tau / 4.0)
            im.putpixel((int(round(cx + math.cos(a) * 10.0)), int(round(cy + math.sin(a) * 14.0))), v_wht)

    d.polygon([(9, 63), (11, 20), (20, 20), (19, 63)], fill=st_md, outline=INK)
    d.polygon([(48, 20), (57, 20), (59, 63), (49, 63)], fill=st_md, outline=INK)
    d.line([(12, 21), (10, 62)], fill=st_hi)
    d.line([(49, 21), (50, 62)], fill=st_lt)
    d.line([(56, 21), (58, 62)], fill=st_dk)
    for y in (28, 37, 46, 55):
        d.line([(11, y), (19, y)], fill=INK_SOFT)
        d.line([(49, y), (57, y)], fill=INK_SOFT)

    active_rune_idx = frame % 4
    for r_i, ry in enumerate((50, 41, 32, 23)):
        lit = (r_i == active_rune_idx) or (r_i == (active_rune_idx - 1) % 4)
        rc = rune_hi if (r_i == active_rune_idx) else (rune if lit else st_dk)
        _rect(d, 13, ry, 16, ry + 3, rc, INK)
        _rect(d, 52, ry, 55, ry + 3, rc, INK)
        if r_i == active_rune_idx:
            _blend_over(im, 14, ry - 1, (rune[0], rune[1], rune[2], 120))
            _blend_over(im, 53, ry - 1, (rune[0], rune[1], rune[2], 120))

    d.polygon([(8, 24), (16, 11), (34, 7), (52, 11), (60, 24), (50, 26), (44, 17), (24, 17), (18, 26)], fill=st_lt, outline=INK)
    d.line([(17, 12), (34, 8), (51, 12)], fill=st_hi)

    if variant == "expedition":
        _rect(d, 28, 12, 40, 17, trim, INK)
        d.line([(29, 13), (39, 13)], fill=GLD_HI)
        ky = 6 + bob
        d.polygon([(34, ky - 5), (38, ky), (34, ky + 5), (30, ky)], fill=v_mid, outline=INK)
        d.polygon([(34, ky - 3), (36, ky), (34, ky + 3), (32, ky)], fill=v_core)
        d.point((33, ky - 1), fill=v_wht)
        for m_i in range(2):
            ma = phase * math.tau + m_i * math.pi
            mx = int(round(cx + math.cos(ma) * 26.0))
            my = int(round(32 + math.sin(ma * 2.0) * 8.0))
            _blend_over(im, mx, my, v_wht)
            _blend_over(im, mx - 1, my, (64, 218, 252, 140))
    elif variant == "return":
        for ix, iy in [(15, 16), (18, 13), (22, 11), (46, 11), (50, 14), (54, 19), (12, 26), (13, 31), (56, 28)]:
            d.rectangle((ix, iy, ix + 2, iy + 2), fill=GRN_MD, outline=INK)
            d.point((ix + 1, iy), fill=GRN_HI)
        for fx, fy in [(19, 13), (49, 13), (13, 28)]:
            d.point((fx, fy), fill=FLW_GLD)
        d.polygon([(30, 5), (38, 5), (37, 15), (31, 15)], fill=GLD_MD, outline=INK)
        _rect(d, 32, 7, 36, 12, v_core if frame % 2 == 0 else GLD_LT)
        d.point((34, 9), fill=v_wht)
        fh = [4, 5, 6, 5, 4, 5, 6, 5][frame % 8]
        for bx in [7, 61]:
            d.polygon([(bx - 3, 63), (bx - 4, 58), (bx + 4, 58), (bx + 3, 63)], fill=IR_DK, outline=INK)
            d.polygon([(bx - 2, 58), (bx, 58 - fh), (bx + 2, 58)], fill=F_ORG)
            d.polygon([(bx - 1, 58), (bx, 58 - max(2, fh - 2)), (bx + 1, 58)], fill=F_GLD)
            d.point((bx, 57), fill=F_WHT)
    elif variant == "monster":
        d.polygon([(11, 16), (4, 3), (8, 2), (17, 11)], fill=st_md, outline=INK)
        d.line([(6, 4), (13, 11)], fill=st_hi)
        d.polygon([(57, 16), (64, 3), (60, 2), (51, 11)], fill=st_md, outline=INK)
        d.line([(62, 4), (55, 11)], fill=st_hi)
        d.polygon([(22, 10), (20, 4), (26, 8)], fill=st_lt, outline=INK)
        d.polygon([(46, 10), (48, 4), (42, 8)], fill=st_lt, outline=INK)
        d.polygon([(29, 4), (39, 4), (38, 16), (30, 16)], fill=trim, outline=INK)
        d.ellipse((31, 6, 37, 13), fill=rune if frame % 2 == 0 else v_mid, outline=INK)
        d.line([(34, 7), (34, 12)], fill=v_wht if frame % 4 in (1, 2) else INK)
        for cy_c in [57, 59]:
            d.line([(8, cy_c), (20, cy_c + 1)], fill=IR_MD)
            d.line([(48, cy_c + 1), (60, cy_c)], fill=IR_MD)
            d.point((12, cy_c), fill=IR_HI)
            d.point((55, cy_c), fill=IR_HI)
        for e_i in range(3):
            et = ((frame + e_i * 3) % 8) / 8.0
            ex = int(round(20 + e_i * 14 + math.sin(et * math.tau + e_i) * 3.0))
            ey = int(round(24 - et * 18.0))
            _blend_over(im, ex, ey, v_wht if et < 0.25 else (rune_hi if et < 0.55 else rune))
    return im
