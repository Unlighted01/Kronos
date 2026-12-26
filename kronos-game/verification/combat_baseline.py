"""Run the real combat loop twice and publish only validated, identical samples."""
import argparse
import csv
from concurrent.futures import ThreadPoolExecutor
import itertools
import json
import os
from pathlib import Path
import statistics
import subprocess
import uuid

GAME = Path(__file__).resolve().parents[1]
PARTY = {"paladin", "mage", "assassin", "ranger"}


CAMPAIGN = {
    "goblin_forest": ("goblin_crown_shard", "wild_herb", (3, 4, 5, 6, 6, 8)),
    "orc_highlands": ("warlord_horn", "iron_ore", (3, 4, 5, 6, 6, 8)),
    "blood_caverns": ("blood_heart", "blood_crystal", (3, 4, 5, 5, 5, 6)),
    "demon_wastes": ("overlord_core", "obsidian_ore", (3, 4, 4, 5, 5, 6)),
}
CAMPAIGN_GEAR = ("t2", "t3")
DEFAULT_GEAR = ("starter", "t2")
LOADOUTS = ("starter", "body", "three", "four", "t2", "mixed", "t3")


def run(args):
    root = Path(os.environ["TEMP"]) / ("kronos-test-" + uuid.uuid4().hex)
    print("Isolated combat run", root, flush=True)
    command = [args.godot, "--headless", "--path", str(GAME), "--log-file",
               str(root.with_suffix(".log")), "--script", "res://verification/CombatBaseline.gd",
               "--", f"--test-root={root}", f"--profile-root={root / 'profile'}",
               "--gear=" + ",".join(args.gear), *[f"--seed={s}" for s in args.seeds]]
    if getattr(args, "campaign_region", 0):
        command.append(f"--campaign-region={args.campaign_region}")
    if getattr(args, "progression", False):
        command.append("--progression")
    log = root.with_suffix(".console")
    with log.open("wb") as output:
        proc = subprocess.Popen(command, stdout=output, stderr=subprocess.STDOUT)
        try:
            code = proc.wait(timeout=args.timeout)
        except subprocess.TimeoutExpired:
            if proc.poll() is None:
                subprocess.run(["taskkill", "/PID", str(proc.pid), "/T", "/F"], check=True)
                proc.wait(timeout=10)
            raise SystemExit(f"Timeout. See {log}")
    text = log.read_text(encoding="utf8", errors="replace")
    if code or "ERROR:" in text or f"COMBAT_BASELINE {(16 if '--progression' in command else 6) * len(args.gear) * len(args.seeds)}" not in text.splitlines():
        raise SystemExit(f"Incomplete run. See {log}")
    return root


def valid_mana(h):
    sources = [h[key] for key in ("hit_mana", "tank_mana", "party_kill_mana", "potion_mana", "regen_mana")]
    return (min(sources) >= 0 and sum(sources) == h["mana_gained"]
            and h["skill_cost"] > 0 and h["mana_spent"] == h["casts"] * h["skill_cost"]
            and 0 <= h["opening_mp"] <= int(h["skill_cost"] * 0.35 + 0.5)
            and 0 <= h["closing_mp"] <= h["closing_max_mp"]
            and h["opening_mp"] + h["mana_gained"] + h["level_mana"] - h["mana_spent"] == h["closing_mp"])


def valid_triggers(h):
    groups = ("basic", "finisher", "skill")
    return (sum(h[k + "_rolls"] for k in groups) == h["rolls"]
            and sum(h[k + "_crits"] for k in groups) == h["crits"]
            and all(0 <= h[k + "_crits"] <= h[k + "_rolls"] for k in groups)
            and h["basic_rolls"] + h["finisher_rolls"] <= h["basic_actions"]
            and h["kill_grants"] <= h["party_kill_mana"] <= 7 * h["kill_grants"]
            and (h["class"] == "assassin" or h["kill_grants"] == 0))


def campaign_run(args):
    def regional(index):
        options = argparse.Namespace(**vars(args))
        options.campaign_region = index
        return run(options)

    with ThreadPoolExecutor(max_workers=4) as pool:
        regions = list(pool.map(regional, range(1, len(CAMPAIGN) + 1)))
    combined = regions[0] / "combined"
    combined.mkdir()
    (combined / "fights.jsonl").write_bytes(b"".join((p / "fights.jsonl").read_bytes() for p in regions))
    return combined


