# M4-B Step 2 — Campaign difficulty and rewards

All four regions passed the campaign checks. The largest change is in Blood Caverns, where the benchmark T2 party previously lost every Stage 4, Stage 5 and Outbreak attempt. The final Demon Wastes fights still put the party at risk.

## Results

Each cell counts victories out of 18 encounters for the specified equipment. The 48-row comparison (`verification-results/M4-B-Step2-final/comparison.csv`, local only) includes deaths, peak enemies, burst damage, duration, gold, XP, materials and gold per combat minute.

| Region | Party level | T2 before → after | T3 before → after |
| --- | ---: | ---: | ---: |
| Goblin Forest | 6 | 18 → 18 | 18 → 18 |
| Orc Highlands | 12 | 18 → 18 | 18 → 18 |
| Blood Caverns | 18 | 8 → 18 | 18 → 18 |
| Demon Wastes | 24 | 4 → 14 | 16 → 18 |

The [campaign runner](kronos-game/verification/combat_baseline.py) uses the real combat loop. Each region has five normal stages and one Outbreak, with seeds 1, 2 and 3. Each fresh party has a Paladin, Ranger, Mage and Assassin wearing a complete five-piece set and a class weapon from the corresponding crafting tier. No accessory, rolled affix or Town Hall bonus was added. Levels are test conditions. Stage access continues to follow [Step 1](M4-B_STEP1_RESULTS.md).

These are controlled samples. Only the 25 opening battles (`verification-results/M4-B-Step2-final/founder-routes.jsonl`, local only) follow the founders through consecutive fights, with a direct route and a route that buys plate. They matched Step 1 exactly. Late-game crafting time and party strength in a continuous playthrough remain unmeasured.

## Balance decisions

- [Expedition settings](kronos-game/rpg/ExpeditionCatalog.gd) keep ordinary Forest stages intact. Highland enemies scale more gradually after Stage 2. Caverns and Wastes have lower attack and durability multipliers and cap simultaneous enemies at five on normal stages and six in Outbreaks. Wastes Stage 3 caps at four. This limits overlapping area attacks. Boss and elite schedules remain intact.
- Each stage pays more guaranteed gold and base XP than the previous stage. Outbreak pays the most. The same encounter in a later region also pays a higher guaranteed bonus. The portal (`verification-results/M4-B-Step2-final/portal.png`, local only) shows this amount before departure, including the Town Hall gold multiplier. When Outbreak is ready the preview shows its bonus. Kill income varies with spawn timing and clear speed.
- [Loot rules](kronos-game/rpg/LootCatalog.gd) grant one regional trophy on a successful Stage 5 or Outbreak clear. Elite kills and incomplete fights cannot grant it. Guaranteed regional material counts are 0, 0, 1, 1, 2 and 3 in stage order. Blueprint chances remain 25% on Stage 5 and 35% on Outbreak. Three elites and the boss give one Essence each during an Outbreak, plus two for winning. Previously Forest Outbreak alone yielded 35–47 Essence in these samples.
- Existing inventory, unlock rules, equipment prices, per-kill rates and save format are unchanged. The balance changes apply to new encounters. The Goblin trophy and Boss Blueprint still lack crafting recipes.

## Interpretation

Victories rose from 118 to 140 across the same 144 encounters. The four remaining defeats were in T2 Demon Wastes, one each at Stages 3 and 5 and two in Outbreak. All three T3 Wastes Outbreak attempts finished with the Paladin as sole survivor. Their median combat duration was 229 seconds. T2 also relied on the Paladin alone for all three Caverns Outbreak victories. See survivors by fight (`verification-results/M4-B-Step2-final/survivors.csv`, local only). Before adding harder enemies, check party survival with player-crafted gear in a continuous campaign.

For each region and loadout, median total gold and base party XP per victory rose from Stage 1 through Outbreak. Totals include kills and the clear bonus. Medians exclude defeats and have only one to three samples each. Deaths, peak enemy counts and burst figures include defeats. Gold per combat minute excludes travel and farming. T3 Wastes Stage 2 yielded about 937 gold per combat minute versus 586 in Outbreak. Short fights remain attractive for gold farming. Later clears pay more per trip and give access to boss materials.

Encounter results (`verification-results/M4-B-Step2-final/fights.csv`, local only) · Hero results (`verification-results/M4-B-Step2-final/heroes.csv`, local only) · Enemy results (`verification-results/M4-B-Step2-final/enemies.csv`, local only) · Baseline (`verification-results/M4-B-Step2-before/fights.jsonl`, local only)

## Verification

Godot 4.8 passed 5,766 distinct checks across 14 suites, including [264 reward checks](kronos-game/verification/RpgRewardTests.gd) and 217 access checks. Three gameplay traces matched. Coverage includes failed save writes, retries, duplicate clears, defeats, retreats, trophy banking and Town Hall rounding. All 144 scenarios matched their replays. The final XP adjustment affected Caverns and Wastes only. Both were rerun twice and combined with the verified Forest and Highlands samples.

Verification log (`verification-results/M4-B-Step2-final/verification.log`, local only) · Windows archive (`release/M4-B-Step2/Kronos-RPG-Windows.zip`, local only) · Step 1 rollback (`release/M4-B-Step1/Kronos-RPG-Windows.zip`, local only)

The extracted EXE and PCK matched the export. The EXE opened twice with a disposable profile. WindowsTraySmoke ran against the extracted PCK with native signals for farming and combat at all three sizes. The portal screenshot was inspected. No manual playthrough or external release was performed. To roll back, close the game, back up the profile and extract the Step 1 archive into a separate folder. Its previous loot rules will apply.

ZIP SHA-256 `27D342BC62E535A74747734EAF373C34C62588FD67C66634FE0C87922AA84ACD`

To repeat from kronos-game, use the Godot console path in $g and a fresh output directory.

```powershell
python -B verification/run_tests.py --godot $g --timeout 600 --repeat 3
python -B verification/combat_baseline.py --godot $g --campaign --seeds 1 2 3 --timeout 1200 --output ../verification-results/M4-B-Step2-repeat
```
