"""Compare validated campaign captures with the same seeds and loadouts."""
import argparse
import json
from pathlib import Path
from statistics import median

from combat_baseline import CAMPAIGN, CAMPAIGN_GEAR, read_run, write_csv


def summarize(rows):
    wins = [r for r in rows if r["outcome"] == "victory"]

    def typical(value):
        return round(median(map(value, wins)), 2) if wins else None

    def living(r):
        return [h["class"] for h in r["heroes"].values() if not h["deaths"]]

    return dict(wins=len(wins), trials=len(rows),
                deaths=sum(h["deaths"] for r in rows for h in r["heroes"].values()),
                solo_paladin=sum(living(r) == ["paladin"] for r in wins),
                gold=typical(lambda r: r["gold"]), xp=typical(lambda r: r["xp"]),
                seconds=typical(lambda r: r["ticks"] / 30),
                gold_per_min=typical(lambda r: 1800 * r["gold"] / r["ticks"]),
                all_attempts_per_min=round(1800 * sum(r["gold"] for r in rows) / sum(r["ticks"] for r in rows), 2))


def compare(before, after):
    def read(folder):
        seeds = sorted({json.loads(line)["seed"] for line in (folder / "fights.jsonl").read_text().splitlines()})
        return seeds, read_run(folder, seeds, CAMPAIGN_GEAR, False, True)

    seeds, old = read(before)
    other, new = read(after)
    if seeds != other:
        raise ValueError("Seed sets differ")
    table = []
    warnings = []
    for region in CAMPAIGN:
        for gear in CAMPAIGN_GEAR:
            last = {}
            for stage in range(1, 7):
                row = dict(region=region, gear=gear, stage=stage if stage < 6 else "OB")
                for label, data in [("before", old), ("after", new)]:
                    values = summarize([r for r in data if r["region"] == region and r["gear"] == gear
                                        and (6 if r["outbreak"] else r["stage"]) == stage])
                    row.update({label + "_" + key: v for key, v in values.items()})
                for key in ("after_gold", "after_xp", "after_gold_per_min"):
                    if row[key] is None or (last.get(key) is not None and last[key] >= row[key]):
                        warnings.append((region, gear, stage, key, last.get(key), row[key]))
                last = row
                table.append(row)
    write_csv(after / "comparison.csv", table)
    for region in CAMPAIGN:
        for name, data in [("before", old), ("after", new)]:
            result = summarize([r for r in data if r["region"] == region])
            print(region, name, {k: result[k] for k in ("wins", "deaths", "solo_paladin")})
    print("Median progression warnings", warnings)


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("before", type=Path)
    parser.add_argument("after", type=Path)
    args = parser.parse_args()
    compare(args.before, args.after)
