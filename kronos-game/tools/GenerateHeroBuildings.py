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
