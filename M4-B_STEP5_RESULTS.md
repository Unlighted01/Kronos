# M4-B Step 5 — Long-term economy and progression

Campaign ledger (`verification-results/M4-B-Step5/ledger.csv`, local only) · Controlled fights (`verification-results/M4-B-Step5/matrix/comparison.csv`, local only) · Test log (`verification-results/M4-B-Step5/verification.log`, local only) · Windows ZIP (`release/M4-B-Step5-verified/Kronos-RPG-Windows.zip`, local only)

The new choices give a developed town a use for gold and make it possible to prepare a replacement hero before deploying them. On the first crafting seed, buying upgrades and training brought the ending balance from 21,916 to 3,176 gold. The party still finished all 26 encounters. The investment route includes several choices together, so the difference cannot be attributed to one upgrade.

## Changes

| ID | Tag | Weak point and decision |
| --- | --- | --- |
| B5-01 | Fix | Offline catch-up could switch town combat to safe, change a read-only profile or report more gold than storage accepted. [RpgState](kronos-game/rpg/RpgState.gd) now requires a writable, safe town with no unresolved settlement, rejects nonfinite intervals and reports the amount credited. |
| B5-02 | Improvement | A 30-second absence used to fully restore everyone. Rest now uses elapsed whole HP and MP gains for all heroes, including Cottage and Medical Camp bonuses. Incapacitation clears at half health and beds release at full health. The existing 30-second minimum and eight-hour limit remain. |
| B5-03 | Improvement | A trained reserve can lag dozens of levels behind. Open Smithy → Forge → Mentor (`verification-results/M4-B-Step5/mentor.png`, local only) with a Barracks and Tavern. Choose a healthy trained reserve, review the destination and remaining wallet, then confirm. Each lesson covers up to five levels. Each new level costs 60 gold plus 12 times the destination level, one wood and two stone. Current XP carries over. The ceiling is four, three, two or one level below the strongest active hero at Tavern levels 1–4 respectively, with a minimum of level one. No automatic purchases. |
| B5-04 | Improvement | [Cape enhancement](kronos-game/rpg/EquipmentCatalog.gd) now provides +2 armor and +2 magic resistance per rank, including previously enhanced capes. This gives every class a predictable answer to mixed damage. Other slots, rank caps, prices and salvage rules stay intact. |
| B5-05 | Fix | The [workshop](kronos-game/rpg/ManagementPanel.gd) now shows both stat changes. The Cottage preview separates incremental capacity from the highest-stage HP bonus. Hovering over the Tavern upgrade shows its price and extra visitor and mentoring capacity. |
| B5-06 | Improvement | Select the cleared Demon Wastes boss and toggle HARD ON (`verification-results/M4-B-Step5/hard.png`, local only) in town for a harder rematch. The default is normal. The toggle is unavailable during a ready Outbreak and resets on changing stages or returning to town. The portal shows +40% HP and attack. Three elite waves arrive at 25, 50 and 75 seconds subject to the existing live enemy cap. The base clear XP bonus rises 25%. The clear gold bonus stays fixed. Kill payouts can vary. First clears, other regions and Outbreaks keep their existing rules. |

## What the campaigns showed

The [test route](kronos-game/verification/EconomyRoute.gd) carries resources, XP, projects, gear and recruits forward from a fresh profile. It farms with the balanced objective and uses the game AI. Each final route reached all 20 normal clears and fought six Outbreaks before the rematch tests. Saving and investing routes wrote and reloaded the primary profile after each encounter. The two investing craft seeds took their extra Ranger to level 24 and both buildings to stage four by the first Wastes boss victory. The shop route reached the same buildings with a level 11 reserve.

| Strategy | Campaign wins | Deaths | Gold left | Wood left | Stone left | Gold after 8 more fights on the hard route |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| Craft first, save, seed 1 | 26/26 | 1 | 21,916 | 260 | 453 | 48,894 |
| Craft first, invest, seed 1 | 26/26 | 1 | 3,176 | 69 | 206 | 11,353 |
| Craft first, invest, seed 2 | 26/26 | 1 | 3,143 | 50 | 194 | 11,447 |
| Buy gear, invest, seed 1 | 26/26 | 1 | 3,084 | 326 | 615 | 4,879 |
| T2, invest, seed 1 | 26/26 | 3 | 20,558 | 164 | 606 | Stopped after 3 hard defeats |

Investment begins after ten normal clears. It includes building upgrades, a new hire, training, mentoring and enhancement of equipped gear toward +5 or +3 on the basic route. The shop route still uses the Smithy for enhancements. The T2 route won 26/26 with three deaths versus 24/26 with eleven deaths in the [previous uninvested test](M4-B_STEP4_RESULTS.md). This comparison covers the combined strategy. No single upgrade was isolated.

