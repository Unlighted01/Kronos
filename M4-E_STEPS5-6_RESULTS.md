# Kronos M4-E Steps 5 and 6

Windows game (`release/M4-E-Steps5-6-verified/kronos-rpg/Kronos.exe`, local only) · ZIP (`release/M4-E-Steps5-6-verified/Kronos-RPG-Windows.zip`, local only) · [Previous baseline](M4-E_STEPS3-4_RESULTS.md) · [Issue tracker](ISSUE_TRACKER.md)

## Step 5 · Town festival and long-term spending

**NEW** Open Portal → Prep → Festival. Each hard win allows one 2,000 gold sponsorship. Existing hard wins count. Trophies and sponsorships use independent allowances. Sponsoring changes the pennants’ star pattern, with 32 repeating patterns. Choose Ember (`verification-results/M4-E-Steps5-6/festival1.png`, local only) from the first sponsorship, Tide (`verification-results/M4-E-Steps5-6/festival2.png`, local only) at five and Orchid (`verification-results/M4-E-Steps5-6/festival3.png`, local only) at ten. Cycle owned themes or turn decorations off (`verification-results/M4-E-Steps5-6/festival0.png`, local only) for free. Decorations appear in Ground and Scene town views.

**NEW** The first three sponsorships each unlock a permanent trim purchase for 100 wood and 80 stone. The upgrades add edging, pennant highlights and a gold fringe. All festival spending is optional and cosmetic.

**IMPROVEMENT** Paid orders require a second click. The game recalculates the price, checks reserved ward gold and stone, validates the profile and commits the purchase as one transaction. Tests cover forged or stale quotes, insufficient stock, duplicate purchase attempts, failed writes, caps, reloads and field locks. Old saves start undecorated.

### B7-07 · Optional spending available, demand unmeasured

| Policy | Seed | Hard victories | Trophies | Sponsorships | Closing gold |
|---|---|---|---|---|---|
| Previous build, stop trophies at 25 | 1 | 50 | 25 | 0 | 50,164 |
| Previous build, keep buying trophies | 1 | 50 | 45 | 0 | 6,164 |
| Stop at 25 and fund festivals | 1 | 50 | 25 | 22 | 6,164 |
| Stop at 25 and fund festivals | 3 | 50 | 25 | 22 | 5,177 |

Each new route won 93/93 encounters with zero deaths. Both purchased preset C and three trims. The seed 1 replay matched all 93 previous outcomes, times, incoming damage, gear and skill counts. Every wallet difference was accounted for by festival spending. This demonstrates capacity to spend the surplus. The automated policy always bought when eligible with a 1,500 gold buffer. Player interest after the last theme unlock remains unknown. Keep income and mandatory prices unchanged until playtesting.

## Step 6 · Formation refinement and feedback

**FIX** With a living substitute guard, an Assassin who is free to flank prioritizes targets already within melee reach. Previously the Assassin could walk past a nearby threat in pursuit of a distant low-health enemy. Weakest-target selection still applies within reach and when closing the distance. Manual lead targeting retains priority.

**IMPROVEMENT** Formation (`verification-results/M4-E-Steps5-6/tactics.png`, local only) now recommends options based on living classes and selected guard. Preferences remain player-controlled. No class stats changed.

**NEW** Hover over a hero letter during a raid for slot, name, role, partner slot, follow-up name and casts remaining. Ready means the charge is full and can be waiting for an eligible target. Downed heroes have a separate readout. 1x (`verification-results/M4-E-Steps5-6/hover1.png`, local only) · 2x (`verification-results/M4-E-Steps5-6/hover2.png`, local only) · 3x (`verification-results/M4-E-Steps5-6/hover3.png`, local only)

### B7-06 and B7-08 · Matched hard trials

Fresh seeds 86110–86121 used level 26 heroes, final sets, no potions and no ward except where marked. Team deaths include individual losses during wins. The mixed lineup includes Dragoon, Ranger, Mage and Assassin.

| Guard and setup | Wins | Team deaths |
|---|---|---|
| Dragoon +3 before targeting fix | 9/12 | 22 |
| Dragoon +3 after fix | 11/12 | 6 |
| Dragoon +3 with ward after fix | 12/12 | 0 |
| Dragoon +4 after fix | 12/12 | 0 |
| Assassin +3 with original paths | 12/12 | 1 |
| Assassin +3 with defensive path moved to Assassin | 11/12 | 6 |
| Mage +4 mixed, original paths before fix | 9/12 | 28 |
| Mage +4 mixed, original paths after fix | 12/12 | 9 |
| Mage +3 with two Rangers | 12/12 | 0 |
| Ranger +5 in ranged trio, Cast First | 12/12 | 2 |

With specialization held fixed, switching the +3 guard to Assassin preserved Sentinel on Dragoon. This is a useful alternative to changing both choices together. The targeting fix does not apply when Assassin is the guard. On earlier seeds 83941–83952, Dragoon +3 rose from 9/12 to 11/12 and +4 from 10/12 to 12/12. Seeds 83942 and 86113 still wiped at +3. Mixed Mage guard remains riskier than Dragoon at +4. Keep the ward recommendation. Ranger guard still wiped on 83944 at +5 with Cast First. Changing only the guard to Mage cleared the fight with the same paths. Monitor targeting on this seed.

### C3-05 · Live recognition pending

Windows captures and automated checks cover the hover information, paired and unpaired states, guard identity and charges. In a live playtest ask the player to identify the guard, the selected hero's partner and casts remaining during a boss warning.

## Verification and replay

- Regression (`verification-results/M4-E-Steps5-6/regression.txt`, local only) · Packaged Windows (`verification-results/M4-E-Steps5-6/windows.txt`, local only) · Campaigns (`verification-results/M4-E-Steps5-6/campaigns.csv`, local only) · Ledger (`verification-results/M4-E-Steps5-6/ledger.csv`, local only) · Formation trials (`verification-results/M4-E-Steps5-6/formation.csv`, local only) · Comparison script (`verification-results/M4-E-Steps5-6/compare.py`, local only).
- EconomyRoute uses --fifty --marathon --invest --hard --trophies --contracts --builds --save-slot --support --disk --dragoon --stop25 --festival on seeds 1 and 3. Those runs retained Paladin and did not exercise substitute-guard flanking.
- FrontlineRoute uses --paired --builds --support with --lancer or --trio. Add --lower for +3, --middle for +4, --ward for ward tests and --cast-first for the Ranger +5 test. Use --assassin-guard or --mage-guard for manual picks and --lock-paths to preserve default specializations. The auto3 and mage4 files record pre-fix behavior. The hold and prior files record post-fix behavior.
- Godot 4.8 checked edited scripts. All 17 suites passed 10,534 checks counting gameplay once. Three gameplay traces matched. The extracted Windows EXE launched twice on a cloned M4-E Steps 3 and 4 profile. Both extracted files matched the candidate. The packed tray test had zero failures across farming and combat. ZIP SHA-256 `505EF14FE4BE06EE3D9DD30DF1E28E77B2DC924727CF55E1A56CC58DFE36AB54`.
