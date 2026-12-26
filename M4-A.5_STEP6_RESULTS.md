# M4-A.5 Step 6 — Equipment and progression

## What changed

The original starter outfit fills one armor slot. Full T2 fills five and activates a set bonus. To make intermediate purchases more useful, some T2 power now comes from individual pieces. The same five items still grant the same total curated stats. The five-piece bonus still requires five matching, class-compatible slots. Prices, unlocks, weapons, encounter tuning, starter gear and T3 remain unchanged. No partial set effects were added.

| Class | Remaining T2 completion reward | Total contributions of the full curated set |
|---|---|---|
| Paladin | 6 armor | 94 HP, 110 armor, 62 MR, 2 ATK |
| Ranger | 4% speed and 4% crit | 37 HP, 42 armor, 36 MR, 2 ATK, 19% speed, 15% crit |
| Mage | 5 magic and 5% magic penetration | 36 HP, 26 armor, 64 MR, 17 magic, 13% magic penetration, 4% speed |
| Assassin | 6 ATK, 5% crit and Executioner | 38 HP, 40 armor, 34 MR, 11 ATK, 18% crit, 10% speed, 8% crit damage |

The Paladin chest now gives 45 HP, 52 armor and 32 MR. Replacing it with the T3 chest preserves or improves all three defenses even after losing the set bonus. Some other swaps still trade stats. A Ranger replacing the T2 hood with the T3 mask gains 8 HP and 4 armor but loses the set, including 4 percentage points of crit. The picker highlights losses first and opens inspection for tradeoffs, effects or long comparisons. Inspection shows roll, enhancement, affixes and signature when present. Long comparisons can truncate after two lines.

Gear swaps preserve the injured hero's health fraction, including across a reload. The optional validated gear_hp_share field preserves rounding precision while consistent with current HP. Existing saves need no conversion. Five ring cycles previously healed 45 HP to 110 HP. They now leave 45 HP. Zero HP stays zero. Purchases require a safe town phase. Invalid affix values are rejected. Generated pieces roll their own flat stats, so redistributed bonuses can change generated totals slightly.

## Survival measurements

Comparison by level (`verification-results/M4-A.5-Step6/comparison.csv`, local only) · Fights (`verification-results/M4-A.5-Step6/fights.csv`, local only) · Heroes (`verification-results/M4-A.5-Step6/heroes.csv`, local only) · Enemies (`verification-results/M4-A.5-Step6/enemies.csv`, local only) · Previous results (`verification-results/M4-A.5-Step6-previous/fights.jsonl`, local only)

Each scenario has ten trials across levels 1 and 6 and seeds 1–5. All four classes wear the indicated armor, purchased at catalog prices for the cost comparison. The simulator directly equips curated pieces and sets stage access. It measures combat, not time to earn gold. The reference combines 60 Step 5 fights with 150 additional pre-change trials. All seven outfits cleared normal Stage 1 in all ten trials before and after, with no deaths.

| Per-hero armor | Party gold | Stage 5 wins before → after | Outbreak wins before → after | Hero deaths across both before → after |
|---|---:|---:|---:|---:|
| Starter | 0 | 0 → 0 | 0 → 0 | 80 → 80 |
| T2 chest | 450 | 2 → 5 | 2 → 5 | 64 → 43 |
| Add head and gloves | 1,009 | 7 → 8 | 5 → 8 | 33 → 18 |
| Add boots | 1,283 | 9 → 10 | 8 → 10 | 12 → 5 |
| Full T2 with cape | 1,588 | 10 → 10 | 10 → 10 | 4 → 4 |
| T3 chest with four T2 pieces | — | 10 → 10 | 10 → 10 | 3 → 3 |
| Full T3 | — | 10 → 10 | 10 → 10 | 1 → 1 |

At level 6 the chest alone moved from 4/10 to 10/10 combined hard victories. At level 1 the chest alone still lost all ten. Three pieces improved from 2/10 to 6/10 there. Four pieces cleared all ten at level 1. The mixed outfit shifted two deaths from Outbreak to Stage 5. Individual upgrades cannot guarantee better survival in every encounter.

The starter-to-full-set gap remains at both endpoints. The measured gain is earlier progression between them. Step 7 should examine when Stage 2–4 difficulty rises, Orc burst, density, multiplier overlap and whether normal income supports these purchases. Five seeds per level are regression samples, not population win rates.

## Verification

Godot 4.8 passed syntax checks and 5,197 checks across eleven suites. Equipment covers 54 templates × four rarities × eight seeds, maximum enhancement stats, invalid rolls, swap previews, health, failed writes and reload. All 210 fights matched replays. Twenty gameplay traces matched. Five independent balance seeds cleared with 13 kills, zero deaths and no one-shots each.

Run from kronos-game with the Godot console path in $g and a fresh output folder.

```powershell
python verification/run_tests.py --godot $g --repeat 20
python verification/combat_baseline.py --godot $g --gear starter body three four t2 mixed t3 --timeout 1200 --output ../verification-results/M4-A.5-Step6-repeat
```

Windows package (`release/M4-A.5-Step6/Kronos-RPG-Windows.zip`, local only) · Step 5 rollback (`release/M4-A.5-Step5/Kronos-RPG-Windows.zip`, local only). Extracted EXE and PCK hashes matched the export. Two headless launches reused an isolated profile and exited cleanly. No manual visual or tray retest. Dragoon stays staged separately.

ZIP SHA-256 is `89984ADAC7695589C85DA8F249099C2ECC53BDF9743CC93C718AA72EF6374D81`.
