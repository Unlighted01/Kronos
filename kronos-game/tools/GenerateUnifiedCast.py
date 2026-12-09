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
def build_humanoid_hero(cfg: dict, bake_equipment: bool = False) -> tuple[Image.Image, dict]:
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
    base_wx, base_wy = cfg.get("hand_w", (5, -10))
    base_ox, base_oy = cfg.get("hand_o", (-6, -7))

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
    ) -> tuple[Image.Image, dict]:
        cx, foot_y = 50, 60
        cell = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
        draw_shadow(cell, cx, foot_y - 2, shadow_rx, 2)

        bx = cx + body_dx
        by = foot_y + body_dy

        # Optional back cloak/quiver behind torso
        if cfg.get("back_layer"):
            bl_grid, bl_ox, bl_oy = cfg["back_layer"]
            paste_layer(cell, bl_grid, bx + bl_ox, by + bl_oy)

        # Weapon layer (only baked when bake_equipment=True; modular paper-doll renders dynamically!)
        if bake_equipment and weapon_key is not None and weapon_key in cfg["weapons"]:
            wg, wox, woy = cfg["weapons"][weapon_key]
            paste_layer(cell, wg, bx + wox + weapon_dx, by + woy + weapon_dy)

        # Legs (grounded at foot_y)
        lg = legs_map[legs_key]
        paste_layer(cell, lg, bx - 5, foot_y - len(lg) + legs_dy)

        # Torso (7px tall, sits cleanly above legs at by - 10)
        tg = cfg["torsos"][torso_key]
        paste_layer(cell, tg, bx - (len(tg[0]) // 2), by - 10)

        # Offhand (only baked when bake_equipment=True; Paladin Sunshield rendered modularly!)
        if bake_equipment and offhand_key is not None and offhand_key in cfg["offhands"]:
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

        sock = {
            "w": [weapon_key or "", base_wx + body_dx + weapon_dx, base_wy + body_dy + weapon_dy],
            "o": [offhand_key or "", base_ox + body_dx + offhand_dx, base_oy + body_dy + offhand_dy],
        }
        return cell, sock

    def tint_frame(ft: tuple[Image.Image, dict], strong: bool) -> tuple[Image.Image, dict]:
        return tint_hurt(ft[0], strong), ft[1]

    rows: list[tuple[str, list[tuple[Image.Image, dict]], int, bool, int]] = []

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
        tint_frame(comp(body_dx=-2, head_dx=-1, head_key="back", acc_key="high", offhand_key="raised", offhand_dx=-1, weapon_key="dip", weapon_dx=-1), True),
        tint_frame(comp(body_dx=-1, body_dy=1, torso_key="squash", head_key="back", acc_key="stream", weapon_key="dip"), False),
        comp(),
    ], 10, False, -1))

    # 6. DEATH (4f, 8fps)
    d2 = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
    draw_shadow(d2, 50, 58, 9, 2)
    paste_layer(d2, cfg["death_kneel"], 42, 46)

    d3 = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
    draw_shadow(d3, 51, 58, 11, 2)
    paste_layer(d3, cfg["death_fallen"], 38, 49)

    hidden_sock = {"w": ["", 0, 0], "o": ["", 0, 0]}
    rows.append(("death", [
        comp(),
        comp(body_dx=1, body_dy=1, head_dx=1, head_key="fwd", torso_key="squash", legs_key="crouch", acc_key="down", weapon_key="dip", weapon_dy=2),
        (d2, hidden_sock),
        (d3, hidden_sock),
    ], 8, False, -1))

    return _pack_rows(cfg["id"], rows)


