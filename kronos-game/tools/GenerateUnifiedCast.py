"""100% Unified Custom Pixel-Art Cast Generator for Kronos RPG.
Generates 3 full-scale 20-22px Heroes (Paladin, Woodland Ranger, Arcane Mage)
and 4 matching custom Mobs (Goblin, Ironhide Orc, Blood Fiend, Abyssal Demon)
as crisp 100x100 nearest-neighbor sprite sheets with 6f Idle, 8f Bouncy Walk,
6f Sweep/Hack Attack, 6f Leap Slam Attack, 9f Ranged/Cast Attack (heroes),
4f Crimson-Rim Hurt, and 4f Collapsed Death animations."""
from __future__ import annotations

from pathlib import Path
from PIL import Image, ImageDraw

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
OUT_ACTORS = REPO / "kronos-game" / "content" / "rpg" / "actors"

# Unified dark plum-black ink + shared material ramps across the ENTIRE cast
PAL_COMMON: dict[str, str | None] = {
    ".": None,
    "k": "#181425",  # unified ink outline
    "1": "#48586b",  # steel shadow
    "2": "#7b8fa3",  # steel mid
    "3": "#b8cad8",  # steel lit
    "4": "#eef5fa",  # steel specular
    "g": "#9c6b21",  # gold dark
    "G": "#edb83e",  # gold mid
    "Y": "#fff199",  # gold specular
    "w": "#cdd7e3",  # white cloth shadow
    "W": "#f8fbff",  # white cloth lit
    "r": "#7a1b2b",  # crimson dark
    "R": "#cf3644",  # crimson mid
    "p": "#ff7a7a",  # crimson lit
    "l": "#4c2c1e",  # wood/leather dark
    "L": "#8a5638",  # wood/leather mid
    "h": "#c98b55",  # wood/leather lit
    "s": "#ffd8ba",  # warm skin lit
    "d": "#d49574",  # warm skin shadow
    "e": "#2e1624",  # dark eye
    # Greens (Ranger & Goblin/Orc)
    "f": "#1d3d30",  # forest dark
    "F": "#346e48",  # forest mid
    "v": "#5ea858",  # forest lit
    "V": "#a8d96c",  # forest rim
    # Arcane Blues / Violets (Mage)
    "u": "#262852",  # indigo dark
    "U": "#424a8c",  # indigo mid
    "b": "#6878c4",  # indigo lit
    "B": "#a3b4f0",  # indigo rim
    "c": "#3de3ff",  # arcane cyan mid
    "C": "#c8fbff",  # arcane cyan core
    # Blood / Demon Abyssal tones
    "m": "#3b1426",  # abyssal shadow
    "M": "#7a1f36",  # blood mid
    "x": "#c92a42",  # blood crimson lit
    "X": "#ff6b6b",  # blood highlight
    "o": "#e87a24",  # flame orange
    "O": "#ffba42",  # flame bright
    "z": "#fffef2",  # pure smear white
    "Z": "#ffe57a",  # golden smear rim
    "a": "#89e8ff",  # arcane smear cyan
    "n": "#546b32",  # goblin/orc olive shadow
    "N": "#7da348",  # goblin/orc olive mid
    "q": "#b5d468",  # goblin/orc olive lit
    "t": "#d6cfc2",  # tusk/bone mid
    "T": "#fff8eb",  # tusk/bone bright
}


def render_grid(grid: list[str], pal: dict[str, str | None] = PAL_COMMON) -> Image.Image:
    h = len(grid)
    w = max(len(r) for r in grid)
    im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    px = im.load()
    for y, row in enumerate(grid):
        for x, ch in enumerate(row):
            col = pal.get(ch)
            if col:
                px[x, y] = (int(col[1:3], 16), int(col[3:5], 16), int(col[5:7], 16), 255)
    return im


def draw_shadow(cell: Image.Image, cx: int = 50, cy: int = 58, rx: int = 8, ry: int = 2) -> None:
    overlay = Image.new("RGBA", cell.size, (0, 0, 0, 0))
    d = ImageDraw.Draw(overlay)
    d.ellipse((cx - rx, cy - ry, cx + rx, cy + ry), fill=(32, 24, 34, 155))
    cell.alpha_composite(overlay)


def paste_layer(cell: Image.Image, grid: list[str], x: int, y: int) -> None:
    cell.alpha_composite(render_grid(grid), (x, y))


def tint_hurt(cell: Image.Image, strong: bool) -> Image.Image:
    out = cell.copy()
    px = out.load()
    w, h = out.size
    solid = {(x, y) for y in range(h) for x in range(w) if px[x, y][3] >= 220}
    for (x, y) in solid:
        r, g, b, _ = px[x, y]
        is_edge = any((x + dx, y + dy) not in solid for dx, dy in ((-1, 0), (1, 0), (0, -1), (0, 1)))
        if strong:
            if is_edge:
                px[x, y] = (242, 36, 58, 255)
            else:
                px[x, y] = (min(255, int(r * 0.78 + 76)), int(g * 0.52), int(b * 0.56), 255)
        else:
            px[x, y] = (min(255, int(r * 0.88 + 42)), int(g * 0.74), int(b * 0.76), 255)
    return out


# =============================================================================
# SHARED CRISP SMEAR TEMPLATES (recolored cleanly per class via string replace)
# =============================================================================
SMEAR_SWEEP_PEAK = [
    "..............zzzzzz..............",
    "...........zzzZZZZZZzz............",
    ".........zzZZ........Zz...........",
    "........zZ............Zz..........",
    ".......................Zz.........",
    "........................Zz........",
    ".........................Zz.......",
    ".........................zZz......",
    ".........................zZz......",
    "........................zzZz......",
    ".......................zzzZz......",
    ".....................zzzzZZz......",
    "..................zzzzzzZZZ.......",
    ".............zzzzzzzzzZZZZ........",
    "......zzzzzzzzzzzzzzZZZZZ.........",
    "..zzzzzzzzzzzzzzzzZZZZZ...........",
    "....zzzzzzzzzzzzZZZZZ.............",
    "........zzzzzzzZZZZ...............",
]

SMEAR_SWEEP_FADE = [
    "...............zzZZ...............",
    "............zzZ....Z..............",
    "....................Z.............",
    ".....................Z............",
    "......................Z...........",
    ".......................Z..........",
    ".......................Z..........",
    "......................ZZ..........",
    ".....................zZ...........",
    "...................zzZ............",
    "...............zzzzZZ.............",
    "........zzzzzzzzZZZ...............",
    "....zzzzzzzzzzZZZ.................",
    ".......zzzzzZZZ...................",
]

SMEAR_SLAM_PEAK = [
    "......z..z......",
    ".....zz..zz.....",
    "....zZz..zZz....",
    "....zZz..zZz....",
    "...zZZzzzzZZz...",
    "...zZZzzzzZZz...",
    "...zZzzzzzzZz...",
    "...zZzzzzzzZz...",
    "..zZZzzzzzzZZz..",
    "..zZZzzzzzzZZz..",
    "..zZzzzzzzzzZz..",
    "..zZzzzzzzzzZz..",
    "..zZzzzzzzzzZz..",
    ".zZZzzzzzzzzZZz.",
    ".zZzzzzzzzzzzZz.",
    "zZZzzzzzzzzzzZZz",
    "zZzzzzzzzzzzzzZz",
    "zZzzzzzzzzzzzzZz",
    ".ZZzzzzzzzzzzzzZ",
    "..ZZZZZZZZZZZZZ.",
]

SMEAR_SLAM_FADE = [
    ".......z........",
    "................",
    "......zZ........",
    "................",
    ".....zZ..z......",
    "....zZz.........",
    "....zZz..z......",
    "...zZZz.zZ......",
    "...zZzzzZZ......",
    "..zZzzzzzZz.....",
    ".zZZzzzzzzZz....",
    "zZZzzzzzzzzZZz..",
    ".ZZZZZZZZZZZZ...",
]