def validate_payout(r):
    trophy, biome, _ = CAMPAIGN[r["region"]]
    win = r["outcome"] == "victory"
    special = r["outbreak"] or r["stage"] == 5
    mats = r["materials"]
    for name, _, _ in CAMPAIGN.values():
        if mats.get(name, 0) != int(win and special and name == trophy):
            raise ValueError(f"Incorrect trophy {name}")
    qty = 3 if r["outbreak"] else (0, 0, 1, 1, 2)[r["stage"] - 1]
    if mats.get(biome, 0) != (qty if win else 0):
        raise ValueError(f"Incorrect biome reward {biome}")
    essence = mats.get("outbreak_essence", 0)
    if (not r["outbreak"] and essence) or (r["outbreak"] and win and essence != 6):
        raise ValueError("Incorrect Outbreak essence")
    if r["gold"] < 0 or r["xp"] < 0 or (win and min(r["gold"], r["xp"]) == 0):
        raise ValueError("Invalid gold or XP")


def read_run(root, seeds, gear=DEFAULT_GEAR, progression=False, campaign=False):
    rows = [json.loads(line) for line in (root / "fights.jsonl").read_text(encoding="utf8").splitlines()]
    stages = [("goblin_forest", i, False) for i in (range(1, 6) if progression else [1, 5])]
    stages.append(("goblin_forest", 1, True))
    if progression:
        stages.extend(("orc_highlands", i, False) for i in (1, 2))
    expected = set(itertools.product(seeds, (1, 6), gear, stages))
    if campaign:
        expected = {(seed, index * 6, loadout, (region, stage, ob))
                    for index, region in enumerate(CAMPAIGN, 1)
                    for seed in seeds for loadout in gear
                    for stage, ob in [(i, False) for i in range(1, 6)] + [(1, True)]}
    for r in rows:
        key = r["seed"], r["level"], r["gear"], (r.get("region", "goblin_forest"), r["stage"], r["outbreak"])
        if key not in expected or r["outcome"] not in ("victory", "wipe"):
            raise ValueError(f"Duplicate, invalid or unfinished encounter {key} in {root}")
        expected.remove(key)
        heroes = list(r["heroes"].values())
        mobs = r["enemies"]
        killed = [m for m in mobs if m["ttk_ticks"] is not None]
        if not all((
            len(heroes) == 4 and {h["class"] for h in heroes} == PARTY,
            0 < r["ticks"] <= 18000 and 0 <= r["edge_ticks"] <= r["ticks"],
            sum(h["damage"] for h in heroes) + r["dot_damage"] == r["damage"] == sum(m["lost"] for m in mobs),
            len(killed) == r["kills"] and all(m["lost"] == m["hp"] for m in killed),
            0 <= r["committed_kills"] <= r["kills"] == r["committed_kills"] + r["cancelled_at_wipe"],
            r["outcome"] == "wipe" or r["cancelled_at_wipe"] == 0,
            all(0 <= m["lost"] <= m["hp"] for m in mobs),
            all(valid_mana(h) and valid_triggers(h) for h in heroes),
            sum(h["potions"] for h in heroes) == r["mp_potions"],
            all(0 <= h["crits"] <= h["rolls"] and h["mana_gained"] >= h["hit_mana"] >= 0
                and (h["casts"] > 0) == (h["first_cast_tick"] >= 0) for h in heroes),
            all(0 <= r[k] <= 3 for k in ("hp_potions", "mp_potions")),
        )):
            raise ValueError(f"Invalid telemetry {key} in {root}")
    if expected:
        raise ValueError(f"Missing encounters {expected}")
    return rows


def write_csv(path, records):
    with path.open("w", encoding="utf8", newline="") as f:
        writer = csv.DictWriter(f, fieldnames=list(records[0]))
        writer.writeheader()
        writer.writerows(records)