def build_mob_sheet(cfg: dict, bake_equipment: bool = False) -> tuple[Image.Image, dict]:
    """Assemble 6-clip custom mob sheet (idle 6f, walk 8f, attack01 6f, attack02 6f, hurt 4f, death 4f)."""
    legs_map = cfg["legs"]
    rim = cfg["smear_rim"]
    sw_peak = recolor_smear(SMEAR_SWEEP_PEAK, rim)
    sw_fade = recolor_smear(SMEAR_SWEEP_FADE, rim)
    sl_peak = recolor_smear(SMEAR_SLAM_PEAK, rim)
    sl_fade = recolor_smear(SMEAR_SLAM_FADE, rim)
    torso_off = cfg["torso_off"]
    head_overlap = cfg.get("head_overlap", 1)
    base_wx, base_wy = cfg.get("hand_w", (5, -9))
    base_ox, base_oy = cfg.get("hand_o", (-6, -7))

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
        offhand_key: str | None = "idle",
        offhand_dx: int = 0,
        offhand_dy: int = 0,
        shadow_rx: int = cfg.get("shadow_rx", 8),
        smear: list[str] | None = None,
        smear_dx: int = 0,
        smear_dy: int = 0,
    ) -> tuple[Image.Image, dict]:
        cx, foot_y = 50, 60
        cell = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
        draw_shadow(cell, cx, foot_y - 2, shadow_rx, 2)
        bx = cx + body_dx
        by = foot_y + body_dy

        if cfg.get("back_layer"):
            bl_grid, bl_ox, bl_oy = cfg["back_layer"]
            paste_layer(cell, bl_grid, bx + bl_ox, by + bl_oy)

        if bake_equipment and weapon_key is not None and weapon_key in cfg["weapons"]:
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

        sock = {
            "w": [weapon_key or "", base_wx + body_dx + weapon_dx, base_wy + body_dy + weapon_dy],
            "o": [offhand_key or "", base_ox + body_dx + offhand_dx, base_oy + body_dy + offhand_dy],
        }
        return cell, sock

    def tint_frame(ft: tuple[Image.Image, dict], strong: bool) -> tuple[Image.Image, dict]:
        return tint_hurt(ft[0], strong), ft[1]

    rows: list[tuple[str, list[tuple[Image.Image, dict]], int, bool, int]] = []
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
        tint_frame(comp(body_dx=-2, head_dx=-1, head_key="back", weapon_key="dip", weapon_dx=-1), True),
        tint_frame(comp(body_dx=-1, body_dy=1, torso_key="squash", head_key="back", weapon_key="dip"), False),
        comp(),
    ], 10, False, -1))

    # 5. DEATH (4f)
    d2 = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
    draw_shadow(d2, 50, 58, 9, 2)
    paste_layer(d2, cfg["death_kneel"], 42, 47)

    d3 = Image.new("RGBA", (100, 100), (0, 0, 0, 0))
    draw_shadow(d3, 51, 58, 11, 2)
    paste_layer(d3, cfg["death_fallen"], 38, 50)

    hidden_sock = {"w": ["", 0, 0], "o": ["", 0, 0]}
    rows.append(("death", [
        comp(),
        comp(body_dx=1, body_dy=1, head_dx=1, head_key="fwd", torso_key="squash", legs_key="crouch", weapon_key="dip", weapon_dy=2),
        (d2, hidden_sock),
        (d3, hidden_sock),
    ], 8, False, -1))

    return _pack_rows(cfg["id"], rows)


def _pack_rows(actor_id: str, rows: list[tuple[str, list[tuple[Image.Image, dict]], int, bool, int]]) -> tuple[Image.Image, dict]:
    max_f = max(len(frames) for _, frames, _, _, _ in rows)
    atlas = Image.new("RGBA", (max_f * 100, len(rows) * 100), (0, 0, 0, 0))
    clips_meta: dict[str, dict] = {}
    for r_i, (clip_name, frames, fps, loop, hit_frame) in enumerate(rows):
        sockets: list[dict] = []
        for f_i, (cell, sock) in enumerate(frames):
            atlas.paste(cell, (f_i * 100, r_i * 100))
            sockets.append(sock)
        entry: dict = {"row": r_i, "frames": len(frames), "fps": fps, "loop": loop, "sockets": sockets}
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
    "hand_w": (5, -7),
    "hand_o": (-6, -6),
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
    "hand_w": (6, -10),
    "hand_o": (-7, -8),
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
    "hand_w": (6, -10),
    "hand_o": (-6, -8),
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
    "hand_w": (7, -12),
    "hand_o": (-8, -10),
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


