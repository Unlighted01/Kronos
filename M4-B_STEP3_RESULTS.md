# M4-B Step 3 — Party survival and gold per combat minute

Step 3 build (`release/M4-B-Step3-final/kronos-rpg/Kronos.exe`, local only) · Comparison (`verification-results/M4-B-Step3-final/comparison.csv`, local only) · Survivors and income (`verification-results/M4-B-Step3-final/survivors.csv`, local only) · Verification log (`verification-results/M4-B-Step3-final/verification.log`, local only)

## Party survival

The primary test repeated [Step 2](M4-B_STEP2_RESULTS.md) with seeds 1–3. Each region has 36 fights covering five stages and one Outbreak with T2 and T3 sets. Counts below include all attempts. Solo wins count victories with only the Paladin left.

| Region | Wins before → after | Hero deaths before → after | Solo wins before → after |
| --- | ---: | ---: | ---: |
| Goblin Forest | 36 → 36 | 0 → 0 | 0 → 0 |
| Orc Highlands | 36 → 36 | 19 → 11 | 0 → 0 |
| Blood Caverns | 36 → 36 | 40 → 7 | 9 → 0 |
| Demon Wastes | 32 → 34 | 68 → 22 | 13 → 2 |
| Total | 140 → 142 | 127 → 40 | 22 → 2 |

The Paladin can repeatedly shield himself and heal one ally. Early melee pressure sometimes killed the Assassin before the first cast. [WorldStrip](kronos-game/rpg/WorldStrip.gd) now grants a five-second personal shield on a paid signature cast. The Ranger and Mage get 32% of their own max HP and the Assassin gets 35%. The Assassin also starts with a 50% shield for up to 25 seconds. An initial ten-second version expired during the approach to the first enemy. The existing shield rules prevent stacking and prevent weaker shields from extending stronger ones.

The character panel (`verification-results/M4-B-Step3-final/guard.png`, local only) shows the on-cast shield. The Paladin retains Aegis. Enemy damage, health, wave schedules, mana and item stats are unchanged. The Assassin still accounted for 28 of 40 deaths in the primary sample, down from 65 of 127.

## Income

[ExpeditionCatalog](kronos-game/rpg/ExpeditionCatalog.gd) preserves Forest payouts. Later stages used to multiply both kill gold and the victory bonus. Faster parties earned disproportionately more from extra spawns. Base kill gold now uses one factor within each later region. Highlands uses 1.0, Caverns 0.80 and Wastes 0.75. Stage increases go to the guaranteed clear bonus (`verification-results/M4-B-Step3-final/portal.png`, local only). This reduces earnings on some earlier stages and failed attempts. Stalling a boss pays no time bonus. Elite and boss factors, Town Hall rounding, inventory, prices and save format are unchanged. Caverns and Wastes Outbreaks gained 100 and 150 base clear XP respectively to preserve XP progression as kill counts changed.

Median gold per combat minute on successful T3 Demon Wastes attempts, rounded to whole gold, changed as follows.

| Build | Stage 1 | Stage 2 | Stage 3 | Stage 4 | Boss | Outbreak |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Step 2 | 551 | 937 | 880 | 738 | 701 | 586 |
| Step 3 | 479 | 697 | 762 | 881 | 1,081 | 1,258 |

All eight primary region and equipment combinations had rising median gold per combat minute, total gold and base party XP per victory. The comparison also gives gold divided by combat minutes across all attempts, including wipes. Shorter stages can still be better for parties at high risk of defeat. Across the entire primary sample, aggregate gold per combat minute increased from 474 to 564. Monitor how quickly players can afford upgrades in a continuous campaign.

## Additional seeds and limits

Seeds 4 and 5 added 48 extra scenarios in Caverns (`verification-results/M4-B-Step3-final/region3.jsonl`, local only) and Wastes (`verification-results/M4-B-Step3-final/region4.jsonl`, local only). There were 46 victories. Combining all five seeds, every T3 Wastes Outbreak ended with at least three survivors. T2 won three of five Wastes Outbreaks, all with only the Paladin alive. For the two extra seeds alone, T2 Wastes Stage 4 paid 781 gold per combat minute versus 743 at Stage 5, with only one victory each. Across five seeds the corresponding medians were 695 and 740, rising to 804 in Outbreak. These samples cannot guarantee increasing income for every player or seed.

The extra seeds exposed a Caverns boss income dip. The final bonus rose from 720 to 835 gold. Both reruns of all ten affected fights matched the prior records except for the additional 115 gold. The five-seed T2 Caverns median rose from 569 at Stage 4 to 608 at Stage 5. The other records come from the earlier verified captures.

The tests used fresh four-class parties at levels 6, 12, 18 and 24 by region. Combat minutes include the approach after starting the raid and exclude travel outside combat, town and farming. The 25 founder battles (`verification-results/M4-B-Step3-final/founder-routes.jsonl`, local only) followed opening routes and matched Step 2 exactly. No manual full campaign playthrough was performed.

## Verification

Godot 4.8 passed 5,876 distinct checks in 14 suites, including 120 status and 360 reward checks. Three gameplay traces matched. All 144 primary encounters (`verification-results/M4-B-Step3-final/fights.csv`, local only) matched their independent replays. The extracted EXE and PCK matched the export. Two isolated launches passed, along with six automated farming and combat tray cycles across the three sizes. The Mage and portal screenshots were inspected.

Step 3 archive (`release/M4-B-Step3-final/Kronos-RPG-Windows.zip`, local only) · Rollback archive (`release/M4-B-Step2/Kronos-RPG-Windows.zip`, local only)

Close Kronos and back up the profile before extracting the previous build into a separate folder. No external release was published. Step 3 ZIP SHA-256 is `9C8AA89815492B3EA8D6BCAC8D4AF7D99C138C25480E032DA200B8191A99A32F`.

Reproduce from kronos-game with the Godot console executable in $g and an unused output folder.

```powershell
python -B verification/run_tests.py --godot $g --timeout 600 --repeat 3
python -B verification/combat_baseline.py --godot $g --campaign --seeds 1 2 3 --timeout 1200 --output ../verification-results/M4-B-Step3-repeat
python -B verification/compare_campaign.py ../verification-results/M4-B-Step2-final ../verification-results/M4-B-Step3-repeat
```
