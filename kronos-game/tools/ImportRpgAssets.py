"""Stages curated RPG sprite sheets, upgraded v3 props, 3/4 Blacksmith Smithy,
5-band GPU parallax/ground layers, and 16x16 Raven icons into kronos-game/content/rpg/."""
from __future__ import annotations

import json
import sys
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
ASSETS = REPO / "Assets" / "Game assets"
OUT = REPO / "kronos-game" / "content" / "rpg"

sys.path.insert(0, str(HERE))
from GenerateWorldArt import build_props_atlas, build_world_layers_atlas


def pack_actor(actor_id: str, folder: Path, prefix: str, clips_spec: list[tuple[str, str, int, bool, int]]) -> dict:
    """Pack split 100x100 horizontal strips into one row-per-clip atlas."""
    rows: list[tuple[str, Image.Image, int, int, bool, int]] = []
    max_frames = 0
    foot_y = 0
    centers: list[float] = []

    for clip_name, suffix, fps, loop, hit_frame in clips_spec:
        src_path = folder / f"{prefix}_{suffix}.png"
        sheet = Image.open(src_path).convert("RGBA")
        assert sheet.height == 100 and sheet.width % 100 == 0, f"Unexpected cell size in {src_path}: {sheet.size}"
        frames = sheet.width // 100
        max_frames = max(max_frames, frames)
        if clip_name == "idle":
            for i in range(frames):
                bbox = sheet.crop((i * 100, 0, (i + 1) * 100, 100)).getbbox()
                if bbox:
                    foot_y = max(foot_y, bbox[3])
                    centers.append((bbox[0] + bbox[2]) * 0.5)
        rows.append((clip_name, sheet, frames, fps, loop, hit_frame))

    atlas = Image.new("RGBA", (max_frames * 100, len(rows) * 100), (0, 0, 0, 0))
    clip_meta: dict[str, dict] = {}
    for row_idx, (clip_name, sheet, frames, fps, loop, hit_frame) in enumerate(rows):
        atlas.paste(sheet, (0, row_idx * 100))
        entry = {"row": row_idx, "frames": frames, "fps": fps, "loop": loop}
        if hit_frame >= 0:
            entry["hit_frame"] = hit_frame
        clip_meta[clip_name] = entry

    out_file = OUT / "actors" / f"{actor_id}.png"
    out_file.parent.mkdir(parents=True, exist_ok=True)
    atlas.save(out_file)
    center_x = round(sum(centers) / len(centers)) if centers else 50
    return {
        "texture": f"res://content/rpg/actors/{actor_id}.png",
        "cell": [100, 100],
        "foot_y": foot_y,
        "center_x": center_x,
        "clips": clip_meta,
    }


def pack_icons() -> dict:
    """Extract curated 16x16 Raven Fantasy Icons into one compact horizontal strip."""
    sheet = Image.open(ASSETS / "Free - Raven Fantasy Icons" / "Full Spritesheet" / "16x16.png").convert("RGBA")
    picks = [
        ("heart", 2, 41),
        ("sword", 14, 41),
        ("shield", 7, 41),
        ("wood", 9, 12),
        ("stone", 0, 13),
        ("gold", 2, 8),
        ("cottage", 2, 2),
        ("hammer", 13, 7),
        ("skull", 0, 14),
        ("star", 11, 0),
    ]
    strip = Image.new("RGBA", (len(picks) * 16, 16), (0, 0, 0, 0))
    mapping: dict[str, list[int]] = {}
    for idx, (name, col, row) in enumerate(picks):
        cell = sheet.crop((col * 16, row * 16, (col + 1) * 16, (row + 1) * 16))
        strip.paste(cell, (idx * 16, 0))
        mapping[name] = [idx * 16, 0, 16, 16]

    out_file = OUT / "icons.png"
    strip.save(out_file)
    return {"texture": "res://content/rpg/icons.png", "items": mapping}


def copy_projectile() -> dict:
    pack1 = ASSETS / "Tiny RPG Character Asset Pack 01 v2.0 -Free Soldier&Orc"
    src = pack1 / "Arrow(Projectile)" / "Arrow01(32x32).png"
    img = Image.open(src).convert("RGBA")
    out_file = OUT / "arrow.png"
    img.save(out_file)
    return {"texture": "res://content/rpg/arrow.png", "size": [img.width, img.height]}


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    pack1 = ASSETS / "Tiny RPG Character Asset Pack 01 v2.0 -Free Soldier&Orc" / "Characters(100x100 split)"
    pack2 = ASSETS / "Tiny RPG Character Asset Pack 02 -Free Demon_A&Blood Monster_A" / "Characters(100x100 split)"

    actors = {
        "soldier": pack_actor(
            "soldier",
            pack1 / "Soldier" / "Soldier",
            "Soldier",
            [
                ("idle", "Idle", 8, True, -1),
                ("walk", "Walk", 10, True, -1),
                ("attack01", "Attack01", 12, False, 3),
                ("attack02", "Attack02", 12, False, 3),
                ("attack03", "Attack03", 12, False, 6),
                ("hurt", "Hurt", 10, False, -1),
                ("death", "Death", 8, False, -1),
            ],
        ),
        "orc": pack_actor(
            "orc",
            pack1 / "Orc" / "Orc",
            "Orc",
            [
                ("idle", "Idle", 8, True, -1),
                ("walk", "Walk", 9, True, -1),
                ("attack01", "Attack01", 11, False, 3),
                ("attack02", "Attack02", 11, False, 3),
                ("hurt", "Hurt", 10, False, -1),
                ("death", "Death", 8, False, -1),
            ],
        ),
        "blood_monster": pack_actor(
            "blood_monster",
            pack2 / "Blood Monster_A" / "Blood Monster_A",
            "Blood Monster_A",
            [
                ("idle", "Idle", 8, True, -1),
                ("walk", "Walk", 9, True, -1),
                ("attack01", "Attack01", 11, False, 4),
                ("attack02", "Attack02", 11, False, 4),
                ("hurt", "Hurt", 10, False, -1),
                ("death", "Death", 8, False, -1),
            ],
        ),
        "demon": pack_actor(
            "demon",
            pack2 / "Demon_A" / "Demon_A",
            "Demon_A",
            [
                ("idle", "Idle", 8, True, -1),
                ("walk", "Walk", 9, True, -1),
                ("attack01", "Attack01", 11, False, 4),
                ("attack02", "Attack02", 11, False, 4),
                ("hurt", "Hurt", 10, False, -1),
                ("death", "Death", 8, False, -1),
            ],
        ),
    }

    props_img, props_meta = build_props_atlas()
    props_img.save(OUT / "props.png")

    layers_img, layers_meta = build_world_layers_atlas()
    layers_img.save(OUT / "world_layers.png")

    manifest = {
        "version": 3,
        "actors": actors,
        "props": props_meta,
        "world_layers": layers_meta,
        "icons": pack_icons(),
        "arrow": copy_projectile(),
    }
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"Staged RPG v3 assets into {OUT}")
    for p in sorted(OUT.rglob("*.png")):
        im = Image.open(p)
        print(f"  {p.relative_to(OUT)}: {im.size[0]}x{im.size[1]} ({p.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