# =============================================================================
# MODULAR PAPER-DOLL EQUIPMENT ATLAS (Heroes + Mobs, packed into 1 equipment.png!)
# Each pose stores (pixel_grid, (anchor_x, anchor_y)) where anchor is the hand grip pixel.
# =============================================================================
EQUIPMENT_SPECS: dict[str, dict] = {
    # --- HERO OFFHAND (Paladin exclusive; Ranger & Mage have NO shield!) ---
    "paladin_sunshield": {
        "slot": "offhand",
        "poses": {
            "idle": ([
                ".kkkk.",
                "kGYYGk",
                "kGWWGk",
                "kGRWGk",
                "kGWWGk",
                "kGWWGk",
                ".kGGk.",
                "..kk..",
            ], (3, 3)),
            "raised": ([
                "..kkkk",
                ".kGYYG",
                "kGWWWG",
                "kGWRWG",
                "kGWWWG",
                ".kGGGk",
                "..kkk.",
            ], (3, 4)),
            "fwd": ([
                ".kkk..",
                "kGYGk.",
                "kGWGk.",
                "kGRGk.",
                "kGWGk.",
                ".kGk..",
                "..k...",
            ], (2, 3)),
        },
    },

    # --- PALADIN WEAPONS (Steel Starter Mace vs Radiant Golden Sunforged Mace) ---
    "starter_mace": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                "....kkk.",
                "...k343k",
                "...k232k",
                "...k121k",
                "..kLk...",
                ".kLk....",
                "klk.....",
                ".k......",
            ], (1, 6)),
            "dip": ([
                ".....kkk",
                "....k343",
                "....k232",
                "...kL12k",
                "..kLk...",
                ".klk....",
            ], (1, 5)),
            "raised": ([
                ".kkk..",
                "k343k.",
                "k232k.",
                "k121k.",
                ".kLk..",
                ".kLk..",
                ".k2k..",
                ".klk..",
            ], (2, 7)),
            "cocked": ([
                ".kkk..",
                "k343k.",
                "k232k.",
                ".k1k..",
                ".kLk..",
                ".kLk..",
                ".klk..",
            ], (2, 6)),
            "follow": ([
                "klk......",
                ".k2k.....",
                "..kLk....",
                "...k12k..",
                "...k234k.",
                "....kkk..",
            ], (1, 1)),
            "plant": ([
                "klk.....",
                ".k2k....",
                "..kLk...",
                "..k12k..",
                "..k232k.",
                "..k343k.",
                "...kkk..",
            ], (1, 1)),
            "cast": ([
                "...kkk..",
                "..k343k.",
                "..k232k.",
                "..k121k.",
                "..kLk...",
                ".kLk....",
                "klk.....",
            ], (1, 6)),
        },
    },
    "sunforged_mace": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                ".....k...",
                "....kYk..",
                "...kGYGk.",
                "..kYGGYYk",
                "...kGGgk.",
                "..kRk....",
                ".kGk.....",
                "kRk......",
                ".k.......",
            ], (1, 7)),
            "dip": ([
                ".....k...",
                "....kGYk.",
                "...kYGGYk",
                "...kRGGgk",
                "..kGk....",
                ".kRk.....",
            ], (1, 5)),
            "raised": ([
                "..k...",
                ".kYk..",
                "kYGYk.",
                "kGGGYk",
                ".kGGk.",
                ".kRk..",
                ".kGk..",
                ".kRk..",
                "..k...",
            ], (2, 7)),
            "cocked": ([
                "..k...",
                ".kYk..",
                "kYGYk.",
                ".kGGk.",
                ".kRk..",
                ".kGk..",
                ".kRk..",
            ], (2, 6)),
            "follow": ([
                "kRk.......",
                ".kGk......",
                "..kRk.....",
                "...kGGgk..",
                "...kYGGYYk",
                "....kGYGk.",
                ".....kkk..",
            ], (1, 1)),
            "plant": ([
                "kRk......",
                ".kGk.....",
                "..kRk....",
                "..kGGgk..",
                "..kYGGYk.",
                "..kGYYGk.",
                "...kkkk..",
            ], (1, 1)),
            "cast": ([
                "....k....",
                "...kYk...",
                "..kGYGk..",
                "..kYGGYk.",
                "..kGGgk..",
                "..kRk....",
                ".kGk.....",
                "kRk......",
            ], (1, 7)),
        },
    },

    # --- RANGER WEAPONS (Open Curved Recurve Bows — ZERO shield silhouette!) ---
    "starter_bow": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                ".kk......",
                ".kLkk....",
                "..w.khk..",
                "..w..khk.",
                "..w...kLk",
                "..w...khk",
                "..w...kLk",
                "..w...khk",
                "..w..khk.",
                "..w.khk..",
                ".kLkk....",
                ".kk......",
            ], (3, 6)),
            "dip": ([
                ".kk.....",
                ".kLkk...",
                "..w.khk.",
                "..w..kLk",
                "..w..khk",
                "..w..kLk",
                "..w.khk.",
                ".kLkk...",
                ".kk.....",
            ], (2, 5)),
            "raised": ([
                "..kk.....",
                "..kLkk...",
                "...w.khk.",
                "...w..kLk",
                "...w..khk",
                "...w..kLk",
                "...w.khk.",
                "..kLkk...",
                "..kk.....",
            ], (3, 6)),
            "cocked": ([
                ".kk......",
                ".kLkk....",
                "..w.khk..",
                "..w..khk.",
                "..w...kLk",
                "..w...khk",
                "..w..khk.",
                ".kLkk....",
                ".kk......",
            ], (3, 5)),
            "follow": ([
                ".kk.....",
                ".kLkk...",
                "..w.khk.",
                "..w..kLk",
                "..w..khk",
                "..w.khk.",
                ".kLkk...",
                ".kk.....",
            ], (2, 4)),
            "plant": ([
                ".kk.....",
                ".kLkk...",
                "..w.khk.",
                "..w..kLk",
                "..w..khk",
                "..w.khk.",
                ".kLkk...",
                ".kk.....",
            ], (2, 4)),
            "cast": ([
                ".kk.........",
                ".kLkk.......",
                "..w.khk.....",
                "..w..khk....",
                "..w...kLk...",
                "kkWLLhLLkYYk",
                "..w...kLk...",
                "..w..khk....",
                "..w.khk.....",
                ".kLkk.......",
                ".kk.........",
            ], (3, 5)),
        },
    },
    "whisperwood_bow": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                ".kGk.....",
                ".kVkk....",
                "..W.kFk..",
                "..W..kVk.",
                "..W...kFk",
                "..W...kGk",
                "..W...kYk",
                "..W...kGk",
                "..W...kFk",
                "..W..kVk.",
                "..W.kFk..",
                ".kVkk....",
                ".kGk.....",
            ], (3, 6)),
            "dip": ([
                ".kGk....",
                ".kVkk...",
                "..W.kFk.",
                "..W..kVk",
                "..W..kGk",
                "..W..kVk",
                "..W.kFk.",
                ".kVkk...",
                ".kGk....",
            ], (2, 5)),
            "raised": ([
                "..kGk....",
                "..kVkk...",
                "...W.kFk.",
                "...W..kVk",
                "...W..kGk",
                "...W..kVk",
                "...W.kFk.",
                "..kVkk...",
                "..kGk....",
            ], (3, 6)),
            "cocked": ([
                ".kGk.....",
                ".kVkk....",
                "..W.kFk..",
                "..W..kVk.",
                "..W...kGk",
                "..W...kYk",
                "..W..kVk.",
                ".kVkk....",
                ".kGk.....",
            ], (3, 5)),
            "follow": ([
                ".kGk....",
                ".kVkk...",
                "..W.kFk.",
                "..W..kGk",
                "..W..kVk",
                "..W.kFk.",
                ".kVkk...",
                ".kGk....",
            ], (2, 4)),
            "plant": ([
                ".kGk....",
                ".kVkk...",
                "..W.kFk.",
                "..W..kGk",
                "..W..kVk",
                "..W.kFk.",
                ".kVkk...",
                ".kGk....",
            ], (2, 4)),
            "cast": ([
                ".kGk.........",
                ".kVkk........",
                "..W.kFk......",
                "..W..kVk.....",
                "..W...kFk....",
                "kkCVVVVGkCVVk",
                "..W...kFk....",
                "..W..kVk.....",
                "..W.kFk......",
                ".kVkk........",
                ".kGk.........",
            ], (3, 5)),
        },
    },

    # --- MAGE WEAPONS (Tall Wizard Staves — Apprentice Oak vs Azure Focus Archmage Staff) ---
    "starter_staff": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                ".kkk.",
                "kGYYk",
                "kggGk",
                ".kLk.",
                ".khk.",
                ".kLk.",
                ".kLk.",
                ".kLk.",
                ".kLk.",
                ".klk.",
                ".kLk.",
                ".klk.",
                ".klk.",
                "..k..",
            ], (2, 8)),
            "dip": ([
                "..kkk",
                ".kGYY",
                ".kggG",
                ".kLk.",
                ".kLk.",
                ".kLk.",
                ".kLk.",
                ".klk.",
                ".klk.",
                ".klk.",
                "..k..",
            ], (2, 6)),
            "raised": ([
                ".kkk.",
                "kGYYk",
                "kggGk",
                ".kLk.",
                ".khk.",
                ".kLk.",
                ".kLk.",
                ".kLk.",
                ".klk.",
                ".klk.",
                ".klk.",
                ".klk.",
                "..k..",
            ], (2, 10)),
            "cocked": ([
                ".kkk.",
                "kGYYk",
                "kggGk",
                ".kLk.",
                ".kLk.",
                ".kLk.",
                ".klk.",
                ".klk.",
                ".klk.",
                "..k..",
            ], (2, 8)),
            "follow": ([
                "klk.........",
                ".kLk........",
                "..kLk.......",
                "...kLk......",
                "....kggGk...",
                "....kGYYk...",
                ".....kkk....",
            ], (1, 1)),
            "plant": ([
                "klk......",
                ".kLk.....",
                "..kLk....",
                "..kLk....",
                "..kggGk..",
                "..kGYYk..",
                "...kkk...",
            ], (1, 1)),
            "cast": ([
                "..kkk.",
                ".kGYYk",
                ".kYGGk",
                "..kLk.",
                "..khk.",
                ".kLk..",
                ".kLk..",
                ".kLk..",
                ".klk..",
                "klk...",
                ".k....",
            ], (2, 7)),
        },
    },
    "azure_focus_staff": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                ".k...k.",
                "kGkCkGk",
                "kGCCCGk",
                ".kGcGk.",
                "..kGk..",
                "..kUk..",
                "..kbk..",
                "..kUk..",
                "..kGk..",
                "..kUk..",
                "..kbk..",
                "..kUk..",
                "..kuk..",
                "..kGk..",
                "..kuk..",
                "...k...",
            ], (3, 9)),
            "dip": ([
                "..k...k",
                ".kGkCkG",
                ".kGCCCG",
                "..kGcGk",
                "..kGk..",
                "..kUk..",
                "..kbk..",
                "..kUk..",
                "..kGk..",
                "..kuk..",
                "..kuk..",
                "...k...",
            ], (3, 7)),
            "raised": ([
                ".k...k.",
                "kGkCkGk",
                "kGCCCGk",
                ".kGcGk.",
                "..kGk..",
                "..kUk..",
                "..kbk..",
                "..kUk..",
                "..kGk..",
                "..kUk..",
                "..kuk..",
                "..kuk..",
                "..kGk..",
                "...k...",
            ], (3, 11)),
            "cocked": ([
                ".k...k.",
                "kGkCkGk",
                "kGCCCGk",
                ".kGcGk.",
                "..kGk..",
                "..kUk..",
                "..kUk..",
                "..kuk..",
                "..kuk..",
                "...k...",
            ], (3, 8)),
            "follow": ([
                "kuk..........",
                ".kUk.........",
                "..kGk........",
                "...kUk.......",
                "....kGcGk....",
                "....kGCCCGk..",
                ".....kGkCkGk.",
                "......k...k..",
            ], (1, 1)),
            "plant": ([
                "kuk.......",
                ".kUk......",
                "..kGk.....",
                "..kUk.....",
                "..kGcGk...",
                "..kGCCCGk.",
                "...kGkCk..",
            ], (1, 1)),
            "cast": ([
                "..k...k.",
                ".kGkCkGk",
                ".kGCCCGk",
                "..kGcGk.",
                "..kGGk..",
                "..kUk...",
                ".kbk....",
                ".kUk....",
                ".kGk....",
                "kuk.....",
                ".k......",
            ], (2, 8)),
        },
    },

    # --- CIVILIAN WALKING STAFF / MALLET ---
    "civilian_tool": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                ".kkk.",
                "khLhk",
                ".kLk.",
                ".kLk.",
                ".klk.",
                ".kLk.",
                ".klk.",
                ".klk.",
                "..k..",
            ], (2, 5)),
            "dip": ([
                "..kkk",
                ".khLh",
                ".kLk.",
                ".klk.",
                ".klk.",
                ".klk.",
            ], (2, 4)),
            "raised": ([
                ".kkk.",
                "khLhk",
                ".kLk.",
                ".kLk.",
                ".klk.",
                ".klk.",
                "..k..",
            ], (2, 6)),
            "follow": ([
                "klk....",
                ".kLk...",
                "..khLhk",
                "...kkk.",
            ], (1, 1)),
        },
    },

    # --- MOB WEAPONS: GOBLINS (Swappable Dagger & Spiked Club!) ---
    "goblin_dagger": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                "....kk.",
                "...k43k",
                "..k432k",
                "..k321k",
                ".kGk...",
                "klk....",
            ], (1, 5)),
            "dip": ([
                ".....kk",
                "....k43",
                "...k321",
                "..kGk..",
                ".klk...",
            ], (1, 4)),
            "raised": ([
                ".kk...",
                "k43k..",
                "k432k.",
                "k321k.",
                ".kGk..",
                ".klk..",
            ], (2, 5)),
            "follow": ([
                "klk....",
                ".kGk...",
                "..k321k",
                "..k432k",
                "...k43k",
                "....kk.",
            ], (1, 1)),
        },
    },
    "goblin_club": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                "...k4k.",
                "..khLhk",
                ".k4LLLk",
                "..kLL4k",
                ".kLk...",
                "klk....",
                ".k.....",
            ], (1, 5)),
            "dip": ([
                "....k4k",
                "...khLh",
                "..k4LLk",
                "..kLk..",
                ".klk...",
            ], (1, 4)),
            "raised": ([
                ".k4k..",
                "khLhk.",
                "k4LL4k",
                ".kLLk.",
                ".kLk..",
                ".klk..",
            ], (2, 5)),
            "follow": ([
                "klk....",
                ".kLk...",
                "..kLL4k",
                "..k4LLk",
                "...khLk",
                "....k4k",
            ], (1, 1)),
        },
    },

    # --- MOB WEAPONS: ORCS (Heavy Battle-Axe & Brutal Iron Cleaver) ---
    "orc_axe": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                "...kkkk..",
                "..k4432k.",
                "..k4321k.",
                "..k321k..",
                "..kLk....",
                ".kLk.....",
                "klk......",
                ".k.......",
            ], (1, 6)),
            "dip": ([
                "....kkkk.",
                "...k4432k",
                "...k321k.",
                "..kLk....",
                ".klk.....",
            ], (1, 4)),
            "raised": ([
                ".kkkk..",
                "k4432k.",
                "k4321k.",
                ".kLk...",
                ".kLk...",
                ".klk...",
                "..k....",
            ], (2, 5)),
            "follow": ([
                "klk......",
                ".kLk.....",
                "..k321k..",
                "..k4321k.",
                "...kkkk..",
            ], (1, 1)),
        },
    },
    "orc_cleaver": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                "....kkk.",
                "...k443k",
                "..k4332k",
                "..k3221k",
                ".k221k..",
                ".kRk....",
                "krk.....",
                ".k......",
            ], (1, 6)),
            "dip": ([
                ".....kkk",
                "....k443",
                "...k4321",
                "..k321k.",
                ".kRk....",
                "krk.....",
            ], (1, 5)),
            "raised": ([
                ".kkk..",
                "k443k.",
                "k432k.",
                "k321k.",
                ".kRk..",
                ".krk..",
                "..k...",
            ], (2, 5)),
            "follow": ([
                "krk......",
                ".kRk.....",
                "..k221k..",
                "..k3221k.",
                "...k443k.",
                "....kkk..",
            ], (1, 1)),
        },
    },

    # --- MOB WEAPON: BLOOD FIEND (Jagged Glowing Crimson Scythe) ---
    "blood_scythe": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                "..kkkk..",
                ".kXXXxk.",
                "kXxkMxk.",
                ".kk.kMk.",
                "...kMk..",
                "..kMk...",
                ".kmk....",
                "kmk.....",
            ], (1, 7)),
            "dip": ([
                "...kkkk.",
                "..kXXXxk",
                ".kXxkMxk",
                "...kMk..",
                "..kMk...",
                ".kmk....",
            ], (1, 5)),
            "raised": ([
                ".kkkk..",
                "kXXXxk.",
                "kXxkMk.",
                ".kk.kMk",
                "....kMk",
                "...kmk.",
                "...kmk.",
            ], (4, 6)),
            "follow": ([
                "kmk......",
                ".kMk.....",
                "..kMk....",
                "...kXxMk.",
                "...kXXXxk",
                "....kkkk.",
            ], (1, 1)),
        },
    },

    # --- MOB WEAPONS: DEMONS & DEMON OVERLORD BOSS ---
    "demon_greatsword": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                "......kk.",
                ".....kOYk",
                "....kOxOk",
                "...kMxOOk",
                "..kMMOOk.",
                ".kGGk....",
                "kLk......",
                ".k.......",
            ], (1, 6)),
            "dip": ([
                "......kk.",
                ".....kOYk",
                "....kMxOk",
                "...kMMOk.",
                "..kGGk...",
                ".kLk.....",
            ], (1, 5)),
            "raised": ([
                ".kk....",
                "kOYk...",
                "kOxOk..",
                "kMxOOk.",
                "kMMOk..",
                "kGGk...",
                ".kLk...",
                ".klk...",
            ], (2, 7)),
            "follow": ([
                "kLk.......",
                ".kGGk.....",
                "..kMMOOk..",
                "...kMxOOk.",
                "....kOxOk.",
                "....kOYk..",
                ".....kk...",
            ], (1, 1)),
        },
    },
    "demon_boss_blade": {
        "slot": "weapon",
        "poses": {
            "rest": ([
                ".......kk.",
                "......kYYk",
                ".....kYOYk",
                "....kXOYYk",
                "...kMxOOk.",
                "..kMMXOk..",
                "kGkGGkGk..",
                ".kRk......",
                "kRk.......",
            ], (1, 8)),
            "dip": ([
                ".......kk.",
                "......kYYk",
                ".....kXOOk",
                "....kMxOOk",
                "..kGkGGk..",
                ".kRk......",
            ], (1, 5)),
            "raised": ([
                "..kk....",
                ".kYYk...",
                ".kYOYk..",
                "kXOYYk..",
                "kMxOOk..",
                "kGkGGkGk",
                "..kRk...",
                "..kRk...",
                "...k....",
            ], (3, 7)),
            "follow": ([
                "kRk........",
                ".kGkGGk....",
                "..kMMXOk...",
                "...kMxOOk..",
                "....kXOYYk.",
                ".....kYOYk.",
                "......kYYk.",
                ".......kk..",
            ], (1, 1)),
        },
    },
}


