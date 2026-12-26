# M4-B Step 6 — Party composition and sustainable endgame spending

Matched fights (`verification-results/M4-B-Step6/frontline.csv`, local only) · Campaign ledger (`verification-results/M4-B-Step6/ledger.csv`, local only) · Standard encounters (`verification-results/M4-B-Step6/matrix/comparison.csv`, local only) · Test log (`verification-results/M4-B-Step6/verification.log`, local only) · Local Windows archive (`release/M4-B-Step6-verified/Kronos-RPG-Windows.zip`, local only)

The party can now complete the Wastes without a Paladin. The strongest evidence comes from the same mid-progression Ranger substitution that stopped the Step 5 hard routes. Both seeds lost their first rematch, recovered and completed the next eight encounters using ordinary potion restocking. Neither bought a ward.

## Changes and decisions

| ID | Tag | Weak point and change |
| --- | --- | --- |
| B6-01 | Fix | With no Paladin, the sole melee hero could pursue a weakened enemy while the party retreated. [HeroBrain](kronos-game/rpg/HeroBrain.gd) now directs the assigned guard toward the nearest target by default. Ranged guards hold at close range and keep shooting. [EnemyUnit](kronos-game/rpg/EnemyUnit.gd) gives this hero the same 28-pixel targeting preference as a Paladin. Backline specials still work. |
| B6-02 | Improvement | At raid entry, [RpgState](kronos-game/rpg/RpgState.gd) chooses one substitute only when at least two trained heroes can fight and there is no able Paladin. Priority is Assassin, Ranger, then Mage, with party order resolving ties. The portal (`verification-results/M4-B-Step6/formation.png`, local only) previews the guard. Reserves and civilians cannot supply a bonus. |
| B6-03 | Improvement | The [guard](kronos-game/rpg/WorldStrip.gd) opens with a non-stacking 50% HP shield lasting up to 25 seconds, takes 40% less direct damage and heals the lowest-health living party member by 14% of that recipient's maximum HP on a paid signature cast. The heal has a minimum of six. Ranger and Mage guards gain six MP per surviving direct hit, including absorbed hits. Damage over time triggers neither guard mitigation nor hit mana. Assassin kill mana and Paladin abilities are unchanged. |
| B6-04 | Fix | [Tray suspension](kronos-game/rpg/TraySnapshot.gd) now preserves the assigned guard. The test checks both the guard and the encounter attack multiplier after restoration. |
| B6-05 | Improvement | After clearing the Wastes boss, select its normal or hard rematch and turn on the ward (`verification-results/M4-B-Step6/hard.png`, local only) in town. It costs 1,500 gold and 20 stone for one fight. Enemy attack scales by 0.8, including the hard multiplier of 1.4, giving 1.12 times normal attack before rounding. HP and guaranteed payout stay unchanged. Outbreaks are excluded. |
| B6-06 | Fix | The game rechecks affordability and commits the fee with raid entry. A failed save or leaving before combat costs nothing. A started fight consumes the ward even after abort or defeat. Changing stages or returning clears the selection. A repeat fight requires another purchase. |

## Balance evidence

The [controlled test](kronos-game/verification/FrontlineRoute.gd) used level 26, T3 armor, matching advanced weapons, +5 on all six pieces, a level four Cottage, a Medical Camp, no potions and seeds 1–3. Each number below is wins out of three. The first row retains a Paladin, Ranger, Mage and Assassin. Each substitution names the full result. The last lineup was added after the initial comparison.

| Team | Prior normal / hard | Step 6 normal / hard | Step 6 with ward, normal / hard |
| --- | --- | --- | --- |
| Standard | 3 / 3 | 3 / 3 | 3 / 3 |
| Two Rangers, Mage, Assassin | 0 / 0 | 3 / 1 | 3 / 3 |
| Two Assassins, Ranger, Mage | 0 / 0 | 3 / 3 | 3 / 3 |
| Two Rangers and Mage | 0 / 0 | 3 / 0 | 3 / 2 |
| Three Rangers and Mage | No prior sample | 3 / 0 | 3 / 3 |

The first trial gave 45% mitigation and a 16% heal. Double Assassins completed every hard fight without deaths. At 35% and 12% both four-hero Assassin combinations lost every unwarded hard attempt. The final values keep the mixed party viable and put the ranged guard's slower skill cycle on a separate mana rule. The six standard unwarded records matched their pre-change results exactly.

The [continuous routes](kronos-game/verification/EconomyRoute.gd) carry actual purchases, XP, injuries, construction and gathering through 20 campaign stages and six Outbreaks. The three substitution routes matched their Step 5 investment controls through the first boss victory. They then replaced the Paladin with the mentored Ranger, bought available gear and restocked potions before further upgrades. On normal, the party won 8/8 with no deaths compared with 8/11 previously. Hard mode produced 16/18 across two seeds, including four Outbreaks. The prior hard routes stopped after three straight defeats per seed.

