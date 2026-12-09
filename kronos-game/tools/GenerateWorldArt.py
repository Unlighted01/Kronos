"""Production pixel-art generator for Kronos RPG world props, 5-stage upgraded Cottage,
6-frame 3/4 Blacksmith Smithy, Camp station props, and 5-band GPU parallax/ground atlas.
All colors harmonize with the 100x100 human RPG character sheets (Soldier, Orc, Demon, Blood Monster)."""
from __future__ import annotations

import math
from pathlib import Path
from PIL import Image, ImageDraw
from GenerateHeroBuildings import (
    draw_enhanced_blacksmith_frame,
    draw_redesigned_tavern_frame,
    draw_enhanced_town_hall_frame,
    draw_enhanced_barracks_frame,
    draw_enhanced_medical_camp_frame,
    draw_enhanced_cottage,
    draw_upgraded_portal_frame,
)

INK = "#383039"
DEEP = "#1f1a1a"

WOOD_DK = "#533f39"
WOOD_MD = "#795342"
WOOD_LT = "#b78458"
WOOD_HI = "#d0a276"

PLASTER_LT = "#e4c198"
PLASTER_SD = "#b18d74"

STONE_DK = "#505662"
STONE_MD = "#6c727c"
STONE_LT = "#969b92"
STONE_WM = "#95827b"
STONE_HI = "#c4aa90"

CHIM_BASE = "#92807c"
CHIM_LT = "#c2aaa0"
CHIM_MD = "#b49c8f"
CHIM_CAP = "#897878"
CHIM_HI = "#d0b8a2"

SLATE_BASE = "#405558"
SLATE_SHD = "#465f60"
SLATES = ["#647977", "#70837c", "#596f70", "#80918a", "#657e7a"]
RIDGE = "#71847b"
RIDGE_HI = "#a6aa83"
MOSS = "#8f9b68"

STEEL_DK = "#425c6b"
STEEL_MD = "#607581"
STEEL_LT = "#9badb7"
STEEL_HI = "#c5d0d5"

FIRE_DEEP = "#6e1d18"
FIRE_RED = "#b83a2d"
FIRE_ORG = "#e87a35"
FIRE_GLD = "#ffc95c"
FIRE_WHT = "#fff3c4"

ROYAL_DK = "#243b5e"
ROYAL_MD = "#375c8d"
ROYAL_LT = "#5886ba"
GOLD_DK = "#9e6b27"
GOLD_MD = "#d49c3d"
GOLD_HI = "#ffe07d"

CRIM_DK = "#6b2327"
CRIM_MD = "#a83333"
CRIM_LT = "#d9564c"

CANVAS_DK = "#9c8d77"
CANVAS_SD = "#bfa98d"
CANVAS_MD = "#dfd0b4"
CANVAS_LT = "#f2e7cf"
CANVAS_HI = "#fff7e6"
HERB_DK = "#3f6342"
HERB_MD = "#628c54"
HERB_LT = "#92b86a"
POTION_G = "#4fc77d"
POTION_R = "#e05353"