def build_equipment_atlas() -> tuple[Image.Image, dict]:
    """Pack all modular weapon & offhand poses into ONE crisp equipment.png atlas (1 ContentCatalog slot!)."""
    rendered: list[tuple[str, str, dict[str, tuple[Image.Image, tuple[int, int]]]]] = []
    pad = 2
    row_widths: list[int] = []
    row_heights: list[int] = []
    for item_id, spec in EQUIPMENT_SPECS.items():
        poses_im: dict[str, tuple[Image.Image, tuple[int, int]]] = {}
        rw = 0
        rh = 0
        for pname, (grid, anchor) in spec["poses"].items():
            im = render_grid(grid)
            poses_im[pname] = (im, anchor)
            rw += im.width + pad
            rh = max(rh, im.height)
        rendered.append((item_id, str(spec["slot"]), poses_im))
        row_widths.append(max(1, rw))
        row_heights.append(max(1, rh))

    atlas_w = max(row_widths)
    atlas_h = sum(h + pad for h in row_heights)
    atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    items_meta: dict[str, dict] = {}
    y = 0
    for (item_id, slot, poses_im), rh in zip(rendered, row_heights):
        x = 0
        poses_meta: dict[str, dict] = {}
        for pname, (im, anchor) in poses_im.items():
            atlas.paste(im, (x, y))
            poses_meta[pname] = {
                "rect": [x, y, im.width, im.height],
                "anchor": [anchor[0], anchor[1]],
            }
            x += im.width + pad
        items_meta[item_id] = {"slot": slot, "poses": poses_meta}
        y += rh + pad

    meta = {
        "texture": "res://content/rpg/equipment.png",
        "items": items_meta,
    }
    return atlas, meta