def report(roots, seeds, target, gear=DEFAULT_GEAR, progression=False, campaign=False):
    rows = read_run(roots[0], seeds, gear, progression, campaign)
    replay = read_run(roots[1], seeds, gear, progression, campaign)
    if rows != replay:
        first = next(i for i, pair in enumerate(zip(rows, replay), 1) if pair[0] != pair[1])
        raise ValueError(f"Replay differs at encounter {first}")
    fights, heroes, enemies = [], [], []
    for r in rows:
        common = {k: r[k] for k in ("seed", "level", "gear", "stage", "outbreak", "outcome")}
        common["region"] = r.get("region", "goblin_forest")
        seconds = r["ticks"] / 30
        if progression or "peak_mobs" in r:
            cap = CAMPAIGN[common["region"]][2][5 if r["outbreak"] else r["stage"] - 1]
            if campaign:
                validate_payout(r)
            if not 0 < r["peak_mobs"] <= cap or not 0 <= r["max_hit"] <= r["max_burst"]:
                raise ValueError(f"Density or burst violation {common}")
            deaths = sum(h["deaths"] for h in r["heroes"].values())
            if (deaths == len(r["heroes"])) != (r["outcome"] == "wipe"):
                raise ValueError(f"Party outcome mismatch {common}")
            if r["outcome"] == "victory":
                if len(r["enemies"]) != r["committed_kills"]:
                    raise ValueError(f"Unsettled enemy at victory {common}")
                bosses = sum(m["boss"] for m in r["enemies"])
                elites = sum(m["elite"] for m in r["enemies"])
                if bosses != int(r["outbreak"] or r["stage"] == 5) or elites != (3 if r["outbreak"] else (0, 0, 1, 2, 1)[r["stage"] - 1]):
                    raise ValueError(f"Missing or duplicate special spawn {common}")
            for m in r["enemies"]:
                if not 0 <= m["spawn"] <= r["ticks"]:
                    raise ValueError(f"Invalid spawn time {common}")
                if m["ttk_ticks"] is not None and not (m["hits"] > 0 and
                        m["spawn"] <= m["first_hit"] <= m["spawn"] + m["ttk_ticks"] <= r["ticks"]):
                    raise ValueError(f"Invalid combat clock {common}")
        ttks = [m["ttk_ticks"] / 30 for m in r["enemies"] if m["ttk_ticks"] is not None]
        fights.append(dict(common, seconds=round(seconds, 3), team_dps=round(r["damage"] / seconds, 3),
                           kills=r["kills"], committed_kills=r["committed_kills"],
                           cancelled_at_wipe=r["cancelled_at_wipe"], spawned=len(r["enemies"]), damage=r["damage"],
                           dot_damage=r["dot_damage"], median_ttk_s=round(statistics.median(ttks), 3) if ttks else None,
                           deaths=sum(h["deaths"] for h in r["heroes"].values()), hp_potions=r["hp_potions"],
                           mp_potions=r["mp_potions"], edge_s=round(r["edge_ticks"] / 30, 3),
                           longest_damage_gap_s=round(r["longest_damage_gap"] / 30, 3)))
        if "peak_mobs" in r:
            fights[-1].update({k: r[k] for k in ("peak_mobs", "max_hit", "max_burst", "gold")})
        if campaign:
            fights[-1].update(base_xp=r["xp"], gold_per_combat_min=round(60 * r["gold"] / seconds, 2),
                              materials=json.dumps(r["materials"], sort_keys=True))
        for h in r["heroes"].values():
            heroes.append(dict(common, **h, direct_dps=round(h["damage"] / seconds, 3),
                               crit_pct=round(100 * h["crits"] / h["rolls"], 2) if h["rolls"] else None,
                               casts_per_min=round(h["casts"] * 60 / seconds, 3)))
        for idx, mob in enumerate(r["enemies"]):
            contact = None
            if mob["ttk_ticks"] is not None and "first_hit" in mob:
                contact = round((mob["spawn"] + mob["ttk_ticks"] - mob["first_hit"]) / 30, 3)
            enemies.append(dict(common, index=idx, contact_to_kill_s=contact, **mob))
    target.mkdir(parents=True, exist_ok=False)
    (target / "fights.jsonl").write_bytes((roots[0] / "fights.jsonl").read_bytes())
    for name, values in (("fights", fights), ("heroes", heroes), ("enemies", enemies)):
        write_csv(target / (name + ".csv"), values)
    print(f"Verified {len(rows)} encounters and replays in {target}")


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("--godot", required=True)
    parser.add_argument("--seeds", type=int, nargs="+", default=[1, 2, 3, 4, 5])
    parser.add_argument("--timeout", type=int, default=600)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--gear", nargs="+", choices=LOADOUTS, default=DEFAULT_GEAR)
    parser.add_argument("--progression", action="store_true", help="Forest 1-5, Outbreak and Highlands 1-2")
    parser.add_argument("--campaign", action="store_true", help="All four regions with T2 and T3 armor and weapons")
    args = parser.parse_args()
    if args.campaign:
        if args.progression or args.gear != DEFAULT_GEAR:
            parser.error("--campaign defines its own stage and equipment matrix")
        args.gear = CAMPAIGN_GEAR
    if len(set(args.gear)) != len(args.gear):
        parser.error("Use distinct loadouts")
    if args.timeout <= 0 or len(set(args.seeds)) != len(args.seeds) or not all(0 <= s < 2**31 for s in args.seeds):
        parser.error("Use unique nonnegative 31-bit seeds and a positive timeout")
    runner = campaign_run if args.campaign else run
    roots = [runner(args), runner(args)]
    report(roots, args.seeds, args.output or roots[0] / "report", args.gear, args.progression, args.campaign)
