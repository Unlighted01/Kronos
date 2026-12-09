"""Stages Kronos 100% Unified Custom Cast (3 resized 20-22px heroes + 4 custom mobs),
curated Super Pixel Effects Gigapack VFX atlas (vfx.png), upgraded v3 props,
5-band GPU parallax/ground layers, and 16x16 Raven icons into kronos-game/content/rpg/."""
from __future__ import annotations

import io
import json
import sys
import zipfile
from pathlib import Path
from PIL import Image

HERE = Path(__file__).resolve().parent
REPO = HERE.parents[1]
ASSETS = REPO / "Assets" / "Game assets"
VFX_ZIP = Path(r"D:\Downloads\Super Pixel Effects Gigapack (Free Version) v3.3.0.zip")
OUT = REPO / "kronos-game" / "content" / "rpg"

sys.path.insert(0, str(HERE))
from GenerateWorldArt import build_props_atlas, build_world_layers_atlas
from GenerateUnifiedCast import build_all_unified_actors, build_equipment_atlas, render_showcase
from GenerateHeroicPaperDoll import build_heroic_paperdoll_atlas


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


def build_projectile() -> dict:
    """Build a crisp 32x32 unified pixel projectile bolt/arrow."""
    im = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
    px = im.load()
    ink = (24, 20, 37, 255)
    shaft = (138, 86, 56, 255)
    tip_lit = (255, 244, 170, 255)
    tip_mid = (237, 184, 62, 255)
    fletch = (240, 248, 255, 255)
    # Center row y=16, pointing right x=8..24
    for x in range(10, 22):
        px[x, 15] = ink
        px[x, 16] = shaft
        px[x, 17] = ink
    # Glowing arrowhead
    for x, y, c in [
        (21, 14, ink), (22, 14, ink), (23, 15, ink), (24, 15, ink), (25, 16, ink),
        (24, 17, ink), (23, 17, ink), (22, 18, ink), (21, 18, ink),
        (21, 15, tip_mid), (22, 15, tip_lit), (22, 16, tip_lit), (23, 16, tip_lit), (24, 16, tip_lit),
        (21, 17, tip_mid), (22, 17, tip_mid),
    ]:
        px[x, y] = c
    # Crisp white fletching
    for x, y, c in [
        (8, 14, ink), (9, 14, ink), (10, 14, ink),
        (8, 15, fletch), (9, 15, fletch), (9, 16, fletch),
        (8, 17, fletch), (9, 17, fletch),
        (8, 18, ink), (9, 18, ink), (10, 18, ink), (7, 15, ink), (7, 17, ink),
    ]:
        px[x, y] = c
    out_file = OUT / "arrow.png"
    im.save(out_file)
    return {"texture": "res://content/rpg/arrow.png", "size": [32, 32]}


def pack_vfx_atlas() -> dict:
    """Pack 6 curated small spritesheets from Super Pixel Effects Gigapack into ONE vfx.png atlas."""
    specs = [
        ("hit_slash", "directional_impact_001", 20, [16, 16]),
        ("crit_impact", "symmetrical_impact_001", 20, [24, 24]),
        ("death_puff", "stylized_skull_smoke_burst_001", 16, [16, 20]),
        ("sparkle_burst", "round_sparkle_burst_001", 18, [16, 16]),
        ("heal_aura", "spell_heal_001", 18, [32, 46]),
        ("lightning_strike", "lightning_strike_001", 18, [32, 54]),
    ]
    rows: list[tuple[str, Image.Image, int, int, int, int, list[int]]] = []
    with zipfile.ZipFile(VFX_ZIP) as zf:
        names = zf.namelist()
        for vfx_id, folder_key, fps, anchor in specs:
            matches = sorted(
                n for n in names
                if "/spritesheet/" in n and f"/{folder_key}/" in n and "_small_" in n and n.endswith("spritesheet.png")
            )
            assert matches, f"VFX not found in zip: {folder_key}"
            sheet_path = matches[0]
            im = Image.open(io.BytesIO(zf.read(sheet_path))).convert("RGBA")
            sub = sheet_path.replace("/spritesheet/", "/PNG/").replace("/spritesheet.png", "/")
            frame_count = len([n for n in names if n.startswith(sub) and n.endswith(".png")])
            assert frame_count > 0, f"No PNG frames found for {sheet_path}"
            cell_w = im.width // frame_count
            cell_h = im.height
            rows.append((vfx_id, im, cell_w, cell_h, frame_count, fps, anchor))

    atlas_w = max(im.width for _, im, _, _, _, _, _ in rows)
    atlas_h = sum(cell_h + 2 for _, _, _, cell_h, _, _, _ in rows)
    atlas = Image.new("RGBA", (atlas_w, atlas_h), (0, 0, 0, 0))
    items: dict[str, dict] = {}
    y = 0
    for vfx_id, im, cell_w, cell_h, frame_count, fps, anchor in rows:
        atlas.paste(im, (0, y))
        items[vfx_id] = {
            "y": y,
            "cell": [cell_w, cell_h],
            "frames": frame_count,
            "fps": fps,
            "anchor": anchor,
        }
        y += cell_h + 2

    out_file = OUT / "vfx.png"
    atlas.save(out_file)
    return {"texture": "res://content/rpg/vfx.png", "items": items}


