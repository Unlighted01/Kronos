"""Check the carried wallets and summarize the continuous campaign samples."""
import csv
import json
import sys
from pathlib import Path


def summarize(folder, name):
    rows = [json.loads(line) for line in (folder / (name + ".jsonl")).read_text().splitlines()]
    progress = 0
    for number, row in enumerate(rows, 1):
        if number > 1 and row["opening"] != rows[number - 2]["closing"]:
            raise ValueError(f"{name} wallet discontinuity at {number}")
        if row["outcome"] not in ("wipe", "victory") or row["attempt"] != number:
            raise ValueError(f"{name} unknown result at {number}")
        progress += int(row["outcome"] == "victory" and not row["ob"])
        if row["progress"] != progress:
            raise ValueError(f"{name} bad stage progress at {number}")
        grant = row.get("grant", {})
        if any(not 0 <= row["pre"][key] <= value + grant.get(key, 0) for key, value in row["opening"].items()):
            raise ValueError(f"{name} invalid spending at {number}")
    split = next(i + 1 for i, row in enumerate(rows) if row["progress"] == 20)
    for phase, group in [("campaign", rows[:split]), ("postgame", rows[split:])]:
        if not group:
            continue
        end = group[-1]
        metrics = dict(route=name, seed=end["seed"], phase=phase, attempts=len(group),
                       wins=sum(r["outcome"] == "victory" for r in group),
                       outbreaks=sum(r["ob"] for r in group),
                       deaths=sum(r["deaths"] for r in group),
                       enhancements=sum(a.startswith("enhance ") for r in group for a in r["actions"]),
                       lessons=sum(a.startswith("mentor ") for r in group for a in r["actions"]),
                       wards=sum(r.get("ward", False) for r in group),
                       potions_bought=sum(a.endswith("_potion") for r in group for a in r["actions"]),
                       bench_level=int(end["reserve"][0]) if end["reserve"] else "",
                       cottage=end["cottage"], tavern=end["tavern"])
        for key in ("gold", "wood", "stone"):
            fees = sum(r.get("fee", {}).get(key, 0) for r in group)
            grants = sum(r.get("grant", {}).get(key, 0) for r in group)
            spent = fees + grants + sum(r["opening"][key] - r["pre"][key] for r in group)
            income = fees + sum(r["closing"][key] - r["pre"][key] for r in group)
            balance = end["closing"][key]
            if group[0]["opening"][key] + grants + income - spent != balance:
                raise ValueError(f"{name} ledger mismatch for {key}")
            metrics.update({key + "_grants": grants, key + "_spent": spent, key + "_net_raid": income, key + "_left": balance})
        yield metrics


if __name__ == "__main__":
    root = Path(sys.argv[1])
    data = [result for route in sys.argv[2:] for result in summarize(root, route)]
    with (root / "ledger.csv").open("w", newline="", encoding="utf8") as output:
        writer = csv.DictWriter(output, fieldnames=list(data[0]))
        writer.writeheader()
        writer.writerows(data)
