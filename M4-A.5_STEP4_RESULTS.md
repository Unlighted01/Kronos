# M4-A.5 Step 4 | Attack speed, critical hits and triggers

**The Assassin's party-kill income fell from 38,466 MP to 6,988 MP across 60 encounters.** Its share of credited non-level mana fell from 40.9% to 9.4%. All 40 victories and 20 wipes matched Step 3 by encounter. The starter versus T2 survival gap persists for the equipment and encounter reviews.

Attack timing (`verification-results/M4-A.5-Step4/cadence.csv`, local only) · Per-hero results (`verification-results/M4-A.5-Step4/heroes.csv`, local only) · Encounters (`verification-results/M4-A.5-Step4/fights.csv`, local only) · Raw records (`verification-results/M4-A.5-Step4/fights.jsonl`, local only) · [Step 3](M4-A.5_STEP3_RESULTS.md)

## Assassin and trigger rules

I set the party reward to one Assassin basic hit's mana, 7 MP, with a two-second cooldown per living Assassin. The previous reward was 22 MP for every party kill. The new ceiling is 210 MP, or three 70 MP casts, per full minute of continuous qualifying kills. A successful partial grant starts the cooldown. A full pool grants nothing and banks nothing. The cooldown advances in simulation time, independently of attack speed. A fresh raid resets it. The kill must commit successfully. Failed saves and duplicate callbacks cannot double-pay.

A critical Assassin finisher still grants 7 + 12 + 6 = 25 MP independently of party rewards. Signature skills do not grant basic-hit MP. Ranged actions roll once at launch. Direct area skills roll per eligible defender. A shot's later collision does not roll again. Town work uses a separate combo counter. Successful raid entry resets the combat combo and hero miss streaks.

| Encounter | Armor | Median Assassin casts/min before → after | Mean party-kill MP before → after |
|---|---|---:|---:|
| Forest 1 | Starter | 10.33 → 8.56 | 236.3 → 67.4 |
| Forest 1 | T2 | 9.12 → 7.01 | 241.4 → 71.7 |
| Forest 5 | Starter | 11.42 → 8.58 | 292.1 → 59.3 |
| Forest 5 | T2 | 27.69 → 21.33 | 1,256.7 → 204.9 |
| Outbreak | Starter | 7.13 → 7.75 | 146.9 → 53.0 |
| Outbreak | T2 | 31.42 → 22.21 | 1,673.2 → 242.5 |

Each row pools starting levels 1 and 6 across five seeds, including wipes. All changes ran together. Cast rates include approach and cleanup. Starter outbreaks had a small increase in casts per minute despite lower party income. This sample does not establish a general win rate.

## Timing and critical-hit math

An attack becoming ready between frames now carries at most 1/30 second of excess time into an immediately scheduled action. A skipped frame clears the credit. This protects continuous attacks without accumulating idle bursts. The character panel shows the attack speed multiplier and base crit chance separately, and critical damage to two decimals.

The [trigger suite](kronos-game/verification/RpgTriggerTests.gd) scheduled uninterrupted basic attacks for 30 seconds at 30, 60 and 120 Hz for four classes and five speed multipliers. Previously 24/60 combinations missed the expected count. All 60 now match the expected number of starts, including the initial attack at time zero. Every start produced one strike after draining the pending swing. Longest measured basic clip duration was 92% of its nominal cooldown. At 1.8× and 30 Hz the Assassin improved from 90 to 100 starts. Actual fights include movement, stagger, skills and target changes.

The former bad-luck protection started at the displayed chance and only increased it. The new curve solves for a lower first-roll probability so that the expected wait for a critical hit equals the reciprocal of the target rate. Each miss adds 25% of that starting probability for up to four misses. The per-roll cap remains 65%. Bonuses and resistance adjust the target before calibration. Forced outcomes, disallowed true-damage crits and fully resisted rolls leave the streak unchanged. Enemies without streak tracking retain independent rolls.

| Target | Prior observed | New observed |
|---|---:|---:|
| 0% | 0% | 0% |
| 8% | 15.769% | 8.061% |
| 20% | 29.266% | 20.043% |
| 22% | 31.218% | 22.076% |
| 45% | 52.013% | 45.028% |
| 65% | 65.023% | 65.023% |

Each test used 100,000 fixed-target rolls with seed 20261219. Short fights, finishers and skills share a hero's streak and can differ from the fixed-target average. In the real encounters the starter Assassin recorded 21.9% ordinary crits, 33.8% finisher crits and 41.0% skill crits.

## Verification and rollback

Godot 4.8 syntax checks passed. All nine suites passed 1,569 assertions, including 327 trigger checks. Twenty consecutive Gameplay runs passed 117/117 with matching traces. Five independent balance seeds each cleared with 13 kills, no deaths and no one-shots. The two 60-fight JSONL batches were byte-identical. The observer checked reward amount and spacing, recorded 1,006 positive Assassin grants and saw none for other classes. Injected excess rewards, extra basic rolls and extra skill crits were rejected.

Run from kronos-game with a fresh output directory and the Godot console executable in $g.

```powershell
python verification/run_tests.py --godot $g --repeat 20
python verification/combat_baseline.py --godot $g --output ../verification-results/M4-A.5-Step4-repeat
```

Windows candidate (`release/M4-A.5-Step4/Kronos-RPG-Windows.zip`, local only) · Rollback (`release/M4-A.5-Step3/Kronos-RPG-Windows.zip`, local only). The extracted EXE and PCK matched the export. Two headless launches with a temporary profile exited cleanly. No manual visual or tray retest. No asset or save schema changes. ZIP SHA-256 is `5CED93D58C7AA1A81BED3F12B0E30AE70E5AD1A83D44929955B4B0454AD789E7`.