def _composite_modular_frame(
    body_atlas: Image.Image,
    actor_meta: dict,
    clip_name: str,
    frame_idx: int,
    equip_atlas: Image.Image,
    equip_meta: dict,
    weapon_id: str = "",
    offhand_id: str = "",
) -> Image.Image:
    """Composite a single 100x100 frame + modular weapon/offhand using the exact SpriteActor socket math."""
    cinfo = actor_meta["clips"][clip_name]
    row = int(cinfo["row"])
    cell = body_atlas.crop((frame_idx * 100, row * 100, (frame_idx + 1) * 100, (row + 1) * 100)).copy()
    sockets = cinfo.get("sockets", [])
    if frame_idx >= len(sockets):
        return cell
    sock = sockets[frame_idx]
    cx, foot_y = int(actor_meta["center_x"]), int(actor_meta["foot_y"])
    items = equip_meta.get("items", {})
    for key, item_id, fallback in (("o", offhand_id, "idle"), ("w", weapon_id, "rest")):
        if not item_id or item_id not in items:
            continue
        s = sock.get(key)
        if not s or not s[0]:
            continue
        pose = s[0]
        poses = items[item_id]["poses"]
        pmeta = poses.get(pose) or poses.get(fallback)
        if not pmeta:
            continue
        rx, ry, rw, rh = pmeta["rect"]
        ax, ay = pmeta["anchor"]
        piece = equip_atlas.crop((rx, ry, rx + rw, ry + rh))
        cell.alpha_composite(piece, (cx + int(s[1]) - ax, foot_y + int(s[2]) - ay))
    return cell


