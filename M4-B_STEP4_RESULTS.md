# M4-B Step 4 — Continuous campaign and economy audit

Campaign ledger (`verification-results/M4-B-Step4/campaign.csv`, local only) · Fixed-level comparison (`verification-results/M4-B-Step4/verified/comparison.csv`, local only) · Checks and Windows smoke test (`verification-results/M4-B-Step4/verification.log`, local only) · Windows archive (`release/M4-B-Step4-verified/Kronos-RPG-Windows.zip`, local only)

## What changed and why

**Fix** identifies a rule or display that was inconsistent. **Improvement** identifies a design choice that changes progression. **Open risk** marks an unresolved weakness or a limit of the evidence.

| ID | Tag | Weak point | Decision |
| --- | --- | --- | --- |
| B4-01 | Fix | A direct shop request could buy gear before the Smithy existed. | Enforce building and region checks in [RpgState](kronos-game/rpg/RpgState.gd) for direct sales, stock purchases, workshop recipes and monster recipes. Failed purchases leave resources and inventory intact. |
| B4-02 | Improvement | Founders needed a win to finish the Smithy, just when they needed equipment to win. | Once the first Cottage is funded and under construction, queue and fund the Smithy on a second plot. Both cost their usual materials and can complete on the same return. An unpaid Cottage or aborted battle gives no credit. |
| B4-03 | Improvement | A party could assemble endgame armor in early Highlands. | Require the Town Hall and access to Orc Highlands for rare weapon and body templates. T3 head, gloves, boots and cape templates require the Hall and access to Blood Caverns. Existing region access qualifies. Rolled rarity and equipment tier remain distinct. |
| B4-04 | Improvement | Buying advanced equipment was cheap enough to make crafting largely optional. Balanced gathering produced a stone surplus. | Reprice advanced gear and weight forging and enhancement toward stone. Keep the base equipment path and monster-material alternatives. |
| B4-05 | Improvement | Continuous parties reached the last boss at levels 38–46 in the first revised routes. The fixed combat benchmark used 24. | Keep costs through level 6. Above level 6, add 100 XP per level above 6 to the previous next-level requirement. The final routes entered the boss at levels 23–25. |
| B4-06 | Improvement | Slower leveling reduces midfight healing. The fixed T2 Wastes boss sample consequently paid only 494 gold per combat minute. | Raise victory bonuses for Wastes Stage 4, Stage 5 and Outbreak by 70, 660 and 350 base gold. Kill rates, Town Hall rounding and defeat rules are unchanged. |
| B4-07 | Fix | Blank recipe buttons, an outdated project limit and internal tier numbers made the UI misleading. | Show PREV and NEXT, the configured project limit and the visible armor tier. |
| B4-08 | Improvement | Generic lock and resource messages left players guessing. | Show plot prerequisites (`verification-results/M4-B-Step4/plots.png`, local only), regional access (`verification-results/M4-B-Step4/shop.png`, local only) and exact shortages (`verification-results/M4-B-Step4/workshop.png`, local only). |

## Continuous route results

The [route harness](kronos-game/verification/EconomyRoute.gd) starts with the founders and no added inventory, levels, unlocks or currency. It carries the profile forward, queues projects, uses balanced gathering until just before the timer expires, fights with the production AI and accepts ready Outbreaks. It returns to town after each victory. It trains a recruited civilian through the Barracks and deploys the graduate. One final route wrote and reloaded the primary save after each encounter. Only disposable profiles were used.

The initial seed 1 (`verification-results/M4-B-Step4/before.jsonl`, local only) push stalled after three Forest Stage 3 wipes. Replaying a lower stage was possible. The initial seed 2 (`verification-results/M4-B-Step4/before2.jsonl`, local only) reached the end, but that early harness deployed a civilian directly. These initial runs identified issues. They are not matched controls for the final pacing measurements.

| Route | Wins | Lead level at final boss | Hero deaths | Gold spent | Gold left |
| --- | ---: | ---: | ---: | ---: | ---: |
| Workshop first, seed 1, disk-backed | 26/26 | 25 | 1 | 11,131 | 21,916 |
| Workshop first, seed 2 | 26/26 | 25 | 1 | 11,176 | 21,704 |
| Workshop first, seed 3 | 26/26 | 25 | 1 | 11,176 | 21,231 |
| Shop only, seed 1 | 26/26 | 23 | 3 | 19,573 | 10,492 |
| T2 armor and basic weapons only, seed 1 | 24/26 | 23 | 11 | 2,201 | 21,773 |

