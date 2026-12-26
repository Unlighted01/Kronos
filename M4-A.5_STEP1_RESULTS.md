# M4-A.5 Step 1 · Combat baseline and telemetry

**C-012 complete.** The 60 seeded encounters matched a second run byte for byte. Each replay validates reproducibility and contributes no additional samples. The game, assets, save format and balance constants are unchanged. The verified three-preset Windows release (`release/M4-A-Step6-Compact/kronos-rpg/Kronos.exe`, local only) is the comparison build.

## Findings for the next decisions

1. **Investigate the left boundary before tuning damage.** In 31 of the 40 Stage 5 and outbreak runs, the party spent over a minute with one living ranged hero below X 650 and a living enemy at or below X 691. Of the 30 wins in those scenarios, 25 met this condition and finished with only the Mage alive. The longest run was a level 1 starter outbreak on seed 2. It lasted 317.8 s, including 269.7 s in this condition. [EnemyUnit](kronos-game/rpg/EnemyUnit.gd) clamps approaching enemies to X 690, while [HeroBrain](kronos-game/rpg/HeroBrain.gd) allows retreats to X 640. A 50-pixel gap exceeds ordinary Goblin reach. The counter measures proximity, not immunity or causality. Reproduce this case with a lone ranged hero, check reach and projectile paths, and compare a matched run away from the boundary before changing movement.
2. **Measure mana supply separately from pool size.** All 60 fights consumed all three MP potions. On normal Stage 1, median casts per minute fell from 3.81 to 2.56 for Mage, 2.65 to 1.33 for Paladin, 5.05 to 2.57 for Ranger and 10.08 to 6.50 for Assassin between starting levels 1 and 6. Each median pools both gear choices. Check fixed costs and potion allocation in Step 3. The comparison does not isolate the cause.
3. **Avoid balancing by kill count alone.** The timed spawner can refill open slots. The level 1 Stage 5 starter party killed a median 14 enemies, compared with 35 in T2. Compare duration, incoming damage and deaths alongside DPS. Five seeds per configuration are insufficient to estimate a population win rate.

## Encounter results

Numbers other than wins are medians of five seeds, including wipes. Duration starts at raid entry and includes approach and cleanup. DPS uses enemy HP actually lost divided by encounter seconds.

| Forest encounter | Start level | Armor | Wins | Seconds | DPS | Kills | Edge seconds |
|---|---:|---|---:|---:|---:|---:|---:|
| Stage 1 | 1 | Starter | 5/5 | 45.73 | 34.90 | 12 | 0 |
| Stage 1 | 1 | T2 | 5/5 | 47.40 | 36.64 | 13 | 0 |
| Stage 1 | 6 | Starter | 5/5 | 45.53 | 35.47 | 12 | 0 |
| Stage 1 | 6 | T2 | 5/5 | 46.87 | 37.11 | 13 | 0 |
| Stage 5 | 1 | Starter | 2/5 | 225.20 | 20.44 | 14 | 176.57 |
| Stage 5 | 1 | T2 | 4/5 | 165.00 | 72.17 | 35 | 72.60 |
| Stage 5 | 6 | Starter | 4/5 | 199.37 | 35.14 | 22 | 110.70 |
| Stage 5 | 6 | T2 | 4/5 | 148.77 | 75.27 | 35 | 18.50 |
| Outbreak 1 | 1 | Starter | 3/5 | 307.37 | 20.06 | 18 | 253.57 |
| Outbreak 1 | 1 | T2 | 5/5 | 213.23 | 80.51 | 66 | 105.60 |
| Outbreak 1 | 6 | Starter | 4/5 | 280.27 | 25.99 | 25 | 202.20 |
| Outbreak 1 | 6 | T2 | 4/5 | 190.40 | 74.51 | 45 | 82.63 |

## Data and interpretation

- 60 fights (`verification-results/M4-A.5-Step1/fights.csv`, local only) include 50 victories, 10 wipes and 1,587 kills. No unresolved outcome reached the final limit. The longest gap without enemy HP loss was 12.8 s.
- 240 hero records (`verification-results/M4-A.5-Step1/heroes.csv`, local only) include basic and signature direct damage, credited mana from gain calls and taking damage, level-up mana separately, spent mana, casts, crit rolls and deaths before evacuation. Hit mana is a subset of credited mana. Overflow covers gain calls only. Crit frequency counts offensive rolls, including launches, with one roll for a shared volley. Direct DPS uses total fight time. Deaths reduce it. The team total additionally includes 30,131 damage from status ticks, kept separate from personal damage.
- 1,622 enemy records (`verification-results/M4-A.5-Step1/enemies.csv`, local only) include spawn tick, HP lost and time to kill in ticks. Divide ticks by 30 for seconds. Surviving enemies have blank kill times and are excluded from each fight's median kill time.
- Raw records (`verification-results/M4-A.5-Step1/fights.jsonl`, local only) have SHA-256 `ec212cb2a886e49383594eb22f8e8d82e69a3593b6d78236a8cb0ff73b3d083c`.

## Reproduction and verification

From kronos-game with the Godot 4.8 console executable assigned to $godot, run

```powershell
python verification/combat_baseline.py --godot $godot
```

The [runner](kronos-game/verification/combat_baseline.py) accepts `--seeds 1 2` for a subset and `--output` for a new report directory. The default timeout is 600 wall-clock seconds per process. The [observer](kronos-game/verification/CombatBaseline.gd) manually advances the real actors and world at 30 Hz. It uses a separate in-memory RPG state for each fight, no save writer and no player profile. The three founders and a normal Agile Assassin enter directly with Hunt, starter weapons and either starter armor or the five class-specific T2 pieces. Starting levels, access and outbreak gauge are fixture inputs. XP and skill use proceed normally. The simulator skips farming and shop progression. It does not replace the existing gameplay smoke fixture, which repositions the party after a knockback test.

The first 240-second probe stopped at seed 1, level 1, starter Stage 5. A diagnostic rerun showed damage still increasing. With a 600-second simulation deadline it settled at 304.47 s. Deadlines remain failed runs in the report generator. No simulated combat rules were changed to force a clear.

The two full Godot batches used seeds 1 through 5. The Python validator checked completeness, matching records, damage conservation, kill counts and resource bounds. A missing seed was rejected. The command-line runner also repeated seed 1 independently and matched the full batch. All six existing regression suites passed 1,101/1,101. The verification directory is excluded from the Windows export.

Temporary run IDs under %TEMP% with prefix kronos-test-

- Initial limit 62af2122f587470d88ea7620e5066fde, diagnostic af073960cee44bb5bf00b67e0757dd92
- Full pair 4d56769df2ed4bf8a20ac9f49d65052a and 89578ea4cdf84ce48bcf4d178447bc4d
- Independent seed 1 pair 0113d51c32d2400e9116e4dcc2e78025 and acb5954b1e5b49d79384c60af604e273