The first rematch trial with +25% HP and +18% attack produced no hero deaths on the three advanced routes. The revised encounter adds elite pressure. In six rematches and two Outbreaks after the first clear, both investing craft parties survived without deaths. The shop party lost one hero and won every fight.

The challenge is optional because the T2 group lost three hard attempts but won all eight normal-route fights. On seed 1 the investing craft team took 12,444 damage across six hard boss fights versus 4,970 on normal, excluding Outbreaks. With the Paladin replaced by the trained Ranger, the party won eight of eleven normal-route attempts with potion replenishment. On hard it lost three consecutive fights on each seed with and without replenishment. The new Ranger received freshly crafted gear with fewer enhancements. This test measures the cost and risk of a real substitution. It cannot isolate class strength.

The ledger combines difficulty tuning runs and final toggle checks. The first nine routes used the final hard combat rules before the toggle was added. The final five were hard, normal, normalBasic, normalSwap and hardSwap. Both hard-mode repeats matched all previously recorded fields for their seed 1 counterparts. These are repeated observations of the same seeds. The [ledger script](kronos-game/verification/economy_ledger.py) verifies continuity, stage progress and wallet arithmetic.

## Remaining weak points

- **B5-07 · Open risk, high — Party composition.** The fixed T2 tests still recorded six solo Paladin wins. A newly trained Ranger can catch up in level while lacking a tank’s mitigation and sustain. Test equally enhanced replacement gear and a second frontline role before balancing around one class.
- **B5-08 · Open risk, medium — Excess resources.** The shop route still held 587 stone at the end. The investing craft route spent 19,236 gold over eight additional fights but accumulated another 8,177 net. The finite enhancement and roster goals delay surplus. Test a recurring, optional material cost tied to a player-selected challenge before adding another permanent stat increase.
- **B5-09 · Open risk, medium — Offline cadence.** Thirty simulated daily returns with a Hall earned 7,200 gold without extra materials, character gains or campaign progress. The cap is 240 per absence. More frequent returns can exceed 240 per day. Keep measuring actual return intervals before setting a daily limit.
- **B5-10 · Open risk — Coverage.** Automated routes rebuild actors from carried state between raids and skip walking to the town menus. They omit accessory optimization and rotating stock. Two seeds and scripted purchase orders cannot establish a universal win rate or a months-long equilibrium.

## Verification and recovery

Godot 4.8 passed syntax checks, 6,071 checks across 15 suites including 195 economy checks, and three identical gameplay traces. Before the final toggle change, the 144 controlled encounters matched their replays and the Step 4 capture exactly. They use unenhanced gear and exclude rematches. The results were 140 victories, 59 hero deaths and six solo Paladin finishes, all T2. Median victory gold, base XP and gold per combat minute increased by stage in the sample.

The Windows archive matched the exported files. Two isolated starts passed. The extracted pack passed the hard mode toggle, Mentor purchase and six automated tray restores across three sizes during farming and combat. The Mentor, workshop and shop captures were reviewed. No manual campaign playthrough was performed.

ZIP SHA-256 `47FDA0FF90591814BE56854496C3F77562263B0F7F6E5985AB54CE1303A25E95`. Local release only. An isolated Step 4 profile loaded in Step 5 with all three founders and the same next item ID. The [receipt validator](kronos-game/core/StateFormat.gd) now accepts Mentor purchases. Older builds can reject a profile whose latest workshop receipt is a lesson. For rollback, keep a separate pre-upgrade profile and use it with the Step 4 archive (`release/M4-B-Step4-verified/Kronos-RPG-Windows.zip`, local only).

### Reproduction

Run from kronos-game with the Godot console in $g. Use a fresh temporary directory per route. Omit --invest for the saving control. Add --shop-only or --basic-only to restrict acquisition. Omit --hard for regular repeats. Use --rotate --allow-stall with or without --restock for the two Ranger scenarios. The route stops after three consecutive defeats. Copy each route.jsonl to the results folder under its corresponding ledger name.

```powershell
python -B verification/run_tests.py --godot $g --timeout 600 --repeat 3
$t = Join-Path $env:TEMP ("kronos-test-" + [guid]::NewGuid().ToString("N"))
& $g --headless --log-file "$t.log" --script res://verification/EconomyRoute.gd -- "--test-root=$t" "--profile-root=$t\profile" --seed=1 --extended --invest --disk --hard
python -B verification/economy_ledger.py ../verification-results/M4-B-Step5 save spend spend2 shop basic rotate rotate2 stock1 stock2 hard normal normalBasic normalSwap hardSwap
python -B verification/combat_baseline.py --godot $g --campaign --seeds 1 2 3 --timeout 1500 --output ../verification-results/M4-B-Step5-repeat
```
