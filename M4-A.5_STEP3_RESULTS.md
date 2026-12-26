# M4-A.5 Step 3 | Mana economy

The level 6 Paladin and Ranger cast more often in Forest 1 after this change. Level 1 Rangers cast less often because Piercing Rain previously returned up to 80% of the cost. The same 40 of 60 encounters ended in victory. Starter armor still lost all 20 harder fights and T2 won all 20.

Before and after by class, gear and stage (`verification-results/M4-A.5-Step3/mana-comparison.csv`, local only) · Per-hero ledger (`verification-results/M4-A.5-Step3/heroes.csv`, local only) · Encounters (`verification-results/M4-A.5-Step3/fights.csv`, local only) · Earlier records with source counts (`verification-results/M4-A.5-Step3-previous/fights.jsonl`, local only) · New records (`verification-results/M4-A.5-Step3/fights.jsonl`, local only)

## Decisions

- Use each class's starting MP as the fixed cost. RpgBalance supports an optional skill_cost override. Level and equipment still increase storage. Readiness and payment use the same cost, and the character panel shows it. Combat bars continue to show the full MP pool.
- Deduct once at the strike frame and keep excess MP. Basic hit, crit and finisher gains remain. Piercing Rain keeps three damaging arrows and Mark, with no basic hit rewards. Previously three connections restored 48 or 72 MP. A normal Ranger finisher still awards 16 or 24 MP.
- Keep the 35% raid opener cap, 30% level burst, 30% potion threshold and 45% potion refill tied to one cast. Entry never tops up a depleted character. Existing flat floors, 15-second cooldown and shared stock remain. Read the character record rather than the display bar. Commit MP and inventory in one save. A failed write spends neither and starts no cooldown.
- Reset fractional regeneration at raid entry and discard overflow at full MP. Preserve Mage regeneration of 4.5 MP/s and other combat classes at 1 MP/s. Keep Paladin gains at 10 once per surviving damaging or shielded hit. No gain on immunity or lethal damage. Keep the living Assassin's 22 MP per committed party kill for this comparison.

## Forest 1

Median casts per minute including approach and cleanup, with ten fights in each starting level group across starter and T2. Each cell shows Step 2 → Step 3. The change combines cost, refund, regeneration and potion rules. Five seeds per gear choice are insufficient for general balance conclusions.

| Class | Fixed cost | Level 1 | Level 6 |
|---|---:|---:|---:|
| Paladin | 80 | 3.92 → 3.95 | 1.31 → 2.56 |
| Ranger | 90 | 3.91 → 2.63 | 1.33 → 2.54 |
| Mage | 120 | 3.85 → 3.93 | 2.55 → 2.56 |
| Assassin | 70 | 9.85 → 10.32 | 6.39 → 9.33 |

Mean credited MP per Forest 1 encounter, after caps. Each pair gives starting levels 1 / 6.

| Class | Regen | Basic hits | Taking hits | Party kills | Potions | Level gains |
|---|---:|---:|---:|---:|---:|---:|
| Paladin | 39 / 46.1 | 102.1 / 79.4 | 81.2 / 70.9 | 0 | 18 / 0 | 36 / 0 |
| Ranger | 41.3 / 46.2 | 118.7 / 99 | 0 | 0 | 20.5 / 41 | 54 / 0 |
| Mage | 188.4 / 209.2 | 86.5 / 58.8 | 0 | 0 | 54 / 54 | 60 / 0 |
| Assassin | 34.5 / 43.4 | 286.3 / 221.5 | 0 | 214.8 / 262.9 | 32 / 32 | 38.2 / 0 |

**Follow-up for Step 4.** All 60 fights consumed all three MP potions. The Assassin used 60, Mage 58, Paladin 39 and Ranger 23. Party kills supplied 38,466 of the Assassin's 94,065 credited non-level MP. T2 outbreaks reached a median 31.4 Assassin casts per minute versus 20.5 previously. Compare a capped party-kill reward with the existing one alongside critical-hit triggers before deciding whether to tune either. T2 outbreak Paladins also rose from 12.7 to 18.3 casts per minute. The results show strong dependence on enemy density.

## Verification

The original code passed 4/15 initial checks. The expanded [Mana suite](kronos-game/verification/RpgManaTests.gd) passed 40/40 including a rejected save, exact thresholds, cooldown, 30/60/120 Hz regeneration and shield behavior. The gameplay fixture now asserts exact remaining MP after a full-pool cast. Godot 4.8 syntax checks passed. All 1,242 checks passed across Core 240, Profile Recovery 56, Settlement 78, Suspension 296, Projectile 314, Integrity 101, Mana 40 and Gameplay 117. Twenty consecutive Gameplay runs passed 117/117 with matching traces. Five independent balance smoke seeds each cleared with 13 kills, no deaths and no one-shots.

Before runtime edits, all 60 instrumented fights reproduced the stored Step 2 records when extra counters were removed. The new 60 fights and 60 replays produced byte-identical JSONL. The validator reconciled all 240 heroes' opening MP, actual grants by source, level gains, casts, spending and closing MP, and reconciled potions with inventory. Deliberately altered spending, opening and closing MP were rejected.

From kronos-game with the Godot console path in $g and a fresh output directory, run

```powershell
python verification/run_tests.py --godot $g --repeat 20
python verification/combat_baseline.py --godot $g --output ../verification-results/M4-A.5-Step3-repeat
```

Windows candidate (`release/M4-A.5-Step3/Kronos-RPG-Windows.zip`, local only) · Rollback (`release/M4-A.5-Step2/Kronos-RPG-Windows.zip`, local only). Extracted EXE and PCK matched the export and started twice on one isolated profile with clean exits. No manual UI or tray retest. No save schema change. ZIP SHA-256 is `C5B925967BBFC2A89543D3AFF256C935B4177ED01BA4430B111804124620A64D`.

## Dragoon handoff

The art generator, hero atlas and manifest retained their original hashes. Stage Kael art in a separate project copy. The importer also deletes extra actor sheets and rewrites unrelated atlases. Review the hero atlas and corresponding manifest changes together. Integrate gameplay from this version, including the skill cost, MP sources, class registration, equipment, training and tests. Preserve the four-hero comparison fixture and test Dragoon separately. Never replace the shared scripts with copies prepared against the previous build.