def pack_combined_atlas(
    out_name: str,
    ids: list[str],
    built: dict[str, tuple[Image.Image, dict]],
) -> dict[str, dict]:
    """Pack multiple 100x100 actor sheets into ONE shared vertical atlas (1 ContentCatalog slot!)."""
    max_w = max(built[aid][0].width for aid in ids)
    total_h = sum(built[aid][0].height for aid in ids)
    combined = Image.new("RGBA", (max_w, total_h), (0, 0, 0, 0))
    tex_path = f"res://content/rpg/actors/{out_name}"
    result_meta: dict[str, dict] = {}
    row_offset = 0
    for aid in ids:
        img, meta = built[aid]
        combined.paste(img, (0, row_offset * 100))
        shifted_clips: dict[str, dict] = {}
        for cname, cspec in meta["clips"].items():
            entry = dict(cspec)
            entry["row"] = int(cspec["row"]) + row_offset
            shifted_clips[cname] = entry
        result_meta[aid] = {
            "texture": tex_path,
            "cell": meta["cell"],
            "foot_y": meta["foot_y"],
            "center_x": meta["center_x"],
            "clips": shifted_clips,
        }
        row_offset += img.height // 100
    combined.save(OUT / "actors" / out_name)
    return result_meta


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    actors_dir = OUT / "actors"
    actors_dir.mkdir(parents=True, exist_ok=True)

    # Clean up individual actor sheets now that all 3 heroes share heroes.png & all 4 mobs share mobs.png
    for old_p in list(actors_dir.glob("*.png")) + list(actors_dir.glob("*.png.import")):
        if old_p.name not in ("heroes.png", "heroes.png.import", "mobs.png", "mobs.png.import"):
            old_p.unlink()

    built_actors = build_all_unified_actors(bake_equipment=False)
    actors_meta: dict[str, dict] = {}
    actors_meta.update(build_heroic_paperdoll_atlas(actors_dir / "heroes.png"))
    actors_meta.update(pack_combined_atlas("mobs.png", ["goblin", "orc", "blood_monster", "demon"], built_actors))

    equip_img, equip_meta = build_equipment_atlas()
    equip_img.save(OUT / "equipment.png")

    art_dir = Path(r"C:\Users\netne\.gemini\antigravity\brain\6951abe0-6269-4537-9153-4f82d9b577dd")
    if art_dir.exists():
        render_showcase(built_actors, art_dir, equip_img, equip_meta)

    props_img, props_meta = build_props_atlas()
    props_img.save(OUT / "props.png")

    layers_img, layers_meta = build_world_layers_atlas()
    layers_img.save(OUT / "world_layers.png")

    existing_manifest_path = OUT / "manifest.json"
    existing_vfx = None
    if existing_manifest_path.exists():
        try:
            existing_vfx = json.loads(existing_manifest_path.read_text(encoding="utf-8")).get("vfx")
        except Exception:
            existing_vfx = None
    vfx_meta = pack_vfx_atlas() if VFX_ZIP.exists() else existing_vfx
    assert vfx_meta is not None, "vfx.png metadata missing and VFX_ZIP not found"

    manifest = {
        "version": 5,
        "actors": actors_meta,
        "equipment": equip_meta,
        "vfx": vfx_meta,
        "props": props_meta,
        "world_layers": layers_meta,
        "icons": pack_icons(),
        "arrow": build_projectile(),
    }
    (OUT / "manifest.json").write_text(json.dumps(manifest, indent=2), encoding="utf-8")
    print(f"Staged Kronos Unified Cast + Gigapack VFX into {OUT}")
    for p in sorted(OUT.rglob("*.png")):
        im = Image.open(p)
        print(f"  {p.relative_to(OUT)}: {im.size[0]}x{im.size[1]} ({p.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
