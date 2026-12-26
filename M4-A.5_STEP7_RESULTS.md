# M4-A.5 Step 7 — Encounter balance

## Why mobs disappeared so quickly

The opening wave applied a 0.88 multiplier to 140 Goblin HP, leaving 123 HP against concentrated party attacks. The old timer began at spawn and included travel. The new contact clock starts at the first damaging hit and counts a one-hit kill as zero seconds. Multiple hits can resolve in one tick. A fast kill is therefore different from a single hit.

| Opening Forest encounter | Median seconds from first damage to kill, before → after | Kills under one second, before → after |
|---|---:|---:|
| Starter armor | 1.13 → 1.68 | 54/122 → 25/120 |
| T2 chest only | 1.07 → 1.63 | 51/122 → 20/120 |
| Three T2 pieces | 0.83 → 1.23 | 92/125 → 38/120 |
| Full T2 | 0.67 → 0.93 | 104/129 → 74/124 |
| Full T3 | 0.43 → 0.68 | 121/130 → 102/130 |

All 50 four-hero opening trials cleared without casualties. Full T3 still clears weak enemies quickly. Across the matrix, one-hit kills fell from 10 of 13,374 kills to 2 of 13,554. Both remaining cases were 169 HP Goblin reinforcements in Orc Highlands Stage 2 against level 6 T3. None occurred in the Forest. There is no minimum hit count or scaling tied to player equipment.

## Tuning and spawn rules

Opening Goblins now have 179 HP and 10 ATK, up from 123 HP and down from 12 ATK. Increasing durability alone would also increase incoming damage. Stage 2 already introduces opening pairs, more concurrent enemies and faster spawning. Lower early attack values keep that pressure manageable. The Orc starts at 420 base HP, 42 armor and 31 ATK, and can weaken on its third strike. Its Stage 2 opening stats now rise from 370 HP and 24 ATK to 437 HP and 27 ATK. Previously Stage 2 started at 525 HP and 33 ATK.

| Region | Stage HP factors 1–5 | Stage ATK factors 1–5 |
|---|---|---|
| Previous shared curve | 0.88, 1.25, 1.50, 1.75, 2.05 | 0.78, 1.08, 1.15, 1.22, 1.28 |
| Goblin Forest | 1.28, 1.46, 1.64, 1.82, 2.05 | 0.62, 0.82, 1.00, 1.15, 1.28 |
| Orc Highlands | 0.88, 1.04, 1.33, 1.68, 2.05 | 0.78, 0.87, 1.02, 1.16, 1.28 |

The final wave phase adds 16% HP and 12% ATK to timed spawns. An elite also receives 50% HP and 15% ATK, so a Stage 5 elite reaches about 3.57× base HP and 1.65× base ATK before rounding. Ordinary bosses use 2.15× HP and 1.25× ATK on the stage values without wave escalation. The dedicated Demon boss keeps its existing exception. Outbreak has its own 1.95× HP and 1.22× ATK factors. No extra combat multiplier was added.

Previously elites and the boss pair could bypass the living enemy limit. Scheduled elites now wait for space, normal spawning stops at the deadline, and the boss and escort wait for two openings before the portal seals. The timer can reach zero while that space opens. The existing tray snapshot carries the queue and timer. All regions use this scheduling fix. Other regions retain their stat curves.

| Four-hero scenario | Before | After |
|---|---:|---:|
| Fights exceeding the living enemy cap | 46/400 | 0/400 |
| Peak Forest Stage 5 / Outbreak enemies | 8 / 10 | 6 / 8 |
| Forest Stage 2 starter victories | 5/10 | 10/10 |
| Forest Stage 2 starter maximum HP lost by one hero in one second | 84 | 44 |
| Forest Stage 5 three-piece victories | 8/10 | 8/10 |
| Orc Stage 2 three-piece victories | 0/10 | 4/10 |
| Orc Stage 2 full T2 victories | 5/10 | 10/10 |
| Orc Stage 2 full T2 maximum single hit / one-second HP loss | 64 / 113 | 33 / 70 |

Some combinations remain punishing. Starter and chest-only parties lost all ten Orc Stage 2 trials each. Starter parties lost all ten Forest Stage 4 trials. Maximum one-second loss for three-piece Outbreak rose from 92 to 99 and casualties increased from 10 to 11 despite the cap. These are small samples. The aim is a smoother progression while retaining gear advantages.

## Founders and affordability

The four-class test adds an Assassin. In 55 separate three-founder fights, isolated level 1 starters cleared Stage 1 five times but wiped in Stage 2 five times. Equipping each with a T2 chest cleared all five isolated Stage 2 trials. The more representative route carried inventory, HP, XP, potions, gold and unlocks through town. One clear earned 68 gold and the Paladin entered Stage 2 at level 2. All five direct routes cleared without Stage 2 deaths. Repeating Stage 1 earned another 73 gold. Buying the 120-gold Paladin chest left 21 gold. All five of those routes also cleared Stage 2 without casualties. These combat-only tests skip farm time and assume no other spending. Prices, rewards per kill, XP rules and saves are unchanged. Total earnings can change with kill count.

## Verification and reproduction

The before and after samples each cover seeds 1–5, levels 1 and 6, five curated outfits, Forest 1–5, Forest Outbreak and Orc 1–2. All 150 overlapping comparison cases matched Step 6 for hero data, kills, damage, timing and outcome. All 400 candidate fights matched independent replays. Each victory had the required elite and boss count. Contact medians pool defeated regular enemies of the region's main type. Burst measures actual HP lost by a single hero in a rolling 30-tick window. Higher Orc stages and later regions received catalog and scheduler checks only.

Comparison by stage and level (`verification-results/M4-A.5-Step7/comparison.csv`, local only) · Founders (`verification-results/M4-A.5-Step7/founders.csv`, local only) · Fights (`verification-results/M4-A.5-Step7/fights.csv`, local only) · Heroes (`verification-results/M4-A.5-Step7/heroes.csv`, local only) · Enemies (`verification-results/M4-A.5-Step7/enemies.csv`, local only) · Before (`verification-results/M4-A.5-Step7-before/fights.jsonl`, local only)

Godot 4.8 passed syntax checks and all 5,285 checks across twelve suites, including 88 encounter checks. Twenty gameplay runs matched. Five four-member smoke seeds cleared with 13 kills, zero deaths and zero one-hit kills on either side. Run from kronos-game with the Godot console executable in $g and a new output path.

```powershell
python verification/run_tests.py --godot $g --repeat 20
python verification/combat_baseline.py --godot $g --progression --gear starter body three t2 t3 --timeout 2400 --output ../verification-results/M4-A.5-Step7-repeat
$t = Join-Path $env:TEMP ("kronos-test-" + [guid]::NewGuid().ToString("N"))
& $g --headless --script res://verification/CombatBaseline.gd -- "--test-root=$t" "--profile-root=$t\profile" --founder-route --seed=1 --seed=2 --seed=3 --seed=4 --seed=5
```

Windows package (`release/M4-A.5-Step7/Kronos-RPG-Windows.zip`, local only) · Step 6 rollback (`release/M4-A.5-Step6/Kronos-RPG-Windows.zip`, local only). Extracted EXE and PCK matched the export. Two headless launches using one isolated profile exited cleanly. No visual or physical tray retest. ZIP SHA-256 is `5CF8DD7248DA301D690CA9B317DAC4A71B76C8472A5834C9D3E9F41EE5029DAF`.