def build_all_unified_actors(bake_equipment: bool = False) -> dict[str, tuple[Image.Image, dict]]:
    out: dict[str, tuple[Image.Image, dict]] = {}
    for cfg in (PALADIN_CFG, RANGER_CFG, MAGE_CFG):
        out[cfg["id"]] = build_humanoid_hero(cfg, bake_equipment=bake_equipment)
    for cfg in (GOBLIN_CFG, ORC_CFG, BLOOD_CFG, DEMON_CFG):
        out[cfg["id"]] = build_mob_sheet(cfg, bake_equipment=bake_equipment)
    return out


def render_showcase(
    actors: dict[str, tuple[Image.Image, dict]],
    artifact_dir: Path,
    equip_atlas: Image.Image | None = None,
    equip_meta: dict | None = None,
) -> None:
    """Render 4x modular paper-doll lineup showing Starter vs Shop Hero gear + Mob weapon variants!"""
    if equip_atlas is None or equip_meta is None:
        equip_atlas, equip_meta = build_equipment_atlas()

    # Showcase 1: Heroes Starter vs Shop Upgraded + All Mob Modular Weapons
    slots = [
        ("paladin", "starter_mace", "paladin_sunshield", "PAL Starter", "#cdd7e3"),
        ("paladin", "sunforged_mace", "paladin_sunshield", "PAL Sunforged", "#ffe07d"),
        ("ranger", "starter_bow", "", "RNG Starter", "#c98b55"),
        ("ranger", "whisperwood_bow", "", "RNG Whisper", "#9ee37d"),
        ("mage", "starter_staff", "", "MAG Starter", "#edb83e"),
        ("mage", "azure_focus_staff", "", "MAG Azure", "#89e8ff"),
        ("goblin", "goblin_dagger", "", "GOB Dagger", "#b5d468"),
        ("goblin", "goblin_club", "", "GOB Club", "#d4b468"),
        ("orc", "orc_axe", "", "ORC Axe", "#e8b468"),
        ("orc", "orc_cleaver", "", "ORC Cleaver", "#e88468"),
        ("blood_monster", "blood_scythe", "", "BLD Scythe", "#ff7a8a"),
        ("demon", "demon_greatsword", "", "DMN Sword", "#ff9f5a"),
        ("demon", "demon_boss_blade", "", "BOSS Blade", "#ff5a5a"),
    ]
    step_x = 34
    w = step_x * len(slots) + 16
    h = 62
    card = Image.new("RGBA", (w, h), "#202733")
    d = ImageDraw.Draw(card)
    d.rectangle((0, 44, w, h), fill="#445c40")
    d.line([(0, 44), (w, 44)], fill="#7ca362")
    # Divider between Heroes (0..5) and Mobs (6..12)
    div_x = 8 + 6 * step_x
    d.line([(div_x, 12), (div_x, 44)], fill="#394456")

    for idx, (aid, wid, oid, _lbl, _col) in enumerate(slots):
        body_img, meta = actors[aid]
        comp_cell = _composite_modular_frame(body_img, meta, "idle", 0, equip_atlas, equip_meta, wid, oid)
        crop = comp_cell.crop((26, 22, 74, 66))
        cx_card = 8 + idx * step_x + step_x // 2
        card.alpha_composite(crop, (cx_card - 24, 6))

    big = card.resize((w * 3, h * 3), Image.Resampling.NEAREST)
    bd = ImageDraw.Draw(big)
    bd.text((12, 8), "KRONOS MODULAR PAPER-DOLL SYSTEM (3x) - HERO STARTER VS SHOP + MOB WEAPON VARIANTS", fill="#ffe07d")
    for idx, (_aid, _wid, _oid, lbl, col) in enumerate(slots):
        cx_card = (8 + idx * step_x + step_x // 2) * 3
        bd.text((cx_card - len(lbl) * 3, 166), lbl, fill=col)
    big.save(artifact_dir / "paperdoll_weapons_3x.png")
    print("Saved paperdoll_weapons_3x.png")


if __name__ == "__main__":
    OUT_ACTORS.mkdir(parents=True, exist_ok=True)
    actors = build_all_unified_actors()
    equip_img, equip_meta = build_equipment_atlas()
    for aid, (img, _) in actors.items():
        p = OUT_ACTORS / f"{aid}.png"
        img.save(p)
        print(f"  {aid}.png: {img.size[0]}x{img.size[1]} ({p.stat().st_size} bytes)")
    art = Path(r"C:\Users\netne\.gemini\antigravity\brain\6951abe0-6269-4537-9153-4f82d9b577dd")
    if art.exists():
        render_showcase(actors, art, equip_img, equip_meta)
