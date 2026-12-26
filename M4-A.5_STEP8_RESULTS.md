# M4-A.5 Step 8 — Final combat verification

**Passed on Godot 4.8 stable 6b1d9928d for Windows.** M4-A.5 is complete. M4-B is next. Step 8 changed verification only. A fresh Windows export produced the same EXE and PCK hashes as Step 7. No balance, save format, art or progression changes were necessary.

## What changed since the original baseline

Matched results for all 60 cases (`verification-results/M4-A.5-Step8/step1-comparison.csv`, local only) · [Original baseline](M4-A.5_STEP1_RESULTS.md)

| Four-hero scenario | Step 1 wins | Step 8 wins |
|---|---:|---:|
| Forest 1, starter | 10/10 | 10/10 |
| Forest 1, T2 | 10/10 | 10/10 |
| Forest 5, starter | 6/10 | 0/10 |
| Forest 5, T2 | 8/10 | 10/10 |
| Forest Outbreak, starter | 7/10 | 0/10 |
| Forest Outbreak, T2 | 9/10 | 10/10 |

The original 60 fights produced 50 wins. The final sample produced 40. Starter gear still clears the opening stage but no longer carries these parties through the hardest Forest fights. The old sample included prolonged left-edge encounters. The lone ranged hero spent over a minute near that edge in 31 cases originally and zero now. Maximum time in that condition fell from 269.67 to 2.30 seconds. The longest encounter fell from 317.80 to 142.77 seconds. The edge metric is a position and time observation. Multiple mechanics changed together, so it cannot isolate the cause of any single outcome.

[Calculation and reach](M4-A.5_STEP2_RESULTS.md), [mana](M4-A.5_STEP3_RESULTS.md), [attack timing and critical triggers](M4-A.5_STEP4_RESULTS.md), [status effects](M4-A.5_STEP5_RESULTS.md), [equipment](M4-A.5_STEP6_RESULTS.md) and [encounters](M4-A.5_STEP7_RESULTS.md) document the changes. Partial T2 upgrades improve survival before a set is complete. Opening Goblins have 179 HP, and elite or boss arrivals must respect the living enemy cap. The game still lets stronger parties clear weaker enemies quickly.

## Final evidence

- The 12 suites passed 5,285 checks. Twenty consecutive gameplay runs passed 117 checks each with matching traces using seed 20261218. Balance seeds 1–5 passed 14 checks each with 13 kills, zero deaths and no one-hit kills in the opening fight.
- The 400 encounters (`verification-results/M4-A.5-Step8/fights.csv`, local only) matched all 400 independent replays and the Step 7 records. There were 309 victories, 91 settled wipes and 13,554 kills. The longest fight lasted 145.30 seconds. No deadlines, invalid settlements, missing special waves on victories or peak density violations occurred. Hero metrics (`verification-results/M4-A.5-Step8/heroes.csv`, local only) · Enemy metrics (`verification-results/M4-A.5-Step8/enemies.csv`, local only)
- The four-hero sample covers levels 1 and 6, seeds 1–5, starter, chest, three-piece, T2 and T3 armor, Forest 1–5, Forest Outbreak and Orc Highlands 1–2. Later regions received catalog and scheduling checks only. This is regression evidence, not an estimate of player win rates.
- The three-founder routes (`verification-results/M4-A.5-Step8/founder-routes.jsonl`, local only) produced 25 victories with 25 identical replays. All five direct routes carried 68 gold into Stage 2. Repeating Stage 1 yielded 141 gold total, leaving 21 after buying the Paladin chest. These routes skip gathering time and discretionary spending.
- Two extracted EXE launches reused an isolated profile. Godot console loaded the exact extracted PCK for the native tray checks (`verification-results/M4-A.5-Step8/tray-all.log`, local only). All six cycles restored the preset, state, enemy count, farm timer and ticks, then resumed play. The harness emitted native signals programmatically. No manual notification-area clicks or subjective playtest were performed.

## Verification fixes

[Gameplay tests](kronos-game/verification/RpgGameplayTests.gd) previously returned from the balance sample before checking victory, deaths, one-hit kills, peak damage, minimum kills and gold. Samples now run those checks. The [runner](kronos-game/verification/run_tests.py) checks the JSON count and trace as well as console status. [Combat reports](kronos-game/verification/combat_baseline.py) now enforce wave and timing checks on the default matrix when metrics are present, reject party/outcome mismatches and require every enemy at victory to have a committed kill. A valid six-fight control passed. Twelve deliberately corrupted copies were rejected, covering duplicate or missing scenarios, deadlines, false wipe, unpaid kill, burst, density, extra boss, kill time, spawn time, surviving enemy and mana. [Windows harness](kronos-game/verification/WindowsTraySmoke.gd) now tests restoration at each preset in both phases.

Run from kronos-game with the console executable in $g and a fresh output directory. The progression matrix includes the 60 original scenarios.

```powershell
python -B verification/run_tests.py --godot $g --timeout 240 --repeat 20
foreach ($seed in 1..5) { python -B verification/run_tests.py --godot $g --balance-only --seed $seed }
python -B verification/combat_baseline.py --godot $g --progression --gear starter body three t2 t3 --timeout 2400 --output ../verification-results/M4-A.5-Step8-repeat
```

## Windows handoff

Step 8 archive (`release/M4-A.5-Step8/Kronos-RPG-Windows.zip`, local only) · Step 7 rollback (`release/M4-A.5-Step7/Kronos-RPG-Windows.zip`, local only) · Test record (`verification-results/M4-A.5-Step8/verification.log`, local only)

| Artifact | SHA-256 |
|---|---|
| ZIP | `5F0CA69FB7B9C2CF2E80A070D9700D92EAC6F7DB66BEC2A358AD12008A942B56` |
| EXE | `582330ED96D4981BC408E6DB5CF2C46033C5E46C43254F229A6AB1EE1711F9EB` |
| PCK | `9E08F8149B1137E3C44528A9EE4318983260A8B3102A7744D649384920614E1E` |

To roll back, close Kronos, keep a backup of the profile, extract the retained Step 7 ZIP into a separate folder and launch its EXE with the matching PCK. Tested Step 8 → Step 7 → Step 8 on a disposable copy. The current and previous saves retained schema 10 and all three founders. Both packages exited cleanly and released the profile lock. No migration required. The release is local only.