The first workshop route spent 262 wood and 324 stone versus 57 and 29 in the merchant route. Its 39 crafts and seven purchases saved 8,442 gold in total spending. The routes differed in kill income and the timing of town upgrades.

Each final route completed 20 normal stages and attempted six Outbreaks. All six building types reached at least stage 1. The T2-only control lost two Wastes Outbreaks and completed the normal bosses. The routes paid no optional enhancements or accessory costs. Totals include town projects, hiring and training. The workshop route purchases affordable gear when a craft is unavailable. It does not optimize the order or use rotating stock, monster recipes or maximum building upgrades.

### Price examples

| Upgrade | Old | New |
| --- | ---: | ---: |
| Sunforged Mace from shop | 150 G | 450 G |
| Rare weapon from workshop | 100 G, 6 wood, 3 stone | 280 G, 6 wood, 9 stone |
| Rare body from workshop | 145 G, 6 wood, 5 stone | 440 G, 8 wood, 14 stone |
| Rare head from workshop | 75 G, 3 wood, 3 stone | 390 G, 7 wood, 12 stone |
| Advanced template from +0 to +5 | 300 G, 4 wood, 2 stone | 1,200 G, 10 wood, 17 stone |

The catalog calls the visual T3 armor tier 2 internally. Materials and price belong to the template. Rarity still controls enhancement limits. The XP change preserves existing levels and earned XP. A partially filled XP bar can show a lower percentage. Owned equipment, paid-item records, saved stock prices and profile schema are preserved. Regional requirements apply when purchasing existing stock.

## Open risks

- **B4-09 · Late difficulty.** The primary craft routes still cleared every fight with one hero death apiece. Better equipment, town bonuses, affixes and gathering time make those parties stronger than the fixed-level simulations. A T2 party can struggle against the final waves. Test encounter variety and party composition before globally raising enemy damage.
- **B4-10 · Late savings.** The craft routes still bank considerable gold. Enhancing all 24 equipped advanced items to +5 costs 28,800 gold, 240 wood and 408 stone. That is an optional spending opportunity. Players who skip enhancement have excess resources, particularly stone on the shop route. The audit does not establish long-term inflation or offline income.
- **B4-11 · Coverage.** A small deterministic sample cannot predict all player choices. The route directly submits legal project approvals, payments and returns, so town walking and manual menu time are excluded. It rebuilds actors from the carried state each raid. No manual campaign playthrough was performed.

## Verification

Godot 4.8 passed 6,033 distinct checks in 15 suites. Three gameplay traces matched. Five final routes covered 130 encounters and 100 normal stage victories. The earlier seed 2 replay and seed 1 disk round trip matched their in-memory controls. The final 26 disk checkpoints loaded from the primary save. All five routes were repeated after the last Wastes adjustment. Only the expected gold totals changed.

The 144 controlled fights matched their replays, including a fresh pair of 36 Wastes fights after the reward adjustment. Median gold per combat minute, total gold and base XP per victory increased by stage in the primary three-seed matrix. The fixed parties won 140/144 versus 142/144 before. Solo Paladin victories rose from two to six, all in T2. This is a remaining difficulty tradeoff. Full campaign results above include buildings, real acquisition and gathering.

[Economy tests](kronos-game/verification/RpgEconomyTests.gd) cover payment and eligibility, aborts, saved stock, lockouts, recipe prices, failed writes, retry safety and XP thresholds. The extracted Windows files matched the export. Two isolated launches and six automated farm/combat tray cycles passed across all three sizes. The updated screens were visually inspected.

ZIP SHA-256 `E3A9FCABE83F3E1492A0ED34080740412F22374EC25227D2E52A1E4B9B8FDB0F`. Local distribution only. To revert, close the game, back up the profile and extract the Step 3 archive (`release/M4-B-Step3-final/Kronos-RPG-Windows.zip`, local only) separately. Rollback restores old rules and does not refund purchases.

Run from kronos-game with the Godot console in $g. The route accepts --shop-only or --basic-only as optional switches.

```powershell
python -B verification/run_tests.py --godot $g --repeat 3 --timeout 600
$t = Join-Path $env:TEMP ("kronos-test-" + [guid]::NewGuid().ToString("N"))
& $g --headless --log-file "$t.log" --script res://verification/EconomyRoute.gd -- "--test-root=$t" "--profile-root=$t\profile" --seed=1 --disk
python -B verification/combat_baseline.py --godot $g --campaign --seeds 1 2 3 --timeout 1200 --output ../verification-results/M4-B-Step4-repeat
```