def draw_cottage_finished(frame: int = 0) -> Image.Image:
    """94x76 upgraded 3/4 woodland cottage."""
    im = Image.new("RGBA", (94, 76), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def poly(pts, fill, outline=None):
        d.polygon(pts, fill=fill, outline=outline)

    def rect(box, fill, outline=None):
        d.rectangle(box, fill=fill, outline=outline)

    def line(pts, fill, width=1):
        d.line(pts, fill=fill, width=width)

    # Gentle chimney smoke
    for puff in range(2):
        p = ((frame * 0.4) + puff * 8.0) % 16.0
        if p < 13.0:
            sx = 62 + int(round(p * 0.4 + math.sin(p * 0.5) * 1.1))
            sy = 9 - int(round(p * 0.55))
            if sy >= 2:
                r = 2 if p < 8 else 1
                col = "#a8b4b8" if p < 6 else "#7b8890"
                d.ellipse((sx - r, sy - r, sx + r, sy + r), fill=col)

    # Chimney behind ridge
    poly([(56, 26), (56, 10), (59, 8), (67, 9), (67, 25)], CHIM_BASE, INK)
    rect((57, 12, 60, 14), CHIM_LT)
    rect((62, 15, 66, 17), CHIM_MD)
    rect((57, 18, 61, 20), CHIM_LT)
    rect((62, 21, 65, 23), CHIM_MD)
    poly([(54, 8), (58, 6), (68, 7), (68, 11), (63, 12), (54, 11)], CHIM_CAP, INK)
    line([(56, 8), (60, 7), (66, 8)], CHIM_HI)

    # 3/4 body (grounded right plinth so far-right corner sits firmly inside grass strip)
    poly([(12, 40), (53, 34), (82, 37), (82, 68), (53, 71), (12, 68)], INK)
    poly([(14, 40), (52, 36), (52, 66), (14, 64)], PLASTER_LT)
    poly([(54, 38), (80, 36), (80, 64), (54, 66)], PLASTER_SD)
    line([(15, 46), (51, 49)], "#d4ae87")
    line([(54, 40), (79, 38)], "#97745e", width=2)

    # Stone foundation blocks
    for fx, fy, fw in [(14, 65, 8), (23, 66, 8), (32, 66, 9), (42, 67, 9), (55, 66, 7), (63, 65, 8), (72, 65, 8)]:
        rect((fx, fy, fx + fw - 1, fy + 2), STONE_WM)
        line([(fx + 1, fy), (fx + fw - 2, fy)], STONE_HI)
        line([(fx, fy + 2), (fx + fw - 1, fy + 2)], STONE_DK)

    # Front gable plaster & half-timbering
    poly([(12, 41), (33, 15), (55, 41), (53, 49), (13, 46)], PLASTER_LT)
    line([(15, 42), (33, 20), (52, 42)], "#cfa881", width=2)
    for px_p, py_t, py_b in [(14, 41, 65), (50, 42, 68), (78, 39, 63)]:
        rect((px_p, py_t, px_p + 2, py_b), WOOD_MD)
        line([(px_p, py_t + 1), (px_p, py_b - 1)], WOOD_LT)
    line([(14, 45), (51, 48)], WOOD_MD)
    line([(14, 46), (51, 49)], WOOD_DK)
    line([(34, 19), (34, 44)], WOOD_MD)
    line([(35, 21), (35, 44)], WOOD_LT)
    line([(25, 31), (42, 32)], WOOD_MD)
    line([(20, 39), (30, 45)], WOOD_MD)
    line([(47, 40), (39, 46)], WOOD_MD)
    # Attic round vent
    d.ellipse((31, 24, 37, 29), fill=WOOD_DK, outline=INK)
    d.ellipse((32, 25, 36, 28), fill="#52464c")
    d.point((34, 26), fill="#ffd480")

    # Arched oak door
    poly([(31, 67), (31, 52), (34, 48), (41, 48), (44, 51), (44, 67)], INK)
    poly([(33, 66), (33, 53), (35, 50), (40, 50), (42, 52), (42, 66)], "#986044")
    line([(35, 51), (35, 66)], WOOD_LT)
    line([(37, 51), (37, 66)], WOOD_DK)
    line([(40, 51), (40, 66)], WOOD_DK)
    rect((33, 55, 37, 56), STEEL_DK)
    d.point((34, 55), fill=STEEL_LT)
    rect((33, 62, 37, 63), STEEL_DK)
    d.point((34, 62), fill=STEEL_LT)
    d.point((41, 58), fill=FIRE_GLD)
    poly([(29, 67), (44, 67), (46, 69), (30, 69)], STONE_HI, INK)

    # Warm windows + flowerbox
    def window(x: int, y: int, with_flowers: bool) -> None:
        rect((x, y, x + 8, y + 10), INK)
        rect((x + 1, y + 1, x + 7, y + 8), "#c98b54")
        rect((x + 1, y + 4, x + 7, y + 8), "#ffd47e")
        rect((x + 2, y + 5, x + 3, y + 7), FIRE_WHT)
        line([(x + 4, y + 1), (x + 4, y + 8)], WOOD_MD)
        line([(x + 1, y + 4), (x + 7, y + 4)], WOOD_MD)
        rect((x - 1, y + 10, x + 9, y + 11), WOOD_MD)
        line([(x - 1, y + 10), (x + 8, y + 10)], WOOD_HI)
        if with_flowers:
            rect((x, y + 11, x + 8, y + 13), WOOD_DK, INK)
            for fx, col in [(x + 1, "#647e4c"), (x + 3, "#95a35c"), (x + 5, "#647e4c"), (x + 7, "#95a35c")]:
                d.point((fx, y + 10), fill=col)
            d.point((x + 2, y + 9), fill="#e87a35")
            d.point((x + 6, y + 9), fill="#ffd282")

    window(18, 49, True)
    window(60, 45, False)

    # Stacked firewood under right shadow bay
    rect((60, 59, 75, 64), WOOD_DK, INK)
    for row_i, ly in enumerate((62, 60)):
        for lx in range(62 + row_i, 74 - row_i, 3):
            rect((lx, ly, lx + 1, ly + 1), WOOD_HI)
            d.point((lx + 1, ly + 1), fill=WOOD_MD)

    # Sloped 3/4 mossy slate roof
    poly([(31, 17), (63, 14), (86, 36), (86, 39), (55, 45)], SLATE_BASE, INK)
    for row in range(5):
        for col in range(5):
            u = col * 6
            v = row * 4
            sx = 34 + u + v
            sy = 18 + v - (u // 10)
            col_s = SLATES[(row * 3 + col * 2 + row * col) % len(SLATES)]
            poly([(sx, sy), (sx + 5, sy - 1), (sx + 8, sy + 2), (sx + 3, sy + 3)], col_s)
            line([(sx + 3, sy + 3), (sx + 7, sy + 2)], SLATE_SHD)
    poly([(29, 16), (62, 12), (66, 14), (34, 19)], RIDGE, INK)
    line([(32, 16), (62, 13)], RIDGE_HI)
    poly([(7, 42), (29, 15), (33, 14), (58, 42), (57, 46), (54, 46), (31, 21), (11, 46), (7, 46)], WOOD_MD, INK)
    line([(9, 42), (30, 17), (32, 17), (55, 42)], WOOD_HI)
    line([(58, 43), (84, 38)], "#ad956d")
    for rx in range(59, 83, 5):
        ry = 44 - (rx - 59) // 5
        d.rectangle((rx, ry, rx + 1, ry + 1), WOOD_DK)
    for mx, my in [(50, 24), (53, 23), (57, 22), (69, 32), (72, 31)]:
        line([(mx, my), (mx + 2, my)], MOSS)

    # Hanging porch lantern
    line([(47, 48), (47, 51), (45, 51)], INK)
    poly([(45, 51), (48, 51), (49, 53), (48, 57), (45, 57), (44, 53)], INK)
    rect((46, 53, 47, 55), FIRE_GLD)
    d.point((46, 54), fill=FIRE_WHT)
    return im


def build_cottage_stages() -> list[Image.Image]:
    """Build 5 construction stages (stakes -> footing -> timber frame -> plaster walls -> finished)."""
    finished = draw_cottage_finished(0)
    site = Image.new("RGBA", finished.size, (0, 0, 0, 0))
    pen = ImageDraw.Draw(site)
    # Stage 0: survey stakes
    for x, y in [(13, 67), (53, 70), (80, 65)]:
        pen.line((x, y - 5, x, y), "#b99b70", 2)
        pen.point((x, y - 5), fill=WOOD_HI)
    stages = [site.copy()]

    # Stage 1: stone footing
    pen.polygon([(12, 63), (41, 59), (81, 61), (81, 66), (53, 71), (12, 68)], fill=STONE_WM, outline=INK)
    for x in range(16, 77, 8):
        y = 66 if x < 52 else 65
        pen.line((x, y - 2, x + 1, y + 1), "#5c5353")
    stages.append(site.copy())

    # Stage 2: timber framing
    def beam(start, end):
        pen.line([start, end], fill=WOOD_DK, width=3)
        pen.line([start, end], fill=WOOD_HI, width=1)

    for x, y, h in [(14, 66, 41), (52, 68, 43), (79, 64, 38), (40, 60, 36)]:
        beam((x, y), (x, h))
    for a, b in [
        ((14, 41), (52, 43)), ((52, 43), (79, 38)),
        ((14, 64), (50, 44)), ((53, 65), (78, 39)),
        ((14, 41), (33, 18)), ((33, 18), (54, 43)),
        ((33, 18), (62, 14)), ((62, 14), (80, 38)),
    ]:
        beam(a, b)
    stages.append(site.copy())

    # Stage 3: plaster walls & firewood under exposed rafters
    mask = Image.new("L", site.size, 0)
    ImageDraw.Draw(mask).polygon([(13, 44), (51, 48), (82, 40), (82, 71), (12, 71)], fill=255)
    site.paste(finished, (0, 0), mask)
    stages.append(site.copy())

    # Stage 4: finished cottage
    stages.append(finished)
    return stages


def draw_smithy_site() -> Image.Image:
    """92x74 unbuilt stone hearth pad & survey stakes before Smithy is constructed."""
    im = Image.new("RGBA", (92, 74), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(14, 61), (48, 58), (78, 60), (78, 65), (52, 69), (14, 66)], fill=STONE_WM, outline=INK)
    for fx in range(18, 72, 10):
        d.line([(fx, 62), (fx + 4, 62)], fill=STONE_HI)
    for sx, sy in [(14, 65), (52, 68), (78, 63)]:
        d.line([(sx, sy - 6), (sx, sy)], fill=WOOD_LT, width=2)
    # Small stack of raw stone bricks waiting for construction
    d.rectangle((24, 54, 38, 60), fill=STONE_MD, outline=INK)
    d.line([(25, 55), (37, 55)], fill=STONE_HI)
    d.line([(25, 58), (37, 58)], fill=STONE_DK)
    return im


def draw_smithy_frame(frame: int) -> Image.Image:
    """92x74 animated 3/4 Blacksmith Smithy (6-frame seamless hearth/bellows/smoke loop)."""
    im = Image.new("RGBA", (92, 74), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    hearth_boost = 0.75 if frame in (3, 4) else (0.35 if frame in (2, 5) else 0.1)

    def poly(pts, fill, outline=None):
        d.polygon(pts, fill=fill, outline=outline)

    def rect(box, fill, outline=None):
        d.rectangle(box, fill=fill, outline=outline)

    def line(pts, fill, width=1):
        d.line(pts, fill=fill, width=width)

    # Rising chimney smoke (6-frame loop)
    for puff in range(2):
        p = ((frame * 2.5) + puff * 7.5) % 15.0
        sx = 62 + int(round(p * 0.42 + math.sin(p * 0.5) * 1.2))
        sy = 11 - int(round(p * 0.62))
        if sy >= 2:
            r = 2 if p < 5 else (3 if p < 10 else 2)
            c_body = "#9aa4aa" if p < 6 else ("#7c878e" if p < 11 else "#5d6870")
            d.ellipse((sx - r, sy - r, sx + r, sy + r), fill=c_body)
            if p < 9:
                d.point((sx - 1, sy - 1), fill="#c5d0d5")

    # Chimney stack
    poly([(56, 26), (56, 11), (59, 9), (67, 10), (67, 25)], CHIM_BASE, INK)
    rect((57, 13, 60, 15), CHIM_LT)
    rect((62, 16, 66, 18), CHIM_MD)
    rect((57, 19, 61, 21), CHIM_LT)
    rect((62, 22, 65, 24), CHIM_MD)
    line([(56, 16), (67, 16)], STEEL_DK)
    line([(57, 15), (65, 15)], STEEL_LT)
    poly([(54, 9), (58, 7), (68, 8), (68, 12), (63, 13), (54, 12)], CHIM_CAP, INK)
    line([(56, 9), (60, 8), (66, 9)], CHIM_HI)

    # 3/4 body silhouette (grounded right footing)
    poly([(12, 39), (52, 34), (82, 37), (82, 67), (52, 70), (12, 67)], INK)
    poly([(14, 39), (51, 35), (51, 65), (14, 63)], STONE_MD)
    poly([(53, 37), (80, 35), (80, 63), (53, 65)], "#594842")

    blocks = [
        (15, 40, 10, 5, STONE_LT), (26, 39, 12, 5, STONE_LT), (39, 38, 11, 5, STONE_WM),
        (15, 46, 7, 5, STONE_LT), (43, 44, 7, 6, STONE_WM),
        (15, 52, 7, 5, STONE_WM), (43, 51, 7, 6, STONE_MD),
        (15, 58, 7, 5, STONE_LT), (43, 58, 7, 5, STONE_WM),
    ]
    for bx, by, bw, bh, col in blocks:
        rect((bx, by, bx + bw - 1, by + bh - 1), col)
        line([(bx, by), (bx + bw - 2, by)], STONE_HI if bx < 36 else STONE_LT)
        line([(bx, by + bh - 1), (bx + bw - 1, by + bh - 1)], STONE_DK)
        line([(bx + bw - 1, by + 1), (bx + bw - 1, by + bh - 1)], STONE_DK)

    for fx, fy, fw in [(14, 64, 8), (23, 65, 8), (32, 65, 9), (42, 66, 9), (54, 65, 8), (63, 64, 8), (72, 64, 8)]:
        rect((fx, fy, fx + fw - 1, fy + 2), STONE_WM)
        line([(fx + 1, fy), (fx + fw - 2, fy)], STONE_HI)

    # Recessed right workshop bay: tongs, horseshoe & coal bin
    rect((55, 40, 77, 60), "#463834")
    line([(56, 40), (77, 38)], WOOD_DK)
    line([(60, 44), (60, 51)], STEEL_LT)
    line([(62, 44), (62, 51)], STEEL_MD)
    rect((59, 43, 63, 44), STEEL_HI)
    d.arc((67, 43, 73, 49), 330, 210, fill=STEEL_LT)
    poly([(56, 54), (76, 52), (76, 61), (56, 63)], WOOD_MD, INK)
    line([(57, 55), (75, 53)], WOOD_LT)
    line([(57, 59), (75, 57)], WOOD_DK)
    poly([(58, 54), (62, 51), (69, 51), (74, 52)], DEEP, INK)
    for cx, cy in [(60, 53), (64, 52), (68, 52), (71, 53)]:
        d.point((cx, cy), fill=STONE_DK)
    d.point((65, 53), fill=FIRE_RED)

    # Arched stone hearth & animated flames
    poly([(22, 63), (22, 49), (26, 45), (38, 45), (42, 49), (42, 63)], DEEP, INK)
    rim = FIRE_ORG if hearth_boost > 0.4 else "#8f4a34"
    line([(23, 49), (26, 46), (38, 46), (41, 49)], rim)
    line([(23, 50), (23, 62)], "#7a3b2a")
    line([(41, 50), (41, 62)], "#612f24")

    poly([(24, 62), (25, 58), (39, 58), (40, 62)], FIRE_DEEP)
    rect((25, 59, 39, 61), FIRE_RED)
    for cx in range(26, 39, 3):
        col = FIRE_WHT if (hearth_boost > 0.6 and cx % 2 == 0) else (FIRE_GLD if (cx + frame) % 2 == 0 else FIRE_ORG)
        rect((cx, 59, cx + 1, 60), col)

    base_h = [(5, 8, 5), (6, 7, 6), (5, 9, 5), (6, 9, 5), (5, 8, 6), (5, 7, 5)][frame % 6]
    boost_px = 2 if hearth_boost > 0.5 else 0
    for fx, fh in zip((27, 32, 37), base_h):
        h = fh + boost_px
        poly([(fx - 2, 59), (fx, 59 - h), (fx + 2, 59)], FIRE_ORG)
        poly([(fx - 1, 59), (fx, 59 - max(2, h - 2)), (fx + 1, 59)], FIRE_GLD)
        d.point((fx, 58), fill=FIRE_WHT)

    line([(25, 64), (39, 65)], FIRE_GLD if hearth_boost > 0.5 else FIRE_ORG)

    # Front gable plaster & timber framing
    poly([(12, 40), (32, 15), (53, 40), (51, 47), (13, 44)], PLASTER_LT)
    line([(14, 41), (32, 19), (51, 41)], PLASTER_SD, width=2)
    for px_post, py_top, py_bot in [(13, 40, 64), (50, 41, 67), (78, 38, 62)]:
        rect((px_post, py_top, px_post + 2, py_bot), WOOD_MD)
        line([(px_post, py_top + 1), (px_post, py_bot - 1)], WOOD_LT)
    line([(13, 43), (51, 46)], WOOD_MD)
    line([(13, 44), (51, 47)], WOOD_DK)
    line([(32, 19), (32, 43)], WOOD_MD)
    line([(33, 21), (33, 43)], WOOD_LT)
    line([(20, 38), (29, 43)], WOOD_MD)
    line([(45, 39), (38, 44)], WOOD_MD)

    # Side pumping leather bellows
    squeeze = 2 if frame in (3, 4) else (1 if frame in (2, 5) else 0)
    poly([(5, 51 + squeeze), (14, 54), (14, 60), (5, 61)], WOOD_MD, INK)
    line([(6, 52 + squeeze), (13, 55)], WOOD_LT)
    line([(8, 54 + squeeze), (8, 59)], DEEP)
    line([(11, 55 + squeeze), (11, 59)], DEEP)
    rect((13, 56, 17, 58), STEEL_MD, INK)
    line([(14, 57), (16, 57)], STEEL_HI)

    # Sloped 3/4 mossy slate roof
    poly([(30, 16), (62, 13), (86, 35), (86, 38), (55, 44)], SLATE_BASE, INK)
    for row in range(5):
        for col in range(5):
            u = col * 6
            v = row * 4
            sx = 33 + u + v
            sy = 17 + v - (u // 10)
            col_s = SLATES[(row * 3 + col * 2 + row * col) % len(SLATES)]
            poly([(sx, sy), (sx + 5, sy - 1), (sx + 8, sy + 2), (sx + 3, sy + 3)], col_s)
            line([(sx + 3, sy + 3), (sx + 7, sy + 2)], SLATE_SHD)
    poly([(28, 15), (61, 11), (65, 13), (33, 18)], RIDGE, INK)
    line([(31, 15), (61, 12)], RIDGE_HI)
    poly([(7, 41), (28, 14), (32, 13), (57, 41), (56, 45), (53, 45), (30, 20), (11, 45), (7, 45)], WOOD_MD, INK)
    line([(9, 41), (29, 16), (31, 16), (54, 41)], WOOD_HI)
    line([(57, 42), (84, 37)], "#ad956d")
    for mx, my in [(49, 23), (52, 22), (55, 22), (66, 31), (69, 30)]:
        line([(mx, my), (mx + 2, my)], MOSS)
    rect((45, 47, 49, 52), WOOD_DK, INK)
    d.arc((46, 48, 48, 51), 330, 210, fill=FIRE_GLD)
    return im


def draw_oak(sway: int = 0) -> Image.Image:
    """76x78 scalloped 4-tone oak with gnarled roots & subtle upper-crown sway."""
    im = Image.new("RGBA", (76, 78), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def poly(pts, fill, outline=None):
        d.polygon(pts, fill=fill, outline=outline)

    def line(pts, fill, width=1):
        d.line(pts, fill=fill, width=width)

    poly([
        (29, 44), (35, 48), (43, 41), (50, 39), (48, 45), (41, 52), (40, 61),
        (42, 68), (49, 73), (43, 74), (39, 71), (36, 75), (32, 75), (33, 70),
        (27, 74), (21, 73), (29, 67), (31, 58), (29, 52), (22, 48), (21, 44)
    ], "#845740", INK)
    poly([(32, 50), (35, 52), (34, 62), (32, 68), (27, 71), (31, 63)], "#bd8858")
    line([(33, 52), (33, 62)], "#d6a979")
    line([(38, 54), (37, 64), (39, 69)], "#583d35")
    line([(36, 61), (36, 68)], "#583d35")
    d.rectangle((30, 66, 32, 67), "#647e4c")

    deep, shd, mid, lit, sun = "#2f473c", "#3f5b46", "#65824d", "#98a95d", "#c2cc78"

    def cluster(cx: int, cy: int, w: int, h: int, sunlit: bool) -> None:
        ox = cx + (sway if cy < 26 else 0)
        contour = [
            (0, 7), (1, 5), (3, 5), (3, 3), (5, 2), (7, 2), (8, 0), (11, 0),
            (13, 2), (16, 2), (17, 4), (19, 5), (19, 8), (17, 9), (16, 11),
            (13, 11), (11, 12), (8, 11), (6, 12), (3, 10), (1, 10)
        ]
        def pts(coords):
            return [(ox + round(a * w / 19), cy + round(b * h / 12)) for a, b in coords]
        poly(pts(contour), deep if not sunlit else shd, INK)
        poly(pts([
            (1, 6), (3, 5), (4, 3), (6, 3), (8, 1), (11, 1), (13, 3), (15, 3),
            (16, 5), (18, 6), (16, 8), (13, 9), (10, 10), (7, 9), (5, 10), (2, 8)
        ]), shd if not sunlit else mid)
        poly(pts([
            (2, 5), (4, 4), (6, 4), (8, 2), (11, 2), (13, 4), (11, 5), (9, 6), (6, 5), (4, 7)
        ]), mid if not sunlit else lit)
        if sunlit:
            poly(pts([(4, 4), (7, 2), (10, 2), (11, 4), (8, 4), (6, 5)]), sun)
        d.rectangle((ox + w // 2, cy + h - 5, ox + w // 2 + 2, cy + h - 4), deep)
        d.rectangle((ox + w // 3, cy + h // 2 + 1, ox + w // 3 + 1, cy + h // 2 + 2), deep)

    cluster(10, 29, 29, 24, False)
    cluster(35, 28, 31, 24, False)
    cluster(3, 20, 31, 23, False)
    cluster(41, 18, 28, 24, False)
    cluster(16, 10, 35, 27, True)
    cluster(34, 11, 25, 21, False)
    cluster(10, 16, 28, 22, True)
    cluster(25, 3, 26, 21, True)
    cluster(22, 24, 32, 23, False)
    for lx, ly in [(19, 17), (28, 10), (35, 8), (14, 24), (24, 22), (47, 21), (31, 29), (38, 27)]:
        d.rectangle((lx + (sway if ly < 26 else 0), ly, lx + 1 + (sway if ly < 26 else 0), ly), sun)
    return im


def draw_stone_deposit(glint: bool = False) -> Image.Image:
    """50x34 craggy mossy granite boulders with embedded copper/gold ore & glint frame."""
    im = Image.new("RGBA", (50, 34), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def rock(x: int, y: int, w: int, h: int) -> None:
        def pts(p):
            return [(x + round(a * w / 12), y + round(b * h / 10)) for a, b in p]
        d.polygon(pts([(0, 7), (1, 4), (4, 1), (8, 0), (11, 3), (12, 7), (10, 10), (5, 10), (1, 9)]), STONE_DK, INK)
        d.polygon(pts([(1, 6), (2, 4), (5, 2), (8, 1), (10, 3), (7, 5), (4, 5), (3, 7)]), "#aeb1a8")
        d.polygon(pts([(4, 6), (7, 5), (10, 4), (11, 6), (9, 9), (5, 9), (2, 8)]), "#7c838a")
        d.line(pts([(2, 4), (5, 2), (8, 2)]), "#d6d4bc")
        d.line(pts([(4, 7), (7, 6), (9, 7)]), "#505662")

    rock(3, 12, 20, 17)
    rock(16, 4, 26, 25)
    rock(33, 19, 14, 11)
    rock(9, 23, 12, 8)
    for mx, my in [(19, 8), (21, 7), (23, 7), (8, 16), (10, 15)]:
        d.rectangle((mx, my, mx + 1, my), "#647e4c")
        d.point((mx, my - 1), fill="#95a35c")
    for idx, (ox, oy) in enumerate([(24, 14), (29, 11), (26, 19), (12, 20)]):
        d.polygon([(ox, oy), (ox + 2, oy - 1), (ox + 4, oy), (ox + 2, oy + 2)], "#b47844", INK)
        d.point((ox + 1, oy), fill=FIRE_GLD)
        if glint and idx in (0, 1):
            d.point((ox + 2, oy - 1), fill=FIRE_WHT)
    return im


def draw_mine_entrance(bright_lantern: bool = True) -> Image.Image:
    """90x62 bolted cliffside mine portal with pickaxe, iron rails, moss & lantern bounce."""
    im = Image.new("RGBA", (90, 62), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    def poly(pts, fill, outline=None):
        d.polygon(pts, fill=fill, outline=outline)

    def line(pts, fill, width=1):
        d.line(pts, fill=fill, width=width)

    poly([
        (3, 52), (6, 42), (11, 38), (14, 28), (20, 24), (23, 15), (32, 11),
        (39, 5), (50, 4), (58, 7), (64, 12), (72, 16), (75, 23), (80, 27),
        (81, 37), (86, 43), (87, 52), (72, 55), (52, 54), (36, 56), (16, 55)
    ], "#5f6672", INK)
    poly([(8, 43), (15, 30), (20, 28), (25, 17), (35, 13), (41, 7), (50, 6), (53, 9), (47, 15), (36, 18), (31, 25), (24, 28), (20, 36), (15, 39), (12, 46)], "#959b93")
    poly([(50, 9), (57, 11), (62, 15), (70, 18), (72, 24), (65, 23), (59, 17), (49, 16), (44, 19)], "#7f8986")
    poly([(70, 26), (76, 30), (77, 38), (82, 43), (83, 49), (74, 47), (69, 41)], "#727b7f")
    line([(26, 17), (35, 13), (41, 7), (49, 6)], "#c7c8b2")
    line([(11, 43), (17, 41), (19, 36)], STONE_DK)
    line([(74, 42), (69, 40), (67, 35)], STONE_DK)
    for mx, my, mw in [(35, 10, 6), (43, 8, 5), (54, 12, 5), (22, 22, 4), (66, 22, 4)]:
        d.rectangle((mx, my, mx + mw, my + 2), "#4b6948")
        line([(mx, my), (mx + mw - 1, my)], "#8fa05c")

    poly([(26, 52), (27, 31), (32, 25), (44, 22), (55, 24), (62, 29), (64, 52)], "#2a2b34", INK)
    poly([(34, 50), (34, 34), (39, 29), (50, 29), (56, 33), (57, 51)], "#191c23")
    line([(35, 34), (35, 50)], "#3b3233")
    line([(55, 34), (55, 50)], "#3b3233")
    line([(35, 34), (55, 34)], "#3b3233")

    for px_m in (25, 60):
        poly([(px_m, 27), (px_m + 6, 27), (px_m + 6, 52), (px_m, 53)], "#7c5742", INK)
        line([(px_m + 1, 29), (px_m + 1, 51)], WOOD_HI)
        line([(px_m + 4, 29), (px_m + 4, 51)], WOOD_DK)
    poly([(22, 26), (62, 23), (68, 24), (68, 29), (23, 32)], "#8e684b", INK)
    line([(24, 27), (62, 24), (66, 25)], WOOD_HI)
    for bx, by in [(27, 29), (62, 26)]:
        d.rectangle((bx, by, bx + 2, by + 2), STEEL_DK)
        d.point((bx, by), fill=STEEL_HI)

    for ry in (45, 48, 51, 54):
        spread = (ry - 42) // 2
        line([(40 - spread, ry), (50 + spread, ry)], WOOD_MD, width=2)
        line([(40 - spread, ry), (50 + spread, ry)], WOOD_LT, width=1)
    line([(41, 43), (34, 57)], STEEL_DK, width=2)
    line([(41, 43), (35, 57)], STEEL_HI, width=1)
    line([(49, 43), (57, 57)], STEEL_DK, width=2)
    line([(49, 43), (56, 57)], STEEL_HI, width=1)

    line([(15, 51), (22, 41)], WOOD_LT, width=2)
    line([(19, 39), (25, 43)], STEEL_LT, width=2)
    d.point((24, 42), fill=STEEL_HI)

    line([(66, 28), (69, 28), (69, 33)], INK)
    d.rectangle((67, 33, 72, 39), fill=INK)
    d.rectangle((68, 34, 71, 38), fill=FIRE_GLD)
    d.rectangle((69, 35, 70, 37), fill=FIRE_WHT if bright_lantern else FIRE_ORG)
    line([(65, 33), (65, 41)], FIRE_GLD if bright_lantern else FIRE_ORG)
    return im


def draw_anvil(impact_flash: bool = False) -> Image.Image:
    im = Image.new("RGBA", (28, 24), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(7, 22), (8, 13), (20, 13), (21, 22)], fill=WOOD_MD, outline=INK)
    d.line([(9, 14), (9, 21)], fill=WOOD_LT)
    d.line([(11, 14), (11, 21)], fill=WOOD_HI)
    d.line([(14, 14), (14, 21)], fill=WOOD_DK)
    d.line([(17, 14), (17, 21)], fill=WOOD_DK)
    d.rectangle((7, 17, 20, 19), fill=STEEL_DK, outline=INK)
    d.line([(8, 18), (19, 18)], fill=STEEL_LT)
    d.point((10, 18), fill=STEEL_HI)
    d.point((17, 18), fill=STEEL_HI)

    d.polygon([(7, 13), (9, 10), (19, 10), (21, 13)], fill=STEEL_DK, outline=INK)
    d.line([(9, 12), (19, 12)], fill=STEEL_MD)
    d.rectangle((10, 8, 18, 10), fill=STEEL_DK)
    d.polygon([(5, 6), (20, 6), (25, 7), (21, 9), (18, 10), (9, 10), (6, 9), (5, 8)], fill=STEEL_MD, outline=INK)
    d.line([(6, 7), (20, 7)], fill=STEEL_HI)
    d.line([(21, 7), (23, 7)], fill=STEEL_LT)
    d.line([(8, 9), (18, 9)], fill=STEEL_DK)
    d.point((8, 7), fill=DEEP)

    if impact_flash:
        d.line([(8, 5), (19, 5)], fill=FIRE_WHT)
        d.line([(10, 4), (16, 4)], fill=FIRE_GLD)
    else:
        d.line([(9, 5), (18, 5)], fill=FIRE_ORG)
        d.line([(10, 5), (16, 5)], fill=FIRE_GLD)
        d.point((19, 5), fill=STEEL_LT)
    return im


def draw_quench_barrel(ripple: bool = False) -> Image.Image:
    im = Image.new("RGBA", (18, 20), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.polygon([(3, 6), (14, 6), (15, 18), (2, 18)], fill=WOOD_MD, outline=INK)
    d.line([(4, 7), (4, 17)], fill=WOOD_LT)
    d.line([(7, 7), (7, 17)], fill=WOOD_HI)
    d.line([(11, 7), (11, 17)], fill=WOOD_DK)
    for hy in (9, 15):
        d.line([(3, hy), (14, hy)], fill=STEEL_DK, width=2)
        d.line([(4, hy), (10, hy)], fill=STEEL_LT)
    d.ellipse((3, 3, 14, 7), fill="#3d6478", outline=INK)
    d.line([(5, 5), (11, 5)], fill="#79a6b8" if ripple else "#568399")
    if ripple:
        d.point((8, 4), fill="#c5e0ea")
    return im


def draw_weapon_rack() -> Image.Image:
    im = Image.new("RGBA", (30, 28), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((3, 5, 5, 26), fill=WOOD_MD, outline=INK)
    d.rectangle((24, 5, 26, 26), fill=WOOD_MD, outline=INK)
    d.line([(4, 6), (4, 25)], fill=WOOD_LT)
    d.line([(25, 6), (25, 25)], fill=WOOD_LT)
    d.rectangle((2, 8, 27, 10), fill=WOOD_MD, outline=INK)
    d.line([(3, 9), (26, 9)], fill=WOOD_HI)
    d.rectangle((2, 22, 27, 24), fill=WOOD_MD, outline=INK)
    d.line([(3, 23), (26, 23)], fill=WOOD_LT)
    d.rectangle((8, 2, 10, 16), fill=STEEL_LT, outline=INK)
    d.line([(9, 3), (9, 15)], fill=STEEL_HI)
    d.rectangle((6, 16, 12, 17), fill=FIRE_GLD)
    d.rectangle((8, 18, 10, 21), fill="#8c2c2c", outline=INK)
    d.line([(16, 6), (16, 21)], fill=WOOD_LT, width=2)
    d.polygon([(17, 7), (21, 6), (22, 11), (17, 11)], fill=STEEL_LT, outline=INK)
    d.line([(20, 7), (21, 10)], fill=STEEL_HI)
    d.ellipse((15, 13, 24, 22), fill=WOOD_MD, outline=INK)
    d.arc((16, 14, 23, 21), 0, 360, fill=STEEL_LT)
    d.rectangle((19, 17, 20, 18), fill=STEEL_HI)
    return im


def draw_campfire(frame: int) -> Image.Image:
    im = Image.new("RGBA", (30, 26), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.line([(15, 4), (15, 21)], fill=WOOD_DK, width=1)
    d.line([(5, 22), (15, 4)], fill=WOOD_DK, width=2)
    d.line([(6, 21), (15, 5)], fill=WOOD_LT, width=1)
    d.line([(25, 22), (15, 4)], fill=WOOD_DK, width=2)
    d.line([(24, 21), (15, 5)], fill=WOOD_MD, width=1)
    d.rectangle((14, 3, 16, 5), fill=WOOD_HI)
    d.line([(15, 6), (15, 11)], fill=STEEL_LT)
    d.ellipse((11, 10, 19, 17), fill=STEEL_DK, outline=INK)
    d.arc((12, 11, 18, 16), 200, 340, fill=STEEL_LT)
    d.line([(12, 10), (18, 10)], fill=STEEL_HI)
    sy = 8 - (frame % 4) * 2
    if sy >= 2:
        d.point((14 + (frame % 2), sy), fill="#c5d0d5")
    d.line([(8, 21), (22, 23)], fill=WOOD_MD, width=2)
    d.line([(9, 23), (21, 20)], fill=WOOD_LT, width=2)
    d.rectangle((12, 20, 18, 22), fill=FIRE_DEEP)
    top_x, top_y = [(15, 16), (14, 15), (15, 16), (16, 15)][frame % 4]
    d.polygon([(11, 21), (top_x, top_y), (19, 21)], fill=FIRE_RED)
    d.polygon([(12, 21), (top_x, top_y + 1), (18, 21)], fill=FIRE_ORG)
    d.polygon([(13, 21), (top_x, top_y + 3), (17, 21)], fill=FIRE_GLD)
    d.point((15, 20), fill=FIRE_WHT)
    d.point((13 + (frame % 3) * 2, 14 - frame), fill=FIRE_GLD if frame < 2 else FIRE_ORG)
    for sx, sy_r, sw in [(6, 22, 4), (10, 23, 5), (15, 23, 5), (20, 22, 4)]:
        d.rectangle((sx, sy_r, sx + sw - 1, sy_r + 2), fill=STONE_MD, outline=INK)
        d.line([(sx + 1, sy_r), (sx + sw - 2, sy_r)], fill=STONE_HI)
    return im


def draw_signpost() -> Image.Image:
    im = Image.new("RGBA", (18, 18), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((5, 2, 7, 17), fill=WOOD_MD, outline=INK)
    d.polygon([(1, 3), (13, 3), (16, 6), (13, 9), (1, 9)], fill=WOOD_LT, outline=INK)
    d.line([(3, 5), (12, 5)], fill=WOOD_HI)
    d.line([(3, 7), (10, 7)], fill=WOOD_DK)
    return im


def draw_fence_segment() -> Image.Image:
    im = Image.new("RGBA", (30, 12), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((0, 3, 29, 4), fill=WOOD_LT)
    d.rectangle((0, 7, 29, 8), fill=WOOD_MD)
    for px_f in (0, 27):
        d.rectangle((px_f, 1, px_f + 2, 11), fill=WOOD_MD, outline=INK)
        d.line([(px_f + 1, 2), (px_f + 1, 10)], fill=WOOD_HI)
    return im


def draw_building_site(w: int, h: int, accent: str) -> Image.Image:
    """Consistent unbuilt 3/4 construction site pad (stone footing + corner stakes + supply stack)."""
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    y_bot = h - 5
    d.polygon([
        (12, y_bot - 6), (w // 2, y_bot - 9), (w - 14, y_bot - 7),
        (w - 14, y_bot - 2), (w // 2 + 4, y_bot + 1), (12, y_bot - 1),
    ], fill=STONE_WM, outline=INK)
    for fx in range(18, w - 20, 11):
        d.line([(fx, y_bot - 5), (fx + 5, y_bot - 5)], fill=STONE_HI)
    for sx, sy in [(13, y_bot - 2), (w // 2 + 4, y_bot), (w - 15, y_bot - 3)]:
        d.line([(sx, sy - 7), (sx, sy)], fill=WOOD_LT, width=2)
        d.point((sx, sy - 7), fill=accent)
    d.rectangle((22, y_bot - 13, 38, y_bot - 7), fill=STONE_MD, outline=INK)
    d.line([(23, y_bot - 12), (37, y_bot - 12)], fill=STONE_HI)
    d.rectangle((42, y_bot - 11, 56, y_bot - 7), fill=WOOD_MD, outline=INK)
    d.line([(43, y_bot - 10), (55, y_bot - 10)], fill=WOOD_HI)
    return im


def draw_town_hall_frame(frame: int = 0) -> Image.Image:
    """116x86 grand 3/4 medieval Town Hall with gabled clock/bell dormer, arched double-doors & royal banner."""
    im = Image.new("RGBA", (116, 86), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    wave = [0, 1, 0, -1][frame % 4]
    glow_hi = FIRE_WHT if frame % 2 == 0 else FIRE_GLD

    def poly(pts, fill, outline=None):
        d.polygon(pts, fill=fill, outline=outline)

    def rect(box, fill, outline=None):
        d.rectangle(box, fill=fill, outline=outline)

    def line(pts, fill, width=1):
        d.line(pts, fill=fill, width=width)

    poly([(82, 31), (82, 16), (86, 14), (93, 15), (93, 30)], CHIM_BASE, INK)
    rect((83, 18, 86, 20), CHIM_LT)
    rect((88, 21, 91, 23), CHIM_MD)
    poly([(80, 14), (84, 12), (94, 13), (94, 16), (81, 16)], CHIM_CAP, INK)
    line([(82, 14), (92, 14)], CHIM_HI)

    # Main 3/4 hall silhouette & grounded right stone plinth (far-right corner lands firmly inside grass strip)
    poly([(12, 44), (72, 39), (105, 43), (105, 78), (72, 80), (12, 77)], INK)
    poly([(14, 44), (71, 41), (71, 75), (14, 72)], PLASTER_LT)
    poly([(73, 43), (103, 41), (103, 73), (73, 75)], PLASTER_SD)

    poly([(14, 65), (71, 67), (71, 78), (14, 76)], STONE_MD)
    poly([(73, 67), (103, 65), (103, 77), (73, 79)], STONE_DK)
    for fx, fy, fw in [
        (15, 66, 10), (26, 66, 10), (37, 67, 10), (48, 67, 10), (59, 68, 11),
        (15, 72, 9), (25, 72, 10), (55, 73, 14),
        (74, 68, 9), (84, 67, 9), (94, 66, 8),
        (74, 73, 9), (84, 72, 9), (94, 72, 8),
    ]:
        rect((fx, fy, fx + fw - 1, fy + 3), STONE_LT if fx < 72 else STONE_WM)
        line([(fx, fy), (fx + fw - 2, fy)], STONE_HI if fx < 72 else STONE_LT)
        line([(fx, fy + 3), (fx + fw - 1, fy + 3)], STONE_DK)

    for px, yt, yb in [(14, 44, 74), (30, 44, 66), (56, 43, 67), (70, 42, 78), (87, 43, 66), (101, 42, 71)]:
        rect((px, yt, px + 2, yb), WOOD_MD)
        line([(px, yt + 1), (px, yb - 1)], WOOD_LT)
    line([(14, 48), (71, 50)], WOOD_MD)
    line([(14, 49), (71, 51)], WOOD_DK)
    line([(14, 64), (71, 66)], WOOD_MD)
    line([(73, 47), (103, 45)], WOOD_DK)
    line([(73, 64), (103, 61)], WOOD_DK)
    line([(17, 50), (28, 63)], WOOD_MD)
    line([(68, 51), (58, 64)], WOOD_MD)

    def tall_window(wx: int, wy: int, w: int = 9, h: int = 12):
        poly([(wx, wy + h), (wx, wy + 3), (wx + 2, wy), (wx + w - 2, wy), (wx + w, wy + 3), (wx + w, wy + h)], INK)
        poly([(wx + 1, wy + h - 1), (wx + 1, wy + 3), (wx + 3, wy + 1), (wx + w - 3, wy + 1), (wx + w - 1, wy + 3), (wx + w - 1, wy + h - 1)], "#c98b54")
        rect((wx + 2, wy + 4, wx + w - 2, wy + h - 2), FIRE_GLD)
        rect((wx + 3, wy + 5, wx + 4, wy + h - 4), glow_hi)
        line([(wx + w // 2, wy + 1), (wx + w // 2, wy + h - 1)], WOOD_MD)
        line([(wx + 1, wy + 6), (wx + w - 1, wy + 6)], WOOD_MD)
        rect((wx - 1, wy + h, wx + w + 1, wy + h + 1), STONE_HI, INK)

    tall_window(18, 50, 9, 12)
    tall_window(59, 51, 9, 12)
    tall_window(77, 50, 8, 11)
    tall_window(91, 49, 8, 11)

    poly([(34, 77), (34, 54), (39, 49), (48, 49), (53, 54), (53, 77)], STONE_LT, INK)
    poly([(36, 76), (36, 56), (40, 52), (47, 52), (51, 56), (51, 76)], INK)
    poly([(38, 75), (38, 57), (41, 54), (46, 54), (49, 57), (49, 75)], "#8a563b")
    line([(43, 54), (43, 75)], DEEP)
    line([(44, 54), (44, 75)], WOOD_LT)
    for dy in (59, 68):
        line([(38, dy), (42, dy)], STEEL_DK)
        line([(45, dy), (49, dy)], STEEL_DK)
        d.point((40, dy), fill=STEEL_LT)
        d.point((47, dy), fill=STEEL_LT)
    d.point((42, 64), fill=GOLD_HI)
    d.point((45, 64), fill=GOLD_HI)
    poly([(31, 76), (55, 76), (57, 79), (30, 79)], STONE_HI, INK)
    poly([(29, 79), (58, 79), (60, 82), (28, 82)], STONE_LT, INK)
    line([(30, 80), (58, 80)], STONE_HI)

    roof_poly = [(11, 45), (38, 21), (84, 18), (110, 42), (110, 45), (72, 49), (11, 48)]
    poly(roof_poly, SLATE_BASE, INK)
    # Keep the solid slate visible between shingles inside the roof mask.
    shingle_layer = im.copy()
    sd = ImageDraw.Draw(shingle_layer)
    for row in range(6):
        for col in range(9):
            u = col * 7
            v = row * 4
            sx = 16 + u + v
            sy = 21 + v - (u // 16)
            col_s = SLATES[(row * 3 + col * 2) % len(SLATES)]
            sd.polygon([(sx, sy), (sx + 6, sy - 1), (sx + 8, sy + 2), (sx + 2, sy + 3)], fill=col_s)
            sd.line([(sx + 2, sy + 3), (sx + 7, sy + 2)], fill=SLATE_SHD)
    roof_mask = Image.new("L", im.size, 0)
    ImageDraw.Draw(roof_mask).polygon([(13, 45), (39, 22), (83, 19), (108, 42), (72, 47), (13, 46)], fill=255)
    im.paste(shingle_layer, (0, 0), roof_mask)
    line([(11, 45), (38, 21), (84, 18), (110, 42), (110, 45), (72, 49), (11, 48), (11, 45)], INK)

    poly([(36, 20), (84, 16), (87, 19), (39, 23)], ROYAL_MD, INK)
    line([(38, 20), (84, 17)], ROYAL_LT)
    for fx, fy in [(37, 19), (85, 16)]:
        line([(fx, fy), (fx, fy - 4)], GOLD_MD)
        d.point((fx, fy - 5), fill=GOLD_HI)

    poly([(26, 46), (44, 17), (62, 47), (60, 51), (28, 50)], PLASTER_LT, INK)
    line([(44, 21), (44, 48)], WOOD_MD)
    line([(33, 35), (55, 35)], WOOD_MD)
    poly([(22, 46), (42, 13), (46, 13), (66, 47), (64, 51), (61, 50), (44, 21), (26, 50), (22, 49)], WOOD_MD, INK)
    line([(24, 46), (43, 15), (45, 15), (64, 47)], WOOD_HI)
    poly([(41, 14), (44, 5), (47, 14)], GOLD_MD, INK)
    line([(43, 13), (44, 7)], GOLD_HI)
    d.point((44, 4), fill=FIRE_WHT)

    d.ellipse((38, 27, 50, 39), fill=GOLD_MD, outline=INK)
    d.ellipse((40, 29, 48, 37), fill="#f5ead2", outline=GOLD_DK)
    line([(44, 33), (44, 30)], INK)
    line([(44, 33), (47, 33)], INK)
    d.point((44, 33), fill=GOLD_DK)
    if frame in (0, 2):
        d.point((41, 30), fill=FIRE_WHT)

    for bx in (31, 54):
        rect((bx - 1, 51, bx + 4, 52), GOLD_MD, INK)
        poly([
            (bx, 53), (bx + 3, 53),
            (bx + 3 + wave, 62), (bx + 1 + wave, 65), (bx + wave, 62),
        ], ROYAL_MD, INK)
        line([(bx + 1, 54), (bx + 1 + (wave // 2), 62)], ROYAL_LT)
        d.point((bx + 1, 56), fill=GOLD_HI)
        d.point((bx + 2, 57), fill=GOLD_MD)

    line([(44, 47), (44, 49)], INK)
    rect((42, 49, 46, 53), INK)
    rect((43, 50, 45, 52), FIRE_GLD)
    d.point((44, 50), fill=glow_hi)

    for mx, my in [(74, 28), (78, 27), (92, 36)]:
        line([(mx, my), (mx + 2, my)], MOSS)
    return im


def draw_town_hall_notice_board() -> Image.Image:
    """22x26 wooden civic notice board with parchment decrees & wax seals."""
    im = Image.new("RGBA", (22, 26), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.rectangle((3, 8, 5, 24), fill=WOOD_MD, outline=INK)
    d.rectangle((16, 8, 18, 24), fill=WOOD_MD, outline=INK)
    d.rectangle((2, 6, 19, 17), fill=WOOD_DK, outline=INK)
    d.rectangle((3, 7, 18, 16), fill=WOOD_MD)
    d.polygon([(0, 6), (10, 2), (21, 6), (20, 8), (1, 8)], fill=SLATE_BASE, outline=INK)
    d.line([(2, 6), (10, 3), (19, 6)], fill=RIDGE_HI)
    d.rectangle((4, 8, 9, 14), fill=CANVAS_LT, outline=WOOD_DK)
    d.point((6, 9), fill=CRIM_MD)
    d.line([(5, 11), (8, 11)], fill=WOOD_MD)
    d.line([(5, 13), (8, 13)], fill=WOOD_MD)
    d.rectangle((11, 9, 17, 15), fill=CANVAS_HI, outline=WOOD_DK)
    d.point((14, 10), fill=ROYAL_MD)
    d.line([(12, 12), (16, 12)], fill=WOOD_MD)
    d.line([(12, 14), (15, 14)], fill=WOOD_MD)
    return im


def draw_barracks_frame(frame: int = 0) -> Image.Image:
    """104x82 fortified 3/4 stone-and-timber Barracks with crenellated watchtower, gate & fluttering crimson pennants."""
    im = Image.new("RGBA", (104, 82), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    flag_dx = [0, 1, 2, 1][frame % 4]
    torch_h = [4, 6, 5, 4][frame % 4]

    def poly(pts, fill, outline=None):
        d.polygon(pts, fill=fill, outline=outline)

    def rect(box, fill, outline=None):
        d.rectangle(box, fill=fill, outline=outline)

    def line(pts, fill, width=1):
        d.line(pts, fill=fill, width=width)

    # Grounded crenellated stone watchtower (foundation sits firmly inside grass verge)
    poly([(60, 22), (83, 19), (96, 22), (96, 75), (83, 77), (60, 75)], INK)
    poly([(62, 23), (82, 21), (82, 75), (62, 73)], STONE_MD)
    poly([(84, 22), (94, 23), (94, 74), (84, 75)], STONE_DK)
    for ty in range(25, 72, 6):
        off = 4 if ((ty // 6) % 2) else 0
        for tx in range(63 + off, 81, 8):
            w = min(7, 81 - tx)
            rect((tx, ty, tx + w - 1, ty + 4), STONE_LT if (tx + ty) % 3 else STONE_WM)
            line([(tx, ty), (tx + w - 2, ty)], STONE_HI)
            line([(tx, ty + 4), (tx + w - 1, ty + 4)], STONE_DK)
        rx0 = 85 if ((ty // 6) % 2 == 0) else 87
        rect((rx0, ty, min(93, rx0 + 5), ty + 4), "#5b626e")
        line([(rx0, ty), (min(92, rx0 + 4), ty)], "#6f7782")
        line([(84, ty + 4), (93, ty + 4)], "#3e434f")
    rect((89, 36, 90, 44), DEEP)
    rect((71, 35, 73, 45), DEEP, INK)
    line([(70, 39), (74, 39)], DEEP)
    line([(71, 35), (71, 45)], STONE_DK)
    rect((58, 19, 98, 24), WOOD_MD, INK)
    line([(59, 20), (97, 20)], WOOD_LT)
    for bx in (58, 67, 76, 85, 92):
        rect((bx, 13, bx + 6, 20), STONE_LT if bx < 84 else STONE_MD, INK)
        line([(bx + 1, 14), (bx + 5, 14)], STONE_HI if bx < 84 else STONE_LT)

    rect((68, 12, 74, 15), STEEL_DK, INK)
    poly([(69, 12), (71, 12 - torch_h), (73, 12)], FIRE_ORG)
    poly([(70, 12), (71, 12 - max(2, torch_h - 2)), (72, 12)], FIRE_GLD)
    d.point((71, 11), fill=FIRE_WHT)

    line([(88, 13), (88, 3)], WOOD_LT)
    d.point((88, 2), fill=GOLD_HI)
    poly([(89, 4), (97 + flag_dx, 5), (101 + flag_dx, 7), (96 + flag_dx, 9), (89, 10)], CRIM_MD, INK)
    line([(90, 6), (97 + flag_dx, 6)], CRIM_LT)
    line([(90, 7), (95 + flag_dx, 7)], GOLD_HI)

    poly([(10, 42), (62, 39), (68, 43), (68, 75), (62, 77), (10, 74)], INK)
    poly([(12, 42), (61, 41), (61, 74), (12, 72)], STONE_MD)
    for ay in range(44, 71, 6):
        off = 5 if ((ay // 6) % 2) else 0
        for ax in range(13 + off, 59, 10):
            w = min(9, 60 - ax)
            rect((ax, ay, ax + w - 1, ay + 4), STONE_LT if (ax + ay) % 2 == 0 else STONE_WM)
            line([(ax, ay), (ax + w - 2, ay)], STONE_HI)
            line([(ax, ay + 4), (ax + w - 1, ay + 4)], STONE_DK)

    for px in (12, 58):
        rect((px, 42, px + 3, 74), WOOD_MD, INK)
        line([(px + 1, 43), (px + 1, 73)], WOOD_LT)

    poly([(25, 74), (25, 55), (29, 51), (42, 51), (46, 55), (46, 74)], STONE_HI, INK)
    poly([(27, 73), (27, 56), (30, 53), (41, 53), (44, 56), (44, 73)], INK)
    poly([(29, 72), (29, 57), (31, 55), (40, 55), (42, 57), (42, 72)], "#694538")
    for vx in (32, 35, 39):
        line([(vx, 55), (vx, 72)], WOOD_DK)
    for gy in (59, 67):
        rect((29, gy, 42, gy + 1), STEEL_DK)
        for rx in (31, 35, 40):
            d.point((rx, gy), fill=STEEL_HI)
    poly([(24, 74), (47, 74), (49, 77), (23, 77)], STONE_LT, INK)
    line([(25, 75), (47, 75)], STONE_HI)

    rect((16, 54, 22, 62), INK)
    rect((17, 55, 21, 61), "#8a5a3a")
    rect((18, 57, 20, 60), FIRE_ORG)
    line([(19, 55), (19, 61)], STEEL_DK)
    line([(17, 58), (21, 58)], STEEL_DK)

    line([(48, 53), (57, 63)], STEEL_LT)
    line([(57, 53), (48, 63)], STEEL_LT)
    poly([(50, 54), (55, 54), (55, 59), (52, 63), (50, 59)], CRIM_MD, INK)
    line([(52, 55), (52, 61)], GOLD_HI)
    line([(51, 57), (54, 57)], GOLD_HI)

    poly([(7, 43), (24, 24), (66, 23), (68, 43), (64, 46), (7, 46)], SLATE_BASE, INK)
    for row in range(4):
        for col in range(6):
            sx = 18 + col * 7 + row * 2
            sy = 26 + row * 4
            if sx <= 61:
                col_s = SLATES[(row * 2 + col * 3) % len(SLATES)]
                poly([(sx, sy), (sx + 6, sy), (sx + 7, sy + 3), (sx + 1, sy + 3)], col_s)
                line([(sx + 1, sy + 3), (sx + 6, sy + 3)], SLATE_SHD)
    poly([(22, 23), (66, 21), (67, 24), (24, 26)], CRIM_DK, INK)
    line([(24, 23), (65, 22)], CRIM_LT)
    poly([(6, 42), (22, 23), (25, 23), (12, 46), (6, 45)], WOOD_MD, INK)
    line([(8, 42), (23, 25)], WOOD_HI)

    poly([(34, 46), (37, 46), (37 + (flag_dx // 2), 51), (35 + (flag_dx // 2), 53), (34, 51)], CRIM_MD, INK)
    d.point((35, 48), fill=GOLD_HI)
    return im


def draw_training_dummy(frame: int = 0) -> Image.Image:
    """22x28 straw-stuffed combat training dummy with helm & practice shield."""
    im = Image.new("RGBA", (22, 28), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    wobble = 1 if frame == 1 else 0
    d.polygon([(4, 25), (17, 25), (19, 27), (3, 27)], fill=WOOD_MD, outline=INK)
    d.rectangle((9, 9, 12, 25), fill=WOOD_MD, outline=INK)
    d.line([(10, 10), (10, 24)], fill=WOOD_LT)
    d.rectangle((3 + wobble, 12, 18 + wobble, 14), fill=WOOD_MD, outline=INK)
    d.polygon([(7 + wobble, 11), (14 + wobble, 11), (15 + wobble, 20), (6 + wobble, 20)], fill=CANVAS_MD, outline=INK)
    d.line([(8 + wobble, 12), (8 + wobble, 19)], fill=CANVAS_LT)
    d.line([(7 + wobble, 15), (14 + wobble, 15)], fill=WOOD_DK)
    d.line([(7 + wobble, 18), (14 + wobble, 18)], fill=WOOD_DK)
    d.ellipse((13 + wobble, 10, 19 + wobble, 16), fill=CRIM_MD, outline=INK)
    d.point((16 + wobble, 13), fill=GOLD_HI)
    d.polygon([(7 + wobble, 10), (7 + wobble, 5), (10 + wobble, 3), (12 + wobble, 3), (14 + wobble, 5), (14 + wobble, 10)], fill=STEEL_MD, outline=INK)
    d.line([(8 + wobble, 5), (12 + wobble, 5)], fill=STEEL_HI)
    d.line([(8 + wobble, 8), (13 + wobble, 8)], fill=DEEP)
    return im


def draw_medical_camp_frame(frame: int = 0) -> Image.Image:
    """96x74 3/4 field Medical Camp pavilion (cream canvas tent, crimson cross, hanging herbs & swaying lantern)."""
    im = Image.new("RGBA", (96, 74), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    sway = [0, 1, 0, -1][frame % 4]
    glow_hi = FIRE_WHT if frame % 2 == 0 else FIRE_GLD

    def poly(pts, fill, outline=None):
        d.polygon(pts, fill=fill, outline=outline)

    def rect(box, fill, outline=None):
        d.rectangle(box, fill=fill, outline=outline)

    def line(pts, fill, width=1):
        d.line(pts, fill=fill, width=width)

    # Grounded guy-stakes & tent base sill
    for sx, sy, rx, ry in [(5, 66, 13, 41), (89, 65, 83, 39)]:
        line([(sx, sy - 4), (sx, sy)], WOOD_MD, 2)
        line([(sx, sy - 3), (rx, ry)], CANVAS_DK)

    line([(33, 19), (33, 7)], WOOD_MD, 2)
    line([(33, 8), (33, 18)], WOOD_LT)
    poly([(34, 8), (44 + sway, 9), (47 + sway, 11), (43 + sway, 13), (34, 14)], CANVAS_HI, INK)
    line([(38 + (sway // 2), 10), (38 + (sway // 2), 12)], CRIM_MD)
    line([(37 + (sway // 2), 11), (39 + (sway // 2), 11)], CRIM_MD)

    poly([(11, 40), (33, 17), (66, 15), (85, 37), (85, 66), (54, 68), (11, 66)], INK)
    poly([(54, 41), (83, 38), (83, 64), (54, 66)], CANVAS_SD)
    for fx in (61, 69, 77):
        line([(fx, 40), (fx, 64 - (fx - 61) // 8)], CANVAS_DK)
    poly([(54, 64), (83, 63), (83, 66), (54, 67)], WOOD_MD, INK)

    poly([(13, 41), (53, 41), (53, 66), (13, 64)], CANVAS_MD)
    poly([(14, 41), (33, 20), (52, 41)], CANVAS_LT)
    line([(19, 43), (19, 63)], CANVAS_SD)
    line([(47, 43), (47, 65)], CANVAS_SD)

    poly([(24, 64), (24, 46), (33, 40), (42, 46), (42, 65)], "#38292b", INK)
    rect((27, 50, 39, 52), WOOD_MD)
    d.rectangle((28, 47, 30, 50), fill=POTION_G, outline=INK)
    d.point((29, 48), fill=FIRE_WHT)
    d.rectangle((32, 47, 34, 50), fill=POTION_R, outline=INK)
    d.point((33, 48), fill=FIRE_WHT)
    d.rectangle((36, 48, 38, 50), fill=FIRE_GLD, outline=INK)
    rect((26, 58, 40, 63), WOOD_DK)
    rect((27, 56, 39, 60), CANVAS_LT)
    rect((27, 56, 31, 59), CRIM_MD)
    poly([(23, 45), (27, 43), (26, 54), (22, 64), (21, 54)], CANVAS_HI, INK)
    poly([(43, 45), (39, 43), (40, 54), (44, 65), (45, 54)], CANVAS_LT, INK)
    line([(22, 54), (26, 54)], CRIM_MD)
    line([(40, 54), (44, 54)], CRIM_MD)

    poly([(32, 18), (66, 15), (86, 37), (86, 40), (54, 44)], CANVAS_MD, INK)
    for cx in (40, 49, 58, 67):
        line([(cx, 18 - (cx - 40) // 16), (cx + 15, 39 - (cx - 40) // 12)], CANVAS_SD)
        line([(cx - 1, 18 - (cx - 40) // 16), (cx + 14, 39 - (cx - 40) // 12)], CANVAS_HI)
    poly([(31, 17), (66, 14), (68, 16), (33, 20)], WOOD_MD, INK)
    line([(33, 17), (66, 15)], WOOD_HI)
    for vx in range(55, 85, 4):
        vy = 43 - (vx - 55) // 6
        rect((vx, vy, vx + 3, vy + 2), CRIM_MD if ((vx // 4) % 2 == 0) else CANVAS_HI)

    poly([(9, 42), (31, 16), (35, 16), (56, 42), (55, 45), (52, 44), (33, 21), (13, 44), (9, 44)], WOOD_MD, INK)
    line([(11, 42), (32, 18), (34, 18), (54, 42)], WOOD_HI)
    rect((31, 25, 35, 37), CRIM_MD, INK)
    rect((27, 29, 39, 33), CRIM_MD, INK)
    rect((32, 26, 34, 36), CRIM_LT)
    rect((28, 30, 38, 32), CRIM_LT)

    for hx in (15, 19):
        line([(hx, 43), (hx, 45)], WOOD_DK)
        poly([(hx - 1, 45), (hx + 1, 45), (hx + 2, 50), (hx - 2, 50)], HERB_MD, INK)
        d.point((hx, 47), fill=HERB_LT)
        d.point((hx, 49), fill=HERB_DK)

    rect((62, 54, 76, 62), WOOD_MD, INK)
    line([(63, 55), (75, 55)], WOOD_LT)
    line([(63, 58), (75, 58)], WOOD_DK)
    line([(69, 54), (69, 62)], WOOD_DK)
    rect((64, 50, 66, 54), POTION_G, INK)
    d.point((65, 51), fill=FIRE_WHT)
    rect((68, 51, 70, 54), POTION_R, INK)
    d.point((69, 52), fill=FIRE_WHT)
    rect((72, 50, 74, 54), ROYAL_LT, INK)

    lx = 49 + (sway if frame in (1, 3) else 0)
    line([(49, 43), (lx, 46)], INK)
    rect((lx - 2, 46, lx + 2, 52), INK)
    rect((lx - 1, 47, lx + 1, 51), FIRE_GLD)
    d.point((lx, 48), fill=glow_hi)

    poly([(12, 64), (53, 66), (53, 68), (12, 66)], WOOD_MD, INK)
    line([(13, 65), (52, 67)], WOOD_LT)
    return im


def draw_herb_cauldron(frame: int = 0) -> Image.Image:
    """20x22 bubbling herbal apothecary cauldron over warm embers."""
    im = Image.new("RGBA", (20, 22), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    d.line([(3, 20), (10, 4)], fill=WOOD_MD, width=1)
    d.line([(16, 20), (10, 4)], fill=WOOD_MD, width=1)
    d.line([(10, 4), (10, 9)], fill=STEEL_DK, width=1)
    d.ellipse((6, 18, 14, 21), fill=FIRE_DEEP, outline=INK)
    d.line([(7, 19), (13, 19)], fill=FIRE_ORG if frame % 2 == 0 else FIRE_GLD)
    d.ellipse((5, 10, 15, 18), fill=STEEL_DK, outline=INK)
    d.rectangle((6, 9, 14, 11), fill=STEEL_MD, outline=INK)
    d.point((7, 13), fill=STEEL_LT)
    d.line([(7, 10), (13, 10)], fill=POTION_G)
    bx = [8, 10, 12, 9][frame % 4]
    by = [7, 5, 6, 4][frame % 4]
    d.ellipse((bx - 1, by - 1, bx + 1, by + 1), fill=HERB_LT)
    d.point((bx, by), fill=FIRE_WHT)
    return im


def draw_portal_frame(frame: int = 0, variant: str = "expedition") -> Image.Image:
    """58x64 carved stone rune archway with swirling arcane/homecoming/monster rift vortex."""
    im = Image.new("RGBA", (58, 64), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    is_monster = (variant == "monster")
    if is_monster:
        outer, mid, core = "#68142e", "#d82b52", "#ffa8be"
        rune, rune_hi = "#ff4868", ("#fff0f4" if frame % 2 == 0 else "#ff8ca0")
        st_dk, st_md, st_lt, st_hi = "#2c1b26", "#45293a", "#603c52", "#835570"
        key_col = "#7e1f36"
    elif variant == "return":
        outer, mid, core = "#2e6b4f", "#6de096", "#fff3b8"
        rune, rune_hi = "#ffe07d", ("#ffffff" if frame % 2 == 0 else "#ffe07d")
        st_dk, st_md, st_lt, st_hi = STONE_DK, STONE_MD, STONE_LT, STONE_HI
        key_col = GOLD_MD
    else:
        outer, mid, core = "#1f6f8b", "#3de3ff", "#d8fbff"
        rune, rune_hi = "#7be8ff", ("#ffffff" if frame % 2 == 0 else "#7be8ff")
        st_dk, st_md, st_lt, st_hi = STONE_DK, STONE_MD, STONE_LT, STONE_HI
        key_col = GOLD_MD

    # Ground plinth & stone steps
    d.polygon([(4, 62), (8, 56), (50, 56), (54, 62)], fill=st_dk, outline=INK)
    d.polygon([(8, 57), (11, 53), (47, 53), (50, 57)], fill=st_md, outline=INK)
    d.line([(12, 54), (46, 54)], fill=st_hi)

    # Swirling portal vortex inside arch
    d.ellipse((14, 15, 44, 55), fill=outer, outline=INK)
    d.ellipse((17, 19, 41, 52), fill=mid)
    shift = 0 if frame % 2 == 0 else 2
    d.ellipse((21 + shift - 1, 24, 37 - shift + 1, 47), fill=core)
    # Swirling pixel ribbons
    for sy, sx_off in [(23, 0), (29, 2), (35, -2), (41, 1), (46, -1)]:
        rx = 29 + sx_off + (1 if frame % 2 == 1 else -1)
        d.line([(rx - 5, sy), (rx + 5, sy - 1)], fill=mid if sy % 2 == 0 else outer)
        d.point((rx, sy), fill=core)

    # Left & Right carved stone pillars
    d.polygon([(7, 55), (9, 17), (17, 17), (16, 55)], fill=st_md, outline=INK)
    d.polygon([(41, 17), (49, 17), (51, 55), (42, 55)], fill=st_md, outline=INK)
    d.line([(10, 18), (9, 54)], fill=st_hi)
    d.line([(42, 18), (43, 54)], fill=st_lt)
    d.line([(49, 18), (50, 54)], fill=st_dk)
    for y in (24, 32, 40, 48):
        d.line([(9, y), (16, y)], fill=st_dk)
        d.line([(42, y), (49, y)], fill=st_dk)

    # Arch crown & keystone (obsidian spikes for Monster Rift!)
    d.polygon([(7, 19), (14, 8), (29, 4), (44, 8), (51, 19), (42, 21), (37, 14), (21, 14), (16, 21)], fill=st_lt, outline=INK)
    d.line([(15, 9), (29, 5), (43, 9)], fill=st_hi)
    if is_monster:
        # Jagged dark horns flanking the Monster Rift crown
        d.polygon([(8, 13), (5, 3), (14, 8)], fill=st_md, outline=INK)
        d.polygon([(50, 13), (53, 3), (44, 8)], fill=st_md, outline=INK)
        d.line([(7, 6), (11, 9)], fill=st_hi)
        d.line([(51, 6), (47, 9)], fill=st_hi)
    d.polygon([(25, 3), (33, 3), (32, 13), (26, 13)], fill=key_col, outline=INK)
    d.rectangle((27, 5, 31, 10), fill=rune_hi)

    # Glowing side runes on pillars
    for ry in (27, 36, 45):
        col = rune_hi if ((ry + frame) % 2 == 0) else rune
        d.rectangle((11, ry, 13, ry + 2), fill=col)
        d.rectangle((45, ry, 47, ry + 2), fill=col)
    # Floating motes
    mote_y = 20 if frame % 2 == 0 else 17
    d.point((22, mote_y), fill=core)
    d.point((36, mote_y + 3), fill=core)
    return im


def build_props_atlas() -> tuple[Image.Image, dict]:
    """Pack all 6 upgraded Town HQ buildings (idle + active/hover frames), woodland, mine & 8-frame portal art into one shared atlas."""
    atlas = Image.new("RGBA", (1024, 1578), (0, 0, 0, 0))
    items: dict[str, dict] = {}

    def put(name: str, img: Image.Image, x: int, y: int, anchor: list[int]) -> None:
        atlas.paste(img, (x, y))
        items[name] = {"rect": [x, y, img.width, img.height], "anchor": anchor}

    # Row 0 (y = 0): Upgraded Golden-Thatch Cottage 0..4 (96x86) + Oaks, Mines, Stones, Signpost, Fence
    for idx in range(5):
        put(f"cottage_{idx}", draw_enhanced_cottage(idx, 0, False), idx * 96, 0, [48, 83])
    put("oak_0", draw_oak(0), 480, 0, [36, 74])
    put("oak_1", draw_oak(1), 558, 0, [36, 74])
    put("mine_0", draw_mine_entrance(True), 636, 0, [45, 54])
    put("mine_1", draw_mine_entrance(False), 728, 0, [45, 54])
    put("stone_0", draw_stone_deposit(False), 820, 0, [25, 30])
    put("stone_1", draw_stone_deposit(True), 872, 0, [25, 30])
    put("signpost", draw_signpost(), 924, 0, [6, 17])
    put("fence", draw_fence_segment(), 944, 0, [0, 11])

    # Row 1 (y = 88): Smithy site, Tavern site + Town auxiliary stations
    put("smithy_site", draw_smithy_site(), 0, 88, [46, 68])
    put("tavern_site", draw_building_site(104, 86, "#d97852"), 100, 88, [52, 82])
    for f in range(4):
        put(f"campfire_{f}", draw_campfire(f), 660 + f * 32, 88, [15, 24])
    put("anvil_0", draw_anvil(False), 790, 88, [14, 22])
    put("anvil_1", draw_anvil(True), 820, 88, [14, 22])
    put("barrel_0", draw_quench_barrel(False), 852, 88, [9, 18])
    put("barrel_1", draw_quench_barrel(True), 872, 88, [9, 18])
    put("weapon_rack", draw_weapon_rack(), 894, 88, [15, 26])
    put("notice_board", draw_town_hall_notice_board(), 928, 88, [11, 24])
    put("training_dummy_0", draw_training_dummy(0), 954, 88, [11, 26])
    put("training_dummy_1", draw_training_dummy(1), 978, 88, [11, 26])

    # Row 2 (y = 176): Guild Construction Sites + Herbal Cauldron
    put("town_hall_site", draw_building_site(116, 86, ROYAL_LT), 0, 176, [58, 82])
    put("barracks_site", draw_building_site(104, 82, CRIM_LT), 118, 176, [52, 78])
    put("medical_camp_site", draw_building_site(96, 74, POTION_G), 224, 176, [48, 68])
    for f in range(4):
        put(f"herb_cauldron_{f}", draw_herb_cauldron(f), 324 + f * 22, 176, [10, 20])

    # Rows 3-4 (y = 264, 354): Enhanced Blacksmith (8 idle + 8 active forge surge @ 92x87)
    for f in range(8):
        put(f"smithy_{f}", draw_enhanced_blacksmith_frame(f, False), f * 92, 264, [46, 85])
        put(f"smithy_active_{f}", draw_enhanced_blacksmith_frame(f, True), f * 92, 354, [46, 85])

    # Rows 5-6 (y = 444, 538): Redesigned 2-Story Tudor Tavern (8 idle + 8 lively open @ 104x92)
    for f in range(8):
        put(f"tavern_{f}", draw_redesigned_tavern_frame(f, False), f * 104, 444, [52, 89])
        put(f"tavern_open_{f}", draw_redesigned_tavern_frame(f, True), f * 104, 538, [52, 89])

    # Rows 7-8 (y = 632, 726): Upgraded Royal Cobalt-Slate Town Hall (8 idle + 8 lively open @ 116x92)
    for f in range(8):
        put(f"town_hall_{f}", draw_enhanced_town_hall_frame(f, False), f * 116, 632, [58, 89])
        put(f"town_hall_open_{f}", draw_enhanced_town_hall_frame(f, True), f * 116, 726, [58, 89])

    # Rows 9-10 (y = 820, 912): Upgraded Stone Fortress Barracks (8 idle + 8 active training @ 108x90)
    for f in range(8):
        put(f"barracks_{f}", draw_enhanced_barracks_frame(f, False), f * 108, 820, [54, 87])
        put(f"barracks_active_{f}", draw_enhanced_barracks_frame(f, True), f * 108, 912, [54, 87])

    # Rows 11-12 (y = 1004, 1088): Upgraded Ivory & Crimson Medical Camp (8 idle + 8 active healing @ 98x82)
    for f in range(8):
        put(f"medical_camp_{f}", draw_enhanced_medical_camp_frame(f, False), f * 98, 1004, [49, 79])
        put(f"medical_camp_active_{f}", draw_enhanced_medical_camp_frame(f, True), f * 98, 1088, [49, 79])

    # Rows 13-14 (y = 1172, 1260): Master Stage 4 Cottage (8 idle + 8 open-door hover @ 96x86)
    for f in range(8):
        put(f"cottage_4_{f}", draw_enhanced_cottage(4, f, False), f * 96, 1172, [48, 83])
        put(f"cottage_4_open_{f}", draw_enhanced_cottage(4, f, True), f * 96, 1260, [48, 83])

    # Rows 15-17 (y = 1348, 1424, 1500): All 3 High-Detail 8-Frame Portals (68x74, anchor [34, 70])
    for f in range(8):
        put(f"expedition_portal_{f}", draw_upgraded_portal_frame(f, "expedition"), f * 68, 1348, [34, 70])
        put(f"return_portal_{f}", draw_upgraded_portal_frame(f, "return"), f * 68, 1424, [34, 70])
        put(f"monster_portal_{f}", draw_upgraded_portal_frame(f, "monster"), f * 68, 1500, [34, 70])

    return atlas, {"texture": "res://content/rpg/props.png", "items": items}


def build_world_layers_atlas() -> tuple[Image.Image, dict]:
    """Pack all 5 GPU-ready horizontal layers into one 1280x256 lossless atlas:
    sky (0..109), clouds (109..131), mountains (131..185), spruces (185..220), ground_platform (220..256)."""
    W = 1280
    atlas = Image.new("RGBA", (W, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(atlas)

    # 1. Sky band (y = 0..109)
    bands = [
        (0, 24, "#293542"),
        (24, 48, "#334351"),
        (48, 70, "#40525e"),
        (70, 88, "#526569"),
        (88, 102, "#6a7970"),
        (102, 109, "#838a75"),
    ]
    for y0, y1, col in bands:
        d.rectangle((0, y0, W - 1, y1 - 1), fill=col)
    for idx in range(len(bands) - 1):
        seam_y = bands[idx][1]
        c_top = bands[idx][2]
        for x in range(0, W, 4):
            d.point((x, seam_y), fill=c_top)
            d.point((x + 2, seam_y), fill=c_top)

    # 2. Clouds band (y = 109..131, height 22, rendered at world y = 14)
    cy0 = 109
    for cx, dy, cw, ch in [
        (40, 5, 48, 13), (186, 2, 58, 15), (348, 7, 46, 12),
        (518, 3, 62, 15), (706, 6, 48, 13), (856, 2, 54, 14),
        (1018, 5, 56, 13), (1176, 3, 52, 14),
    ]:
        d.rectangle((cx + 4, cy0 + dy + ch - 4, cx + cw - 4, cy0 + dy + ch), fill="#52646f")
        d.ellipse((cx, cy0 + dy + 3, cx + cw // 2, cy0 + dy + ch), fill="#7c8f94")
        d.ellipse((cx + cw // 4, cy0 + dy, cx + int(cw * 0.78), cy0 + dy + ch), fill="#9fb0ae")
        d.ellipse((cx + cw // 2, cy0 + dy + 4, cx + cw, cy0 + dy + ch), fill="#889b9d")
        d.rectangle((cx + 2, cy0 + dy + ch - 2, cx + cw - 2, cy0 + dy + ch), fill="#677980")

    # 3. Far mountains band (y = 131..185, height 54, rendered at world y = 55..109)
    my_bot = 185
    peaks = [
        (0, 34), (72, 46), (156, 28), (242, 50), (336, 36),
        (430, 44), (528, 30), (620, 48), (724, 38), (820, 52),
        (920, 34), (1024, 46), (1130, 32), (1224, 48), (1280, 38),
    ]
    for i in range(len(peaks) - 1):
        px0, h0 = peaks[i]
        px1, h1 = peaks[i + 1]
        mid_x = (px0 + px1) // 2
        top_y = my_bot - max(h0, h1)
        d.polygon([(max(0, px0 - 28), my_bot - 1), (mid_x, top_y), (min(W - 1, px1 + 28), my_bot - 1)], fill="#3b4d58")
        d.polygon([(max(0, px0 - 22), my_bot - 1), (mid_x, top_y), (mid_x - 2, my_bot - 1)], fill="#4b5f69")

    # 4. Mid-distance tiered spruce treeline (y = 185..220, height 35, rendered at world y = 74..109)
    ty_bot = 220
    for idx in range(56):
        tx = idx * 23 + ((idx * 7) % 9)
        if tx > W - 6:
            continue
        th = 16 + ((idx * 13) % 16)
        col_tree = "#2b3e42" if idx % 2 == 0 else "#354b49"
        col_lit = "#466057"
        for tier, (y_frac, w_tier) in enumerate([(0.0, 11), (0.34, 9), (0.64, 6)]):
            base_y = ty_bot - 1 - int(th * y_frac)
            tip_y = max(185, ty_bot - 1 - int(th * min(1.08, y_frac + 0.48)))
            d.polygon([(max(0, tx - w_tier), base_y), (tx, tip_y), (min(W - 1, tx + w_tier), base_y)], fill=col_tree)
            if idx % 3 != 0 and tier >= 1:
                d.line([(max(0, tx - w_tier + 2), base_y - 1), (tx, tip_y)], fill=col_lit)
    d.rectangle((0, ty_bot - 3, W - 1, ty_bot - 1), fill="#4a5f58")

    # 5. Stratified ground platform (y = 220..256, height 36, rendered at world y = 108..144)
    gy0 = 220
    d.rectangle((0, gy0 + 1, W - 1, gy0 + 2), fill=INK)
    d.rectangle((0, gy0 + 2, W - 1, gy0 + 4), fill="#95a35c")
    d.rectangle((0, gy0 + 5, W - 1, gy0 + 7), fill="#647e4c")
    d.rectangle((0, gy0 + 8, W - 1, gy0 + 13), fill="#4a6345")
    d.rectangle((0, gy0 + 8, W - 1, gy0 + 11), fill="#7b6550")
    d.line([(0, gy0 + 8), (W - 1, gy0 + 8)], fill="#91785e")
    d.line([(0, gy0 + 12), (W - 1, gy0 + 12)], fill="#5c4b3e")
    d.rectangle((0, gy0 + 13, W - 1, gy0 + 15), fill="#3d5544")
    d.rectangle((0, gy0 + 16, W - 1, gy0 + 24), fill="#5b483d")
    d.rectangle((0, gy0 + 25, W - 1, gy0 + 33), fill="#473831")
    d.rectangle((0, gy0 + 34, W - 1, gy0 + 35), fill="#322826")

    hang_widths = [3, 6, 4, 7, 5, 3, 6, 4, 5]
    hang_depths = [1, 3, 2, 1, 3, 2, 2, 1, 3]
    for slot in range(W // 8):
        wx = slot * 8
        hw = hang_widths[slot % len(hang_widths)]
        hd = hang_depths[(slot * 3) % len(hang_depths)]
        if slot % 3 != 1:
            d.rectangle((wx + (slot % 3), gy0, wx + (slot % 3) + 1, gy0 + 1), fill="#95a35c")
        d.rectangle((wx, gy0 + 13, min(W - 1, wx + hw), gy0 + 13 + hd), fill="#647e4c")
        d.rectangle((wx + 1, gy0 + 13 + hd, min(W - 1, wx + max(1, hw - 1)), gy0 + 14 + hd), fill="#3d5544")
        # Expanded Camp cobblestones (x < 620), Frontier rocks (x > 960), Woodland pebbles/flowers between
        if wx < 620 and slot % 2 == 0:
            d.rectangle((wx, gy0 + 8, min(W - 1, wx + 6), gy0 + 11), fill="#8e827a", outline="#584c48")
            d.line([(wx + 1, gy0 + 9), (min(W - 1, wx + 5), gy0 + 9)], fill="#b5a596")
        elif wx > 960 and slot % 2 == 1:
            sy = gy0 + 18 + (wx % 7)
            d.rectangle((wx, sy, min(W - 1, wx + 6), sy + 4), fill=STONE_DK, outline=INK)
            d.line([(wx + 1, sy + 1), (min(W - 1, wx + 4), sy + 1)], fill=STONE_LT)
        else:
            if slot % 3 == 0:
                ry = gy0 + 19 + ((wx * 5) % 9)
                d.rectangle((wx + 1, ry, min(W - 1, wx + 4), ry + 2), fill="#6b5c55")
                d.line([(wx + 1, ry), (min(W - 1, wx + 3), ry)], fill="#8a7c73")
            if slot % 5 == 2:
                fcol = "#ffd282" if slot % 10 == 2 else "#b8d4ee"
                d.point((wx + 3, gy0 + 3), fill=fcol)
                d.point((wx + 3, gy0 + 4), fill="#647e4c")

    meta = {
        "texture": "res://content/rpg/world_layers.png",
        "layers": {
            "sky": {"rect": [0, 0, W, 109], "y": 0, "parallax": 0.0},
            "clouds": {"rect": [0, 109, W, 22], "y": 14, "parallax": 0.08},
            "mountains": {"rect": [0, 131, W, 54], "y": 55, "parallax": 0.18},
            "spruces": {"rect": [0, 185, W, 35], "y": 74, "parallax": 0.40},
            "ground": {"rect": [0, 220, W, 36], "y": 108, "parallax": 1.0},
        },
    }
    return atlas, meta
