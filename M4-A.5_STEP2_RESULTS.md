# M4-A.5 Step 2 | Combat calculation integrity

**Step 2 passed.** Stage 1 stayed at 20 wins in 20 runs. In Stage 5 and outbreaks, starter armor lost all 20 fights and T2 won all 20. This warrants checking gear and encounter scaling in Steps 6 and 7. Five seeds per configuration cannot establish a general win rate. No balance coefficients, mana costs, gear, save format or art were changed.

## Matched runs

The same party, levels, gear, stages, seeds and 30 Hz simulation as [Step 1](M4-A.5_STEP1_RESULTS.md) produced the following results. Durations are medians including wipes. Shorter fights can reflect earlier defeats.

| Scenario | Step 1 wins | Step 2 wins | Median seconds before | Median seconds after |
|---|---:|---:|---:|---:|
| Forest 1 | 20/20 | 20/20 | 46.88 | 46.92 |
| Forest 5 | 14/20 | 10/20 | 169.63 | 77.45 |
| Forest 1 outbreak | 16/20 | 10/20 | 228.50 | 93.92 |

The maximum accumulated time with one ranged survivor below X 650 and a living enemy at or below X 691 fell from 269.67 to 2.47 seconds. The seed 2 level 1 starter outbreak changed from a 317.8-second victory to a 25.23-second wipe with 1.27 seconds near the edge. The count above one minute fell from 31/40 to 0/40 across the harder encounters. The comparison includes all Step 2 fixes, so it cannot isolate one change.

Encounters (`verification-results/M4-A.5-Step2/fights.csv`, local only) · Heroes (`verification-results/M4-A.5-Step2/heroes.csv`, local only) · Enemies (`verification-results/M4-A.5-Step2/enemies.csv`, local only) · Raw records (`verification-results/M4-A.5-Step2/fights.jsonl`, local only)

## Rules and fixes

- Heroes and enemies share combat limits of X 640 and 1220. Knockback respects both ends. A hero approaching from outside keeps their position. Ranged heroes can fire when pinned. Melee stopping distance plus tolerance fits the 25 px reach. Assassin repositioning uses the same bounds. Movement cannot overshoot a destination.
- Hero basic cooldowns read class data. Skill and enemy cooldowns live in RpgBalance. Existing speed clamps and attack timing remain. Direct attacks and signature hits supply current defender health for Executioner and apply the corresponding armor or magic resistance shred.
- One ranged action rolls once at launch. Every damaging collision uses the stored roll and live target defenses. A Ranger finisher has one damaging arrow and four visual arrows. Piercing Rain has three damaging arrows. Only connecting arrows award hit mana. Mark affects subsequent impacts. Three connections still restore 48 MP or 72 on a critical volley, for Step 3 review.
- Melee basics roll on contact. Direct area skills roll separately per eligible target and spend mana once per cast. Direct skills and periodic damage grant no basic hit mana. Bleed and burn include the tick at expiry, ignore excess frame time and keep their existing refresh rules.
- Enemy HP reaching zero starts a 0.65-second death animation. An evacuation before the callback cancels the pending reward. The first comparison stopped with 14 deaths and 13 committed kills. The observer now independently counts dead actors still awaiting that callback at wipe. Level 6 starter outbreaks on seeds 3 and 4 each interrupted one death. The validator requires exact reconciliation and zero cancellations on wins. Injected missing credit and a cancelled victory kill were both rejected. Settlement rules are unchanged.

## Verification

The [focused suite](kronos-game/verification/RpgIntegrityTests.gd) first failed 20 of 54 assertions on the original code. A four-second effect gave three ticks at 30 Hz and ten on a ten-second step. Both cases now give four. The expanded suite passed 101/101. Godot 4.8 syntax checks passed for all edited scripts.

All seven suites passed 1,202/1,202, comprising Core 240, Profile Recovery 56, Settlement 78, Suspension 296, Projectile 314, Integrity 101 and Gameplay 117. Twenty consecutive Gameplay runs matched at 117/117 each. Five separate balance smoke seeds each won with 13 kills, zero hero deaths and no one-shots. The two full simulator batches produced byte-identical JSONL across 60 encounters. Replays do not increase sample size.

Run from kronos-game with the installed Godot console executable in $g and a fresh output directory.

```powershell
python verification/run_tests.py --godot $g --repeat 20
python verification/combat_baseline.py --godot $g --output ../verification-results/M4-A.5-Step2-replay
```

The Windows candidate (`release/M4-A.5-Step2/Kronos-RPG-Windows.zip`, local only) was extracted, hash-checked and started twice headlessly on one isolated profile. Both exits were clean. No physical tray or visual retest was performed for this change. Previous compact build (`release/M4-A-Step6-Compact/Kronos-RPG-Windows.zip`, local only) retained for rollback. ZIP SHA-256 is `7C31FAB946C625CE377056B06400D11C3EDEF5F49D9FC0E863B30CB441CB7999`.
