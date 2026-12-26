# M4-A.5 Step 5 | Status effects, shields and periodic damage

Across 60 matched fights, enemy HP lost to periodic effects fell from 23,973 to 22,313 (6.9%). All 40 victories and 20 wipes matched Step 4 by encounter. The original implementation failed 27 of 47 focused checks. The expanded [status suite](kronos-game/verification/RpgStatusTests.gd) passes 106/106.

Encounter data (`verification-results/M4-A.5-Step5/fights.csv`, local only) · Heroes (`verification-results/M4-A.5-Step5/heroes.csv`, local only) · Enemies (`verification-results/M4-A.5-Step5/enemies.csv`, local only) · Raw records (`verification-results/M4-A.5-Step5/fights.jsonl`, local only) · [Prior results](M4-A.5_STEP4_RESULTS.md)

## Rules implemented

| Effect | Stacking and timing |
|---|---|
| Armor shred and magic resistance shred | Each uses the strongest active flat reduction of its own type. Subtract from the applicable defense, floor at zero, then apply percentage penetration including critical bonuses up to 50%. True damage bypasses both. |
| Mark and Weaken | Mark increases incoming damage, including periodic ticks. Weaken reduces outgoing attack damage, with a 40% floor. Projectiles retain the launch modifier. Periodic damage uses its stored potency and the target's modifiers at the tick. |
| Slow | Changes attack speed when scheduling an action. Existing cooldowns keep their duration. Slow multiplier floors at 45%, with the existing 0.50× total hero speed floor. |
| Burn | Strongest active burn deals magic damage once per second, using resistance and resistance shred. |
| Bleed | Retain at most two applications. Prefer higher potency, then longer remaining duration. Sum actual active strengths on a shared one-second clock. Each expires independently. True damage still respects Mark, immunity and shields. |
| Paladin shield | A stronger shield replaces the remaining shield and owns its duration. An equal amount can extend it. A weaker shield cannot extend a stronger one. No additive stacking. |

Non-stacking effects retain a weaker application only if it can still matter after the stronger one expires. The active layer owns its source and duration. Refreshing burn or bleed preserves tick progress. New applications do not receive an immediate frame of elapsed time.

Ticks resolve chronologically. Simultaneous bleed and burn resolve in that order before expiration. Damage uses the modifiers present at that instant, including a shield expiring exactly on the tick. No periodic critical rolls or damage-taken mana rewards. Lethal damage stops subsequent hits against that unit. Death, revival, abort, clear and return remove transient shields and statuses.

### Reproduction

A three-second burn at 100 potency against 100 magic resistance, with 100 resistance shred for two seconds and 50% Mark for one second, previously dealt 150 damage in a single large update and 200 in smaller steps. The corrected ticks deal 150 + 100 + 50 = 300 across one, three, 90 and 180 updates. Other cases cover 30, 60 and 120 Hz, overlapping sources, weak refreshes, malformed inputs, penetration caps and shield boundaries.

## Combat comparison

Medians across ten fights per row, pooling starting levels 1 and 6 and seeds 1–5. Damage is actual enemy HP lost to periodic effects. The timed spawner and changes in combat order can affect both enemy count and damage, so this comparison does not isolate any single change.

| Scenario | Armor | Median periodic damage before → after | Step 5 wins |
|---|---|---:|---:|
| Forest 1 | Starter | 45.5 → 38 | 10/10 |
| Forest 1 | T2 | 0 → 0 | 10/10 |
| Forest 5 | Starter | 276.5 → 220.5 | 0/10 |
| Forest 5 | T2 | 659 → 639.5 | 10/10 |
| Outbreak | Starter | 260 → 257 | 0/10 |
| Outbreak | T2 | 982.5 → 907.5 | 10/10 |

## Verification

Godot 4.8 syntax checks passed. The ten suites passed 1,699/1,699 including 320 suspension checks. The tray snapshot now preserves the Step 4 Assassin kill cooldown, fractional cooldown credit and work combo. Combat and outbreak fixtures restored layered effects 0.25 seconds before a tick after 5, 29, 30 and 300 seconds hidden. Each resumed once with the correct shield, cooldown, potency and expiry. This tests live suspension. Cold restart still uses the existing checkpoint policy.

Two 60-encounter simulator batches produced byte-identical JSONL. Twenty consecutive Gameplay runs passed 117/117 with matching traces. All five independent balance smoke seeds cleared with 13 kills, zero deaths and no one-shots. Run from kronos-game with the Godot console executable in $g and a new output directory.

```powershell
python verification/run_tests.py --godot $g --repeat 20
python verification/combat_baseline.py --godot $g --output ../verification-results/M4-A.5-Step5-repeat
```

Windows candidate (`release/M4-A.5-Step5/Kronos-RPG-Windows.zip`, local only) · Rollback (`release/M4-A.5-Step4/Kronos-RPG-Windows.zip`, local only). Extracted EXE and PCK matched the export. Two headless launches exited cleanly on one isolated profile. No physical tray or visual retest. No save schema change. ZIP SHA-256 is `315DA060E64FD2EE4812978FD30A2BB518230DD0659277F234C28FAC5270363A`.

## Separate Dragoon handoff

Handoff notes (`dragoon-asset-handoff/HANDOFF.md`, local only). The live generator, atlas and manifest match the supplied SHA-256 values. The staged atlas is 11,968 × 6,328 with 113 unique rows. All 92 original named rows matched pixel-for-pixel across the original 156 columns after remapping. The 21 new keys include Kael and the three loadouts. Original clip metadata was preserved. New action clips occupy columns 156–186. Only the heroes PNG differed among existing live PNG paths. The generator parsed successfully. Keep the atlas paired with its manifest because row indices moved. Neither the live game nor the Windows candidate includes Dragoon. Godot import, rendering, gameplay and save integration remain separate work.