### Longer spending test

Two disk-backed routes started with the same seed and identical results through all 26 initial encounters. Each then completed 24 hard rematches and eight Outbreaks. The buying route paid for a ward after other upgrades whenever it could afford one. Four early rematches went ahead without one. The [ledger script](kronos-game/verification/economy_ledger.py) checks each carried balance and includes battle entry fees in spending.

| Postgame result | No wards | Buy when affordable |
| --- | ---: | ---: |
| Wards purchased | 0 | 20 |
| Wins | 32/32 | 32/32 |
| Damage taken | 45,553 | 39,540 |
| Gold spent | 27,780 | 57,780 |
| Stone spent | 294 | 694 |
| Gold remaining | 87,620 | 57,620 |
| Stone remaining | 898 | 498 |

Both routes collected 112,224 gold across those 32 fights. The ward reduced incoming damage by 13.2% across the full sample, including fights without wards. It reduced accumulated gold by 30,000 and stone by 400. The party could still win without it, and both balances continued growing. This is a repeatable expense with a measurable benefit. It leaves a long-term surplus.

## Remaining weak points

- **B6-07 · Open risk, high — Double Assassin dominance.** The equal-gear double-Assassin team recorded no deaths in three hard wins. The Paladin control lost one hero in each. Test a wider range of rolls and enemy groups before adjusting the Assassin again. The fixed T2 benchmark still has six victories where only the Paladin survived.
- **B6-08 · Open risk, medium — Ranged hard mode.** All-ranged groups depended on the ward in the hard sample. A guard is assigned once at the start. Losing that hero creates a real failure point. Test a handoff on death separately, with no repeat opening shield.
- **B6-09 · Open risk, medium — Surplus.** The ward remains optional. Strong parties can skip it and keep accumulating wealth. Quantify voluntary purchasing over longer sessions before imposing new costs. The model skips menu travel and does not predict player demand.
- **B6-10 · Open risk — Sample size.** The benchmark holds equipment and level steady, while the campaign varies both. Three fixed seeds and two rotation seeds do not establish population win rates. No manual playthrough was performed.

## Verification

Godot 4.8 syntax checks and 6,099 unique checks across 15 suites, including 223 economy checks and three matching gameplay runs. The 144 standard campaign encounters matched their replays at 140 wins, 59 deaths and no median progression warnings. Those Paladin controls ran before the ranged-only mana adjustment. The final 60 formation fights included 30 with wards and 30 without. Mana accounting balanced in each. The [test runner](kronos-game/verification/run_tests.py) uses isolated profiles.

Only the new entry-fee telemetry differed in the 144 standard records compared with Step 5. The new Windows package matched the archive after extraction and passed two isolated launches. The extracted pack passed the portal checks and all six automated farm and combat tray cycles across the three sizes. The guard assignment and attack multiplier survived each combat restore. Both portal captures were reviewed.

A copy of the Step 5 level 33 test profile opened successfully in the Step 6 executable. Numeric JSON formatting changed, but the parsed campaign, inventory, party, workshop, buildings, projects, materials, potions, Outbreak, levels and XP matched. Offline recovery and the expected 240 gold were applied. No live player profile was used.

ZIP SHA-256 `86C20CCF5EC45D6779EB96697BB244206E336D28571EF9F2259255C393CA7567`. Local release only. The Step 5 archive (`release/M4-B-Step5-verified/Kronos-RPG-Windows.zip`, local only) remains available. Keep a separate pre-upgrade profile if reverting.

### Reproducing the runs

Run from kronos-game with the Godot console in $g. Give every script invocation a fresh temporary directory. For a matched comparison omit --ward, then repeat with it. Use --extended --invest --rotate --restock --hard --allow-stall to reproduce the substitution. Each route writes route.jsonl to its own test root.

```powershell
python -B verification/run_tests.py --godot $g --timeout 900 --repeat 3
python -B verification/combat_baseline.py --godot $g --campaign --seeds 1 2 3 --timeout 1800 --output ../verification-results/M4-B-Step6-repeat
$t = Join-Path $env:TEMP ("kronos-test-" + [guid]::NewGuid().ToString("N"))
& $g --headless --log-file "$t.log" --script res://verification/FrontlineRoute.gd -- "--test-root=$t" "--profile-root=$t\profile" --seed=1 --seed=2 --seed=3 --ward
$t = Join-Path $env:TEMP ("kronos-test-" + [guid]::NewGuid().ToString("N"))
& $g --headless --log-file "$t.log" --script res://verification/EconomyRoute.gd -- "--test-root=$t" "--profile-root=$t\profile" --seed=1 --marathon --invest --hard --ward --disk
```