CAST_ORB_S = [
    "..Z..",
    ".ZzZ.",
    "ZzzzZ",
    ".ZzZ.",
    "..Z..",
]

CAST_ORB_L = [
    "...Z...",
    "..ZzZ..",
    ".ZzzzZ.",
    "ZzzzzzZ",
    ".ZzzzZ.",
    "..ZzZ..",
    "...Z...",
]

CAST_BURST = [
    "........Z.........",
    ".......zZz........",
    "....Z..zZz..Z.....",
    "..zZZzzZzzZzzZZz..",
    "ZzzzzzzzzzzzzzzzzZ",
    "..zZZzzZzzZzzZZz..",
    "....Z..zZz..Z.....",
    ".......zZz........",
    "........Z.........",
]

CAST_FADE = [
    "......Z........",
    "...Z.....Z.....",
    "........zZz....",
    ".Z.........Z...",
    "...Z....Z......",
    "......Z........",
]


def recolor_smear(grid: list[str], rim_char: str) -> list[str]:
    return [row.replace("Z", rim_char) for row in grid]


# =============================================================================
# SHARED FULL-SCALE LEGS (4px tall, 10px wide — matches Soldier's exact height!)
# =============================================================================
def make_legs(c_lit: str, c_dark: str) -> dict[str, list[str]]:
    def sub(rows: list[str]) -> list[str]:
        return [r.replace("A", c_lit).replace("B", c_dark) for r in rows]
    return {
        "idle": sub([
            ".kAAkkAAk.",
            ".kBBkkBBk.",
            ".kAAkkAAk.",
            "..kk..kk..",
        ]),
        "stride_a": sub([
            ".kAAk.kAAk",
            "kBBk...kBk",
            "kAk.....kA",
            ".kk.....kk",
        ]),
        "pass_a": sub([
            "..kAAAAk..",
            "..kBAkBk..",
            "..kAAkAk..",
            "...kk.kk..",
        ]),
        "reach_a": sub([
            ".kAAk.kAAk",
            ".kBk...kBk",
            ".kAk...kAk",
            "..kk...kk.",
        ]),
        "stride_b": sub([
            "kAAk.kAAk.",
            "kBk...kBBk",
            "kA.....kAk",
            "kk.....kk.",
        ]),
        "pass_b": sub([
            "..kAAAAk..",
            "..kBkABk..",
            "..kAkAAk..",
            "..kk.kk...",
        ]),
        "leap": sub([
            ".kAAkkAAk.",
            "kBBk..kBBk",
            ".kk....kk.",
        ]),
        "crouch": sub([
            "kAAk..kAAk",
            "kBBk..kBBk",
            ".kk....kk.",
        ]),
    }


# =============================================================================
# GENERIC FULL-SCALE HUMANOID COMPOSITOR (20-22px tall!)
# =============================================================================
def build_humanoid_hero(cfg: dict) -> tuple[Image.Image, dict]:
    legs_map = cfg["legs"]
    rim = cfg["smear_rim"]
    sw_peak = recolor_smear(SMEAR_SWEEP_PEAK, rim)
    sw_fade = recolor_smear(SMEAR_SWEEP_FADE, rim)
    sl_peak = recolor_smear(SMEAR_SLAM_PEAK, rim)
    sl_fade = recolor_smear(SMEAR_SLAM_FADE, rim)
    orb_s = recolor_smear(CAST_ORB_S, rim)
    orb_l = recolor_smear(CAST_ORB_L, rim)
    c_burst = recolor_smear(CAST_BURST, rim)
    c_fade = recolor_smear(CAST_FADE, rim)

    def comp(
        *,
        body_dx: int = 0,
        body_dy: int = 0,
        head_dx: int = 0,
        head_dy: int = 0,
        acc_key: str = "neutral",
        acc_dx: int = 0,
        acc_dy: int = 0,
        head_key: str = "a",
        torso_key: str = "neutral",
        legs_key: str = "idle",
        legs_dy: int = 0,
        offhand_key: str | None = "idle",
        offhand_dx: int = 0,
        offhand_dy: int = 0,
        weapon_key: str | None = "rest",
        weapon_dx: int = 0,
        weapon_dy: int = 0,
        shadow_rx: int = 8,
        smear: list[str] | None = None,
        smear_dx: int = 0,
        smear_dy: int = 0,
    ) -> Image.Image:
        cx, foot_y = 50, 60
        cell = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
        draw_shadow(cell, cx, foot_y - 2, shadow_rx, 2)

        bx = cx + body_dx
        by = foot_y + body_dy

        # Optional back cloak/quiver behind torso
        if cfg.get("back_layer"):
            bl_grid, bl_ox, bl_oy = cfg["back_layer"]
            paste_layer(cell, bl_grid, bx + bl_ox, by + bl_oy)

        # Weapon layer (drawn behind or alongside right hand)
        if weapon_key is not None and weapon_key in cfg["weapons"]:
            wg, wox, woy = cfg["weapons"][weapon_key]
            paste_layer(cell, wg, bx + wox + weapon_dx, by + woy + weapon_dy)

        # Legs (grounded at foot_y)
        lg = legs_map[legs_key]
        paste_layer(cell, lg, bx - 5, foot_y - len(lg) + legs_dy)

        # Torso (7px tall, sits cleanly above legs at by - 10)
        tg = cfg["torsos"][torso_key]
        paste_layer(cell, tg, bx - (len(tg[0]) // 2), by - 10)

        # Offhand (shield / bow / orb)
        if offhand_key is not None and offhand_key in cfg["offhands"]:
            og, oox, ooy = cfg["offhands"][offhand_key]
            paste_layer(cell, og, bx + oox + offhand_dx, by + ooy + offhand_dy)

        # Head + Crest/Hat accessory (8-9px tall, sits cleanly at by - 18)
        hg = cfg["heads"][head_key]
        hx = bx - (len(hg[0]) // 2) + head_dx
        hy = by - 10 - len(hg) + 1 + head_dy
        if acc_key in cfg.get("accs", {}):
            ag, aox, aoy = cfg["accs"][acc_key]
            paste_layer(cell, ag, hx + aox + acc_dx, hy + aoy + acc_dy)
        paste_layer(cell, hg, hx, hy)

        # Foreground smear FX
        if smear is not None:
            paste_layer(cell, smear, cx + smear_dx, foot_y + smear_dy)
        return cell

    rows: list[tuple[str, list[Image.Image], int, bool, int]] = []

    # 0. IDLE (6f, 8fps)
    rows.append(("idle", [
        comp(head_key="a", acc_key="neutral"),
        comp(head_key="b", acc_key="neutral", acc_dx=-1),
        comp(body_dy=1, head_key="b", torso_key="squash", acc_key="neutral", offhand_dy=0, weapon_dy=1),
        comp(body_dy=1, head_dy=1, head_key="a", torso_key="squash", acc_key="down", offhand_dy=0, weapon_dy=1),
        comp(body_dy=1, head_key="a", torso_key="squash", acc_key="neutral", offhand_dy=0, weapon_dy=1),
        comp(head_key="a", acc_key="high", acc_dy=-1),
    ], 8, True, -1))

    # 1. WALK (8f, 10fps) — bouncy 4-phase stride with plume/hat lag + weapon swing
    rows.append(("walk", [
        comp(legs_key="stride_a", acc_key="stream", offhand_dx=1, weapon_dx=-1),
        comp(body_dy=-1, legs_key="pass_a", legs_dy=-1, head_key="b", acc_key="stream", acc_dy=1, offhand_dx=1, offhand_dy=-1, weapon_key="dip", weapon_dx=-1),
        comp(body_dy=-1, head_dx=1, head_key="fwd", legs_key="reach_a", legs_dy=-1, acc_key="high", acc_dx=-1, offhand_dy=-1, weapon_dy=-1),
        comp(body_dy=1, head_dx=1, torso_key="squash", legs_key="crouch", acc_key="down", offhand_dx=-1, weapon_key="dip", weapon_dx=1, weapon_dy=1),
        comp(legs_key="stride_b", acc_key="stream", offhand_dx=-1, weapon_dx=1),
        comp(body_dy=-1, legs_key="pass_b", legs_dy=-1, head_key="b", acc_key="stream", acc_dy=1, offhand_dx=-1, offhand_dy=-1, weapon_dx=1, weapon_dy=-1),
        comp(body_dy=-1, head_dx=1, head_key="fwd", legs_key="reach_a", legs_dy=-1, acc_key="high", acc_dx=-1, offhand_dy=-1, weapon_key="dip", weapon_dy=-1),
        comp(body_dy=1, head_dx=1, torso_key="squash", legs_key="crouch", acc_key="down", offhand_dx=1, weapon_key="dip", weapon_dx=-1, weapon_dy=1),
    ], 10, True, -1))

    # 2. ATTACK01 (6f, 12fps, hit=3) — Wide Sweep
    rows.append(("attack01", [
        comp(),
        comp(body_dx=-1, head_key="back", acc_key="high", offhand_key="raised", offhand_dx=-1, offhand_dy=-1, weapon_key="raised", weapon_dy=-2),
        comp(body_dx=-2, head_key="back", acc_key="stream", offhand_key="raised", offhand_dx=-1, offhand_dy=-1, weapon_key="cocked", weapon_dy=-3),
        comp(body_dx=2, body_dy=1, head_dx=1, head_key="fwd", torso_key="lunge", legs_key="crouch", acc_key="stream", acc_dx=-2, offhand_key="fwd", offhand_dx=-1, weapon_key=None, smear=sw_peak, smear_dx=-12, smear_dy=-18),
        comp(body_dx=2, body_dy=1, head_dx=1, torso_key="squash", legs_key="crouch", acc_key="down", offhand_dx=-1, weapon_key="follow", smear=sw_fade, smear_dx=-10, smear_dy=-15),
        comp(body_dx=1, weapon_key="follow", weapon_dx=1),
    ], 12, False, 3))

    # 3. ATTACK02 (6f, 12fps, hit=3) — Jumping Overhead Slam
    rows.append(("attack02", [
        comp(body_dy=1, torso_key="squash", legs_key="crouch", acc_key="down", weapon_key="dip"),
        comp(body_dy=-5, legs_key="leap", legs_dy=-5, head_key="b", acc_key="down", acc_dy=1, offhand_key="raised", offhand_dy=-1, weapon_key="raised", weapon_dy=-2, shadow_rx=5),
        comp(body_dx=1, body_dy=-7, legs_key="leap", legs_dy=-7, head_key="back", acc_key="down", acc_dy=2, offhand_key="raised", offhand_dy=-1, weapon_key="cocked", weapon_dy=-3, shadow_rx=4),
        comp(body_dx=2, body_dy=1, head_dx=1, head_key="fwd", torso_key="lunge", legs_key="crouch", acc_key="high", acc_dy=-2, offhand_key="fwd", offhand_dx=-1, weapon_key="plant", smear=sl_peak, smear_dx=6, smear_dy=-22),
        comp(body_dx=2, body_dy=1, head_dx=1, torso_key="squash", legs_key="crouch", weapon_key="plant", smear=sl_fade, smear_dx=7, smear_dy=-15),
        comp(body_dx=1, weapon_key="dip", weapon_dx=1),
    ], 12, False, 3))

    # 4. ATTACK03 (9f, 12fps, hit=6) — Ranged / Cast
    rows.append(("attack03", [
        comp(),
        comp(body_dx=-1, head_key="b", offhand_key="raised", weapon_key="cast", weapon_dy=-2),
        comp(body_dx=-1, head_key="b", acc_key="high", offhand_key="raised", weapon_key="cast", weapon_dy=-2, smear=orb_s, smear_dx=8, smear_dy=-20),
        comp(body_dx=-2, head_key="back", acc_key="stream", offhand_key="raised", weapon_key="cast", weapon_dx=-1, weapon_dy=-2, smear=orb_l, smear_dx=6, smear_dy=-21),
        comp(body_dx=-2, head_key="back", acc_key="stream", offhand_key="raised", weapon_key="cast", weapon_dx=-1, weapon_dy=-2, smear=orb_s, smear_dx=7, smear_dy=-20),
        comp(body_dx=-1, body_dy=1, torso_key="squash", head_key="b", acc_key="high", offhand_key="fwd", weapon_key="cast", weapon_dx=1, smear=orb_l, smear_dx=8, smear_dy=-18),
        comp(body_dx=2, head_dx=1, head_key="fwd", torso_key="lunge", legs_key="crouch", acc_key="stream", offhand_key="fwd", offhand_dx=-1, weapon_key="cast", weapon_dx=3, smear=c_burst, smear_dx=9, smear_dy=-18),
        comp(body_dx=1, weapon_dx=2, smear=c_fade, smear_dx=11, smear_dy=-16),
        comp(),
    ], 12, False, 6))

    # 5. HURT (4f, 10fps)
    rows.append(("hurt", [
        comp(),
        tint_hurt(comp(body_dx=-2, head_dx=-1, head_key="back", acc_key="high", offhand_key="raised", offhand_dx=-1, weapon_key="dip", weapon_dx=-1), True),
        tint_hurt(comp(body_dx=-1, body_dy=1, torso_key="squash", head_key="back", acc_key="stream", weapon_key="dip"), False),
        comp(),
    ], 10, False, -1))

    # 6. DEATH (4f, 8fps)
    d2 = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
    draw_shadow(d2, 50, 58, 9, 2)
    paste_layer(d2, cfg["death_kneel"], 42, 46)

    d3 = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
    draw_shadow(d3, 51, 58, 11, 2)
    paste_layer(d3, cfg["death_fallen"], 38, 49)

    rows.append(("death", [
        comp(),
        comp(body_dx=1, body_dy=1, head_dx=1, head_key="fwd", torso_key="squash", legs_key="crouch", acc_key="down", weapon_key="dip", weapon_dy=2),
        d2,
        d3,
    ], 8, False, -1))

    return _pack_rows(cfg["id"], rows)


def build_mob_sheet(cfg: dict) -> tuple[Image.Image, dict]:
    """Assemble 6-clip custom mob sheet (idle 6f, walk 8f, attack01 6f, attack02 6f, hurt 4f, death 4f)."""
    legs_map = cfg["legs"]
    rim = cfg["smear_rim"]
    sw_peak = recolor_smear(SMEAR_SWEEP_PEAK, rim)
    sw_fade = recolor_smear(SMEAR_SWEEP_FADE, rim)
    sl_peak = recolor_smear(SMEAR_SLAM_PEAK, rim)
    sl_fade = recolor_smear(SMEAR_SLAM_FADE, rim)
    torso_off = cfg["torso_off"]
    head_overlap = cfg.get("head_overlap", 1)

    def comp(
        *,
        body_dx: int = 0,
        body_dy: int = 0,
        head_dx: int = 0,
        head_dy: int = 0,
        head_key: str = "a",
        torso_key: str = "neutral",
        legs_key: str = "idle",
        legs_dy: int = 0,
        weapon_key: str | None = "rest",
        weapon_dx: int = 0,
        weapon_dy: int = 0,
        shadow_rx: int = cfg.get("shadow_rx", 8),
        smear: list[str] | None = None,
        smear_dx: int = 0,
        smear_dy: int = 0,
    ) -> Image.Image:
        cx, foot_y = 50, 60
        cell = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
        draw_shadow(cell, cx, foot_y - 2, shadow_rx, 2)
        bx = cx + body_dx
        by = foot_y + body_dy

        if cfg.get("back_layer"):
            bl_grid, bl_ox, bl_oy = cfg["back_layer"]
            paste_layer(cell, bl_grid, bx + bl_ox, by + bl_oy)

        if weapon_key is not None and weapon_key in cfg["weapons"]:
            wg, wox, woy = cfg["weapons"][weapon_key]
            paste_layer(cell, wg, bx + wox + weapon_dx, by + woy + weapon_dy)

        lg = legs_map[legs_key]
        paste_layer(cell, lg, bx - (len(lg[0]) // 2), foot_y - len(lg) + legs_dy)

        tg = cfg["torsos"][torso_key]
        paste_layer(cell, tg, bx - (len(tg[0]) // 2), by - torso_off)

        hg = cfg["heads"][head_key]
        hx = bx - (len(hg[0]) // 2) + head_dx
        hy = by - torso_off - len(hg) + head_overlap + head_dy
        paste_layer(cell, hg, hx, hy)

        if smear is not None:
            paste_layer(cell, smear, cx + smear_dx, foot_y + smear_dy)
        return cell

    rows: list[tuple[str, list[Image.Image], int, bool, int]] = []
    # 0. IDLE (6f)
    rows.append(("idle", [
        comp(head_key="a"),
        comp(head_key="b"),
        comp(body_dy=1, head_key="b", torso_key="squash", weapon_dy=1),
        comp(body_dy=1, head_dy=1, head_key="a", torso_key="squash", weapon_dy=1),
        comp(body_dy=1, head_key="a", torso_key="squash", weapon_dy=1),
        comp(head_key="a"),
    ], 8, True, -1))

    # 1. WALK (8f)
    rows.append(("walk", [
        comp(legs_key="stride_a", weapon_dx=-1),
        comp(body_dy=-1, legs_key="pass_a", legs_dy=-1, head_key="b", weapon_key="dip", weapon_dx=-1),
        comp(body_dy=-1, head_dx=1, head_key="fwd", legs_key="reach_a", legs_dy=-1, weapon_dy=-1),
        comp(body_dy=1, head_dx=1, torso_key="squash", legs_key="crouch", weapon_key="dip", weapon_dx=1, weapon_dy=1),
        comp(legs_key="stride_b", weapon_dx=1),
        comp(body_dy=-1, legs_key="pass_b", legs_dy=-1, head_key="b", weapon_dx=1, weapon_dy=-1),
        comp(body_dy=-1, head_dx=1, head_key="fwd", legs_key="reach_a", legs_dy=-1, weapon_key="dip", weapon_dy=-1),
        comp(body_dy=1, head_dx=1, torso_key="squash", legs_key="crouch", weapon_key="dip", weapon_dx=-1, weapon_dy=1),
    ], 9, True, -1))

    # 2. ATTACK01 (6f, hit=3)
    rows.append(("attack01", [
        comp(),
        comp(body_dx=-1, head_key="back", weapon_key="raised", weapon_dy=-2),
        comp(body_dx=-2, head_key="back", weapon_key="raised", weapon_dx=-1, weapon_dy=-3),
        comp(body_dx=2, body_dy=1, head_dx=1, head_key="fwd", torso_key="lunge", legs_key="crouch", weapon_key=None, smear=sw_peak, smear_dx=-11, smear_dy=-17),
        comp(body_dx=2, body_dy=1, head_dx=1, torso_key="squash", legs_key="crouch", weapon_key="follow", smear=sw_fade, smear_dx=-9, smear_dy=-14),
        comp(body_dx=1, weapon_key="follow"),
    ], 11, False, 3))

    # 3. ATTACK02 (6f, hit=3)
    rows.append(("attack02", [
        comp(body_dy=1, torso_key="squash", legs_key="crouch", weapon_key="dip"),
        comp(body_dy=-4, legs_key="leap", legs_dy=-4, head_key="b", weapon_key="raised", weapon_dy=-2, shadow_rx=5),
        comp(body_dx=1, body_dy=-6, legs_key="leap", legs_dy=-6, head_key="back", weapon_key="raised", weapon_dy=-3, shadow_rx=4),
        comp(body_dx=2, body_dy=1, head_dx=1, head_key="fwd", torso_key="lunge", legs_key="crouch", weapon_key="follow", smear=sl_peak, smear_dx=6, smear_dy=-21),
        comp(body_dx=2, body_dy=1, head_dx=1, torso_key="squash", legs_key="crouch", weapon_key="follow", smear=sl_fade, smear_dx=7, smear_dy=-14),
        comp(body_dx=1, weapon_key="dip"),
    ], 11, False, 3))

    # 4. HURT (4f)
    rows.append(("hurt", [
        comp(),
        tint_hurt(comp(body_dx=-2, head_dx=-1, head_key="back", weapon_key="dip", weapon_dx=-1), True),
        tint_hurt(comp(body_dx=-1, body_dy=1, torso_key="squash", head_key="back", weapon_key="dip"), False),
        comp(),
    ], 10, False, -1))

    # 5. DEATH (4f)
    d2 = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
    draw_shadow(d2, 50, 58, 9, 2)
    paste_layer(d2, cfg["death_kneel"], 42, 47)

    d3 = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
    draw_shadow(d3, 51, 58, 11, 2)
    paste_layer(d3, cfg["death_fallen"], 38, 50)

    rows.append(("death", [
        comp(),
        comp(body_dx=1, body_dy=1, head_dx=1, head_key="fwd", torso_key="squash", legs_key="crouch", weapon_key="dip", weapon_dy=2),
        d2,
        d3,
    ], 8, False, -1))

    return _pack_rows(cfg["id"], rows)


def _pack_rows(actor_id: str, rows: list[tuple[str, list[Image.Image], int, bool, int]]) -> tuple[Image.Image, dict]:
    max_f = max(len(frames) for _, frames, _, _, _ in rows)
    atlas = Image.new("RGBA", (max_f * 100, len(rows) * 100), (0, 0, 0, 0))
    clips_meta: dict[str, dict] = {}
    for r_i, (clip_name, frames, fps, loop, hit_frame) in enumerate(rows):
        for f_i, cell in enumerate(frames):
            atlas.paste(cell, (f_i * 100, r_i * 100))
        entry: dict = {"row": r_i, "frames": len(frames), "fps": fps, "loop": loop}
        if hit_frame >= 0:
            entry["hit_frame"] = hit_frame
        clips_meta[clip_name] = entry

    meta = {
        "texture": f"res://content/rpg/actors/{actor_id}.png",
        "cell": [100, 100],
        "foot_y": 60,
        "center_x": 50,
        "clips": clips_meta,
    }
    return atlas, meta


# =============================================================================
# 1. HERO: SUNSHIELD PALADIN (Resized to full 21px tall!)
# =============================================================================
PALADIN_CFG = {
    "id": "paladin",
    "smear_rim": "Z",
    "legs": make_legs("2", "1"),
    "heads": {
        "a": [
            "...kkkkkk...",
            "..k344432k..",
            ".k34443322k.",
            ".kGYYYGGggk.",
            ".k33kk3kk2k.",
            ".k2333k322k.",
            ".k1222k211k.",
            "..kkkkkkkk..",
        ],
        "b": [
            "...kkkkkk...",
            "..k334442k..",
            ".k33444322k.",
            ".kGGYYYGggk.",
            ".k33kk3kk2k.",
            ".k2333k322k.",
            ".k1222k211k.",
            "..kkkkkkkk..",
        ],
        "fwd": [
            "....kkkkkk..",
            "...k344432k.",
            "..k34443322k",
            "..kGYYYGGggk",
            "..k33kk3kk2k",
            "..k2333k322k",
            "..k1222k211k",
            "...kkkkkkkk.",
        ],
        "back": [
            "..kkkkkk....",
            ".k344432k...",
            "k34443322k..",
            "kGYYYGGggk..",
            "k33kk3kk2k..",
            "k2333k322k..",
            "k1222k211k..",
            ".kkkkkkkk...",
        ],
    },
    "accs": {
        "neutral": (["..kkkk...", ".kRRppk..", "krrRRRRk."], -1, -2),
        "high": (["...kkkk..", "..kRRppk.", ".krrRRRk."], -1, -3),
        "stream": ([".kkkkk...", "krrRRRpk.", ".krrRRRk."], -2, -2),
        "down": ([".........", "..kkkkk..", ".krrRRpk."], -1, -1),
    },
    "torsos": {
        "neutral": [
            ".kkGGkkGGkk.",
            "kGYWWGGWWGYk",
            "kGWWWGWWGWGk",
            "kGWWGGGGWWGk",
            "kGWWWGWWGWGk",
            "kGwWWGGWWwwk",
            ".k11222211k.",
        ],
        "squash": [
            ".kkGGkkGGkk.",
            "kGYWWGGWWGYk",
            "kGWWGGGGWWGk",
            "kGWWWGWWGWGk",
            "kGwWWGGWWwwk",
            ".k11222211k.",
        ],
        "lunge": [
            "..kkGGkkGGkk",
            ".kGYWWGGWWGY",
            ".kGWWGGGGWWG",
            ".kGWWWGWWGWG",
            ".kGwWWGGWWww",
            "..k11222211k",
        ],
    },
    "offhands": {
        "idle": ([".kkkk.", "kGYYGk", "kGWWGk", "kGRWGk", "kGWWGk", "kGWWGk", ".kGGk.", "..kk.."], -9, -10),
        "raised": (["..kkkk", ".kGYYG", "kGWWWG", "kGWRWG", "kGWWWG", ".kGGGk", "..kkk."], -9, -11),
        "fwd": ([".kkk..", "kGYGk.", "kGWGk.", "kGRGk.", "kGWGk.", ".kGk..", "..k..."], -8, -10),
    },
    "weapons": {
        "rest": (["....kkk.", "...kYYYk", "...kYGGk", "...kgggk", "..kLk...", ".kLk....", "klk....."], 4, -16),
        "dip": (["........", ".....kkk", "....kYYY", "....kYGG", "...kLggk", "..kLk...", ".klk...."], 4, -15),
        "raised": ([".kkk....", "kYYYk...", "kYGGk...", "kGGgk...", ".kLk....", ".kLk....", ".k2k....", ".klk...."], 4, -18),
        "cocked": ([".kkk....", "kYYYk...", "kGGYk...", "kggk....", ".kLk....", ".kLk....", ".k2k...."], 4, -18),
        "follow": (["klk......", ".k2k.....", "..kLk....", "...kggk..", "...kGGYk.", "....kkk.."], 4, -9),
        "plant": (["klk.....", ".k2k....", "..kLk...", "..kggk..", "..kGYGk.", "..kYYGk.", "...kkk.."], 5, -10),
        "cast": (["...kkk..", "..kYYYk.", "..kYGGk.", "..kGGgk.", "..kLk...", ".kLk....", "klk....."], 4, -17),
    },
    "death_kneel": [
        "....kkkk........",
        "...krrRRk.......",
        "....kk3443k.....",
        "...k3443322k....",
        "...kGYYGGggk....",
        "...k33kk3kk2k...",
        "..kkGkkkkkGkk...",
        ".kGYYGWWGWWGYk..",
        ".kGWWGWWGWWGk...",
        ".kGWRGWGGGWGk...",
        "..kGGk112211k...",
        "...kkk11kk11k...",
        "......kk..kk....",
    ],
    "death_fallen": [
        ".......................",
        ".....kk..kkkk..........",
        "....k11kkGWWGkkk.......",
        "...k211kGWWG3443k......",
        "..kk211kGWGG33222k.....",
        "..k1122kGWWGkk3kk2k....",
        "...kkkkkGYYk33k322k....",
        "........kkkkk2211kk....",
        "...........krrRRk......",
        "............kkkk.......",
    ],
}

# =============================================================================
# 2. HERO: WOODLAND RANGER (Full 20px tall, curved recurve bow!)
# =============================================================================
RANGER_CFG = {
    "id": "ranger",
    "smear_rim": "V",
    "legs": make_legs("L", "l"),
    "back_layer": (["kWk.", "kWlk", ".kLk", "..kl"], -8, -17),
    "heads": {
        "a": [
            "....kkkkkk...",
            "..kkVVvvvFk..",
            ".kVvvvvvFFFk.",
            "kFvFFFFFFffFk",
            "kFFkkkkkkkFFk",
            ".kFksesseskFk",
            ".kfkdssssdkk.",
            "..kkddddddk..",
        ],
        "b": [
            "....kkkkkk...",
            "..kkvVVvvFk..",
            ".kvVVvvvFFFk.",
            "kFvFFFFFFffFk",
            "kFFkkkkkkkFFk",
            ".kFksesseskFk",
            ".kfkdssssdkk.",
            "..kkddddddk..",
        ],
        "fwd": [
            ".....kkkkkk..",
            "...kkVVvvvFk.",
            "..kVvvvvvFFFk",
            ".kFvFFFFFFffk",
            ".kFFkkkkkkkFk",
            "..kFksessesk.",
            "..kfkdssssdk.",
            "...kkdddddk..",
        ],
        "back": [
            "...kkkkkk....",
            ".kkVVvvvFk...",
            "kVvvvvvFFFk..",
            "kFvFFFFFFffk.",
            "kFFkkkkkkkFk.",
            "kFksesseskFk.",
            "kfkdssssdkk..",
            ".kkddddddk...",
        ],
    },
    "accs": {
        "neutral": ([".kk.", "kVFk"], 8, -1),
        "high": ([".kk.", "kVFk"], 8, -2),
        "stream": (["kk..", "Vkk."], 9, -1),
        "down": (["....", ".kFk"], 8, 0),
    },
    "torsos": {
        "neutral": [
            ".kkvvFFFvvkk",
            "kFvFFGGFFvFk",
            "kFFlFGGFlFFk",
            "kFffllllffFk",
            "kFffFFFFffFk",
            "kffFFFFFFffk",
            ".kffkkkkffk.",
        ],
        "squash": [
            ".kkvvFFFvvkk",
            "kFvFFGGFFvFk",
            "kFFllllllFFk",
            "kFffFFFFffFk",
            "kffFFFFFFffk",
            ".kffkkkkffk.",
        ],
        "lunge": [
            "..kkvvFFFvvk",
            ".kFvFFGGFFvF",
            ".kFFllllllFF",
            ".kFffFFFFffF",
            ".kffFFFFFFff",
            "..kffkkkkffk",
        ],
    },
    "offhands": {
        "idle": ([".kk.", "kFvk", "kFFk", ".kk."], -8, -9),
        "raised": ([".kk.", "kVvk", "kFFk", ".kk."], -8, -11),
        "fwd": (["kk.", "Fvk", "kk."], -7, -9),
    },
    "weapons": {
        # Curved wooden recurve bow with taut crisp white bowstring!
        "rest": (["..kk..", ".khwk.", "kh.wk.", "kL.wk.", "kL.wk.", "kh.wk.", ".khwk.", "..kk.."], 5, -14),
        "dip": (["..kk..", ".khwk.", "kh.wk.", "kL.wk.", "kh.wk.", ".khwk.", "..kk.."], 5, -13),
        "raised": (["...kk.", "..k34k", ".k342k", "k321k.", "klk...", ".kk..."], 4, -17),
        "cocked": (["..kk..", ".k34k.", "k342k.", "klk...", ".kk..."], 4, -17),
        "follow": (["klk...", ".k23k.", "..k34k", "...kk."], 5, -9),
        "plant": (["klk...", ".k23k.", "..k34k", "..k43k", "...kk."], 5, -10),
        "cast": (["..kkk.", ".khWwk", "kh.Wwk", "kLWwwk", "kL.Wwk", "kh.Wwk", ".khWwk", "..kkk."], 5, -15),
    },
    "death_kneel": [
        "....kkkkkk.....",
        "..kkVVvvvFk....",
        ".kVvvvvvFFFk...",
        ".kFFkkkkkkFk...",
        "..kksdssssk....",
        ".kkFvFFGGFFk...",
        "kFffllllffFk...",
        "kffFFFFFFffk...",
        "..kkLLkkLLk....",
        "...kk..kk......",
    ],
    "death_fallen": [
        "......................",
        "....kk..kkkkk.........",
        "...kLLkkFFFFFkkk......",
        "..kllLkFFGGFvvvFk.....",
        ".kllLLkFFFFFsssdk.....",
        "..kkkkkffFFFddddk.....",
        ".......kkkkkkkkk......",
    ],
}

# =============================================================================
# 3. HERO: ARCANE BATTLEMAGE (Full 22px tall with pointed wizard hat & staff!)
# =============================================================================
MAGE_CFG = {
    "id": "mage",
    "smear_rim": "a",
    "legs": make_legs("U", "u"),
    "heads": {
        "a": [
            ".....kkk.....",
            "....kbBBk....",
            "...kUbBBbk...",
            "..kUUUbbUUk..",
            ".kGGGGGGGGgk.",
            "kkUUkkkkkUUkk",
            ".kmmkCkkCkmmk",
            "..kkkkkkkkkk.",
        ],
        "b": [
            ".....kkk.....",
            "....kBBbk....",
            "...kUbbBBk...",
            "..kUUbbUUUk..",
            ".kGGYYGGGGgk.",
            "kkUUkkkkkUUkk",
            ".kmmkckkckmmk",
            "..kkkkkkkkkk.",
        ],
        "fwd": [
            "......kkk....",
            ".....kbBBk...",
            "....kUbBBbk..",
            "...kUUUbbUUk.",
            "..kGGGGGGGGgk",
            ".kkUUkkkkkUUk",
            "..kmmkCkkCkmk",
            "...kkkkkkkkk.",
        ],
        "back": [
            "....kkk......",
            "...kbBBk.....",
            "..kUbBBbk....",
            ".kUUUbbUUk...",
            "kGGGGGGGGgk..",
            "kkUUkkkkkUUk.",
            ".kmmkCkkCkmmk",
            "..kkkkkkkkkk.",
        ],
    },
    "accs": {
        "neutral": (["kkk", "bBk"], 3, -1),
        "high": ([".kk", "kbB"], 4, -2),
        "stream": (["kkk", "bBk"], 2, -1),
        "down": (["...", "kUk"], 4, 0),
    },
    "torsos": {
        "neutral": [
            ".kkbbGGbbkk.",
            "kBUUUGGUUUBk",
            "kBUUUYGUUUBk",
            "kbuUUGGUUubk",
            "kbuUUGGUUubk",
            "kuuUUGGUUuuk",
            ".kuuGGGGuuk.",
        ],
        "squash": [
            ".kkbbGGbbkk.",
            "kBUUUGGUUUBk",
            "kbuUUGGUUubk",
            "kbuUUGGUUubk",
            "kuuUUGGUUuuk",
            ".kuuGGGGuuk.",
        ],
        "lunge": [
            "..kkbbGGbbkk",
            ".kBUUUGGUUUB",
            ".kbuUUGGUUub",
            ".kbuUUGGUUub",
            ".kuuUUGGUUuu",
            "..kuuGGGGuuk",
        ],
    },
    "offhands": {
        "idle": ([".kk.", "kCck", "kcCk", ".kk."], -8, -11),
        "raised": ([".kk.", "kCCk", "kCck", ".kk."], -8, -14),
        "fwd": (["kk.", "CCk", "kk."], -7, -11),
    },
    "weapons": {
        # Ornate golden crystal staff with glowing cyan orb!
        "rest": (["...kkk.", "..kCCCk", "..kCcck", "...kGk.", "..kLk..", ".kLk...", "klk....", "klk...."], 4, -17),
        "dip": ([".......", "....kkk", "...kCCC", "...kCcc", "...kGk.", "..kLk..", ".klk..."], 4, -16),
        "raised": ([".kkk...", "kCCCk..", "kCcck..", ".kGk...", ".kLk...", ".kLk...", ".klk...", ".klk..."], 4, -19),
        "cocked": ([".kkk...", "kCCCk..", "kcCck..", ".kGk...", ".kLk...", ".klk..."], 4, -19),
        "follow": (["klk......", ".kLk.....", "..kGk....", "...kCcck.", "...kCCCk.", "....kkk.."], 4, -9),
        "plant": (["klk.....", ".kLk....", "..kGk...", "..kCcck.", "..kCCCk.", "...kkk.."], 5, -10),
        "cast": (["...kkk..", "..kCCCk.", "..kCcck.", "..kGGk..", "..kLk...", ".kLk....", "klk....."], 4, -18),
    },
    "death_kneel": [
        ".....kkk.......",
        "...kUbBBbk.....",
        "..kGGGGGGgk....",
        ".kkUUkkkUUkk...",
        "..kmmkckkmk....",
        ".kBUUUGGUUUBk..",
        ".kbuUUGGUUubk..",
        "..kuuGGGGuuk...",
        "...kkUUkkUUk...",
        "....kk..kk.....",
    ],
    "death_fallen": [
        ".......................",
        "....kk..kkkkk..........",
        "...kUUkkUUUUGkkk.......",
        "..kuUUkUUUGGUbBBk......",
        ".kkuUUkUUUGGGGGGgk.....",
        "..kkkkkuuuUGkkckkmk....",
        "........kkkkkkkkkk.....",
    ],
}

# =============================================================================
# 4. MOB: GOBLIN RAIDER (17px tall — agile D1 mob)
# =============================================================================
GOBLIN_CFG = {
    "id": "goblin",
    "smear_rim": "V",
    "torso_off": 8,
    "head_overlap": 1,
    "shadow_rx": 7,
    "legs": make_legs("N", "n"),
    "heads": {
        "a": [
            "...kkkkkk...",
            "..kqqNNNnk..",
            "kkqNNNNNNnkk",
            "knkNkrkkrknk",
            ".kkNNTTNNkk.",
            "..kknnnnk...",
        ],
        "b": [
            "...kkkkkk...",
            "..kqNNNnnk..",
            "kkqNNNNNNnkk",
            "knkNkrkkrknk",
            ".kkNNTTNNkk.",
            "..kknnnnk...",
        ],
        "fwd": [
            "....kkkkkk..",
            "...kqqNNNnk.",
            ".kkqNNNNNNnk",
            "..kNkrkkrknk",
            "...kNNTTNNkk",
            "...kknnnnk..",
        ],
        "back": [
            "..kkkkkk....",
            ".kqqNNNnk...",
            "kqNNNNNNnkk.",
            "knkNkrkkrknk",
            ".kkNNTTNNkk.",
            "..kknnnnk...",
        ],
    },
    "torsos": {
        "neutral": [
            ".kkllNNllkk.",
            "kNLLlNNlLLNk",
            "knlLLllLLlnk",
            ".knllllllnk.",
            "..kknnnnkk..",
        ],
        "squash": [
            ".kkllNNllkk.",
            "kNLLllllLLNk",
            ".knllllllnk.",
            "..kknnnnkk..",
        ],
        "lunge": [
            "..kkllNNllkk",
            ".kNLLllllLLN",
            "..knllllllnk",
            "...kknnnnkk.",
        ],
    },
    "weapons": {
        "rest": (["....kkk.", "...k432k", "...k321k", "..kLk2k.", ".kLk....", "klk....."], 4, -12),
        "dip": ([".......", "....kkk", "...k432", "...k321", "..kLk..", ".klk..."], 4, -11),
        "raised": ([".kkk...", "k432k..", "k321k..", ".kLk...", ".klk..."], 4, -15),
        "follow": (["klk....", ".kLk...", "..k321k", "..k432k", "...kkk."], 4, -7),
    },
    "death_kneel": [
        "...kkkkkk...",
        "..kqqNNNnk..",
        "kkqNNNNNNnkk",
        ".kkNkrkkrkk.",
        "..kNLLllLLk.",
        "...knlllnk..",
        "....kk.kk...",
    ],
    "death_fallen": [
        "....................",
        "...kk..kkkk.........",
        "..kNNkklllNkkk......",
        ".knNNkLLllNNNnk.....",
        "..kkkkknnnkkrkNk....",
        "........kkkkkkk.....",
    ],
}

# =============================================================================
# 5. MOB: IRONHIDE ORC BRUTE (21px tall — D2/D3 heavy bruiser with iron pauldron & axe!)
# =============================================================================
ORC_CFG = {
    "id": "orc",
    "smear_rim": "Z",
    "torso_off": 10,
    "head_overlap": 1,
    "shadow_rx": 9,
    "legs": make_legs("N", "n"),
    "heads": {
        "a": [
            "...kkkkkkk...",
            "..kqqNNNNnk..",
            ".kqNNNNNNNnk.",
            "knkNkrkkrkNnk",
            ".kkNTNNNNTNk.",
            ".kknTTnnTTnk.",
            "..kkkkkkkkk..",
        ],
        "b": [
            "...kkkkkkk...",
            "..kqNNNNnnk..",
            ".kqNNNNNNNnk.",
            "knkNkrkkrkNnk",
            ".kkNTNNNNTNk.",
            ".kknTTnnTTnk.",
            "..kkkkkkkkk..",
        ],
        "fwd": [
            "....kkkkkkk..",
            "...kqqNNNNnk.",
            "..kqNNNNNNNnk",
            ".knkNkrkkrkNk",
            "..kNTNNNNTNk.",
            "..knTTnnTTnk.",
            "...kkkkkkkk..",
        ],
        "back": [
            "..kkkkkkk....",
            ".kqqNNNNnk...",
            "kqNNNNNNNnk..",
            "knkNkrkkrkNnk",
            ".kkNTNNNNTNk.",
            ".kknTTnnTTnk.",
            "..kkkkkkkkk..",
        ],
    },
    "torsos": {
        "neutral": [
            "kk343kNNkllkk",
            "k2321kLLlNNNk",
            "k121kLLLlNNnk",
            ".kNklLLLllNnk",
            ".knkllllllnnk",
            "..kknnnnnnkk.",
        ],
        "squash": [
            "kk343kNNkllkk",
            "k2321kLLlNNNk",
            ".kNklLLLllNnk",
            ".knkllllllnnk",
            "..kknnnnnnkk.",
        ],
        "lunge": [
            ".kk343kNNkllk",
            ".k2321kLLlNNN",
            "..kNklLLLllNn",
            "..knkllllllnn",
            "...kknnnnnnkk",
        ],
    },
    "weapons": {
        # Heavy notched Orc battle-axe
        "rest": (["...kkkk..", "..k4432k.", "..k4321k.", "..k321k..", "..kLk....", ".kLk.....", "klk......"], 5, -16),
        "dip": ([".........", "....kkkk.", "...k4432k", "...k321k.", "..kLk....", ".klk....."], 5, -15),
        "raised": ([".kkkk....", "k4432k...", "k4321k...", ".kLk.....", ".kLk.....", ".klk....."], 4, -18),
        "follow": (["klk......", ".kLk.....", "..k321k..", "..k4321k.", "...kkkk.."], 5, -9),
    },
    "death_kneel": [
        "...kkkkkkk...",
        "..kqqNNNNnk..",
        ".kqNNNNNNNnk.",
        ".kkNkrkkrkk..",
        "kk343kLLlNNk.",
        "k121kllllnnk.",
        "..kkNNkkNNk..",
        "...kk..kk....",
    ],
    "death_fallen": [
        "........................",
        "....kk..kkkkk...........",
        "...kNNkk343LLkkk........",
        "..knNNk121lLLNNNnk......",
        ".kknNNkllllNNkrkNnk.....",
        "..kkkkknnnnNNTTnnnk.....",
        ".........kkkkkkkkk......",
    ],
}

# =============================================================================
# 6. MOB: BLOOD FIEND (21px tall — D3/D4 crimson abyssal stalker with glowing eyes & blood claws!)
# =============================================================================
BLOOD_CFG = {
    "id": "blood_monster",
    "smear_rim": "X",
    "torso_off": 10,
    "head_overlap": 1,
    "shadow_rx": 8,
    "legs": make_legs("M", "m"),
    "heads": {
        "a": [
            "..kk...kk..",
            ".kXxkkkXxk.",
            ".kXxxxxxXk.",
            "kMxxkYkYxxk",
            "kMMxxkxkxxk",
            ".kMmTkmkTmk",
            "..kkkkkkkk.",
        ],
        "b": [
            "..kk...kk..",
            ".kxXkkkxXk.",
            ".kXxxxxxXk.",
            "kMxxkOkOxxk",
            "kMMxxkxkxxk",
            ".kMmTkmkTmk",
            "..kkkkkkkk.",
        ],
        "fwd": [
            "...kk...kk.",
            "..kXxkkkXxk",
            "..kXxxxxxXk",
            ".kMxxkYkYxk",
            ".kMMxxkxkxk",
            "..kMmTkmkTk",
            "...kkkkkkk.",
        ],
        "back": [
            ".kk...kk...",
            "kXxkkkXxk..",
            "kXxxxxxXk..",
            "kMxxkYkYxxk",
            "kMMxxkxkxxk",
            ".kMmTkmkTmk",
            "..kkkkkkkk.",
        ],
    },
    "torsos": {
        "neutral": [
            ".kkXXmmXXkk.",
            "kXxxMMMMxxXk",
            "kMxxmXXmxxMk",
            "kMMmMxxMmMMk",
            "kmmMMMMMMmmk",
            ".kmmkkkkmmk.",
        ],
        "squash": [
            ".kkXXmmXXkk.",
            "kXxxMMMMxxXk",
            "kMMmMxxMmMMk",
            "kmmMMMMMMmmk",
            ".kmmkkkkmmk.",
        ],
        "lunge": [
            "..kkXXmmXXkk",
            ".kXxxMMMMxxX",
            ".kMMmMxxMmMM",
            ".kmmMMMMMMmm",
            "..kmmkkkkmmk",
        ],
    },
    "weapons": {
        # Jagged crimson blood-scythe claw
        "rest": (["...kkk..", "..kXXxk.", ".kXxMMk.", "..kMMk..", ".kMk....", "kmk....."], 5, -15),
        "dip": (["........", "...kkk..", "..kXXxk.", "..kXxMk.", ".kMk....", "kmk....."], 5, -14),
        "raised": ([".kkk....", "kXXxk...", "kXxMk...", ".kMk....", ".kmk...."], 4, -18),
        "follow": (["kmk.....", ".kMk....", "..kXxMk.", "..kXXxk.", "...kkk.."], 5, -9),
    },
    "death_kneel": [
        "..kk...kk..",
        ".kXxkkkXxk.",
        "kMxxkYkYxxk",
        ".kMmTkmkTmk",
        "kXxxMMMMxxk",
        ".kmmMMMMmmk",
        "..kkMMkkMMk",
        "...kk..kk..",
    ],
    "death_fallen": [
        ".......................",
        "....kk..kkkkk..........",
        "...kMMkkXxxMMkkk.......",
        "..kmMMkMMmMxxXxxk......",
        ".kkmMMkmmMMxxkYxk......",
        "..kkkkkmmmMMMMmmk......",
        "........kkkkkkkk.......",
    ],
}

# =============================================================================
# 7. MOB: ABYSSAL DEMON OVERLORD (24px tall! Towering horned D4 boss & demon!)
# =============================================================================
DEMON_CFG = {
    "id": "demon",
    "smear_rim": "O",
    "torso_off": 11,
    "head_overlap": 1,
    "shadow_rx": 10,
    "legs": make_legs("M", "m"),
    "back_layer": (["kk..........kk", "kMk........kMk", "kmmk......kmmk", ".kmmk....kmmk.", "..kk......kk.."], -7, -18),
    "heads": {
        "a": [
            "kk.........kk",
            "kTk..kkk..kTk",
            ".kTkkXxXkkTk.",
            "..kkXxxxXkk..",
            "..kMxkOkOxMk.",
            "..kMMxxxxMMk.",
            "..kmmTmmTmmk.",
            "...kkkkkkkk..",
        ],
        "b": [
            "kk.........kk",
            "kTk..kkk..kTk",
            ".kTkkxXxkkTk.",
            "..kkXxxxXkk..",
            "..kMxkYkYxMk.",
            "..kMMxxxxMMk.",
            "..kmmTmmTmmk.",
            "...kkkkkkkk..",
        ],
        "fwd": [
            ".kk.........k",
            ".kTk..kkk..kT",
            "..kTkkXxXkkTk",
            "...kXxxxXkk..",
            "...kMxkOkOxMk",
            "...kMMxxxxMMk",
            "...kmmTmmTmmk",
            "....kkkkkkkk.",
        ],
        "back": [
            "k.........kk.",
            "Tk..kkk..kTk.",
            "kTkkXxXkkTk..",
            ".kkXxxxXkk...",
            ".kMxkOkOxMk..",
            ".kMMxxxxMMk..",
            ".kmmTmmTmmk..",
            "..kkkkkkkk...",
        ],
    },
    "torsos": {
        "neutral": [
            "kkMMkkOOkkMMkk",
            "kMxxMOYYOMxxMk",
            "kMxxmOOOOmmxMk",
            "kMMmmMxxMmmMMk",
            "kmmMMmMMmMMmmk",
            ".kmmGGGGGGmmk.",
            "..kmmkkkkmmk..",
        ],
        "squash": [
            "kkMMkkOOkkMMkk",
            "kMxxMOYYOMxxMk",
            "kMMmmMxxMmmMMk",
            "kmmMMmMMmMMmmk",
            ".kmmGGGGGGmmk.",
            "..kmmkkkkmmk..",
        ],
        "lunge": [
            ".kkMMkkOOkkMMk",
            ".kMxxMOYYOMxxM",
            ".kMMmmMxxMmmMM",
            ".kmmMMmMMmMMmm",
            "..kmmGGGGGGmmk",
            "...kmmkkkkmmk.",
        ],
    },
    "weapons": {
        # Massive blazing abyssal greatsword!
        "rest": ([".....kkk.", "....kOYOk", "...kOxOOk", "..kMxOOk.", "..kMMOk..", ".kGGk....", "kLk......"], 6, -19),
        "dip": ([".........", ".....kkk.", "....kOYOk", "...kMxOOk", "..kGGk...", ".kLk....."], 6, -17),
        "raised": ([".kkk.....", "kOYOk....", "kOxOOk...", "kMxOOk...", ".kGGk....", ".kLk.....", ".klk....."], 5, -22),
        "follow": (["kLk......", ".kGGk....", "..kMxOOk.", "...kOxOOk", "...kOYOk.", "....kkk.."], 6, -10),
    },
    "death_kneel": [
        "kk.........kk",
        ".kTkkXxXkkTk.",
        "..kMxkOkOxMk.",
        "..kmmTmmTmmk.",
        ".kMxxMOYYOMxk",
        ".kmmGGGGGGmmk",
        "..kkMMkkMMk..",
        "...kk..kk....",
    ],
    "death_fallen": [
        "..........................",
        "....kk..kkkkkk............",
        "...kMMkkMxxMOYkkk.........",
        "..kmMMkMMmmMxxXxxTk.......",
        ".kkmMMkmmGGGGxxkOxTk......",
        "..kkkkkmmmmmMMMTTTTk......",
        "..........kkkkkkkkk.......",
    ],
}


def build_all_unified_actors() -> dict[str, tuple[Image.Image, dict]]:
    out: dict[str, tuple[Image.Image, dict]] = {}
    for cfg in (PALADIN_CFG, RANGER_CFG, MAGE_CFG):
        out[cfg["id"]] = build_humanoid_hero(cfg)
    for cfg in (GOBLIN_CFG, ORC_CFG, BLOOD_CFG, DEMON_CFG):
        out[cfg["id"]] = build_mob_sheet(cfg)
    return out


def render_showcase(actors: dict[str, tuple[Image.Image, dict]], artifact_dir: Path) -> None:
    """Render 4x unified lineup + animated GIF of all 3 Heroes & 4 Mobs!"""
    order = ["paladin", "ranger", "mage", "goblin", "orc", "blood_monster", "demon"]
    labels = ["Paladin", "Ranger", "Mage", "Goblin", "Orc Brute", "Blood Fiend", "Demon Boss"]
    colors = ["#ffe07d", "#9ee37d", "#89e8ff", "#b5d468", "#e8b468", "#ff7a8a", "#ff9f5a"]

    # 1. Static 4x full cast lineup on same ground line
    w, h = 248, 60
    card = Image.new("RGBA", (w, h), "#202733")
    d = ImageDraw.Draw(card)
    d.rectangle((0, 42, w, h), fill="#445c40")
    d.line([(0, 42), (w, 42)], fill="#7ca362")
    d.line([(106, 12), (106, 42)], fill="#394456")

    xs = [18, 52, 86, 124, 158, 192, 228]
    for idx, aid in enumerate(order):
        atlas = actors[aid][0]
        crop = atlas.crop((22, 24, 78, 66))
        card.alpha_composite(crop, (xs[idx] - 28, 8))

    big = card.resize((w * 4, h * 4), Image.Resampling.NEAREST)
    bd = ImageDraw.Draw(big)
    bd.text((16, 10), "KRONOS 100% UNIFIED CUSTOM CAST (4x) - 3 HEROES (20-22px) + 4 MOBS (17-24px)", fill="#ffe07d")
    for idx, (lbl, col) in enumerate(zip(labels, colors)):
        bd.text((xs[idx] * 4 - len(lbl) * 3, 214), lbl, fill=col)
    big.save(artifact_dir / "unified_cast_showcase_4x.png")

    # 2. Animated 4x GIF showing ALL 7 characters walking + swinging simultaneously!
    gif_frames: list[Image.Image] = []
    timeline = [("IDLE", 0, i) for i in range(6)] + [("WALK (8f)", 1, i) for i in range(8)] + [("ATTACK (6f)", 2, i) for i in range(6)] + [("LEAP SLAM (6f)", 3, i) for i in range(6)]
    for phase, row, f_i in timeline:
        fr = Image.new("RGBA", (w, h), "#202733")
        fd = ImageDraw.Draw(fr)
        fd.rectangle((0, 42, w, h), fill="#445c40")
        fd.line([(0, 42), (w, 42)], fill="#7ca362")
        for idx, aid in enumerate(order):
            atlas = actors[aid][0]
            crop = atlas.crop((f_i * 100 + 20, row * 100 + 20, f_i * 100 + 82, row * 100 + 66))
            fr.alpha_composite(crop, (xs[idx] - 30, 4))
        b = fr.resize((w * 4, h * 4), Image.Resampling.NEAREST)
        bd2 = ImageDraw.Draw(b)
        bd2.text((16, 10), f"UNIFIED CAST MOTION: {phase}", fill="#ffe07d")
        for idx, (lbl, col) in enumerate(zip(labels, colors)):
            bd2.text((xs[idx] * 4 - len(lbl) * 3, 214), lbl, fill=col)
        gif_frames.append(b.convert("P", palette=Image.Palette.ADAPTIVE))

    gif_frames[0].save(
        artifact_dir / "unified_cast_anim_4x.gif",
        save_all=True,
        append_images=gif_frames[1:],
        duration=100,
        loop=0,
        disposal=2,
    )
    print("Saved unified_cast_showcase_4x.png and unified_cast_anim_4x.gif")


if __name__ == "__main__":
    OUT_ACTORS.mkdir(parents=True, exist_ok=True)
    actors = build_all_unified_actors()
    for aid, (img, _) in actors.items():
        p = OUT_ACTORS / f"{aid}.png"
        img.save(p)
        print(f"  {aid}.png: {img.size[0]}x{img.size[1]} ({p.stat().st_size} bytes)")
    art = Path(r"C:\Users\netne\.gemini\antigravity\brain\6951abe0-6269-4537-9153-4f82d9b577dd")
    if art.exists():
        render_showcase(actors, art)
