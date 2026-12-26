# Kronos M4-C Steps 7 and 8

Local Windows build (`release/M4-C-Steps7-8-verified/kronos-rpg/Kronos.exe`, local only) · ZIP (`release/M4-C-Steps7-8-verified/Kronos-RPG-Windows.zip`, local only) · [Previous comparison](M4-C_STEPS5-6_RESULTS.md) · [Issue tracker](ISSUE_TRACKER.md)

## Step 7 · Equipment and build choices

**NEW** Three matching T2 or T3 pieces activate one accessory bonus. Bulwark Crest adds 25 HP, Sunder Seal adds 3 physical attack and Arcane Prism Amulet adds 3 magic power on top of the item's own stats. Class restrictions still apply. At five pieces the full set replaces the partial bonus and the accessory applies once. Breaking the three-piece threshold removes both benefits. The game derives these bonuses from equipment on load.

**FIX C1-04** Open Hero → Equip and select the set cell for details. When comparing a swap that changes the set, use the numbered + button to page through the net change, current set and proposed set. The old label could hide long effects. The new pages include partial bonuses, signatures and active accessory bonuses. Five to four pieces (`verification-results/M4-C-Steps7-8/compare0.png`, local only) · Before (`verification-results/M4-C-Steps7-8/compare1.png`, local only) · After (`verification-results/M4-C-Steps7-8/compare2.png`, local only)

**IMPROVEMENT C3-05** The fixed party rows now also display three follow-up segments per active hero. Gold indicates a ready follow-up. World-space meters remain available. The party indicators are independent of overlapping enemy names and boss warnings. 1x (`verification-results/M4-C-Steps7-8/meter1.png`, local only) · 2x (`verification-results/M4-C-Steps7-8/meter2.png`, local only) · 3x (`verification-results/M4-C-Steps7-8/meter3.png`, local only)

## Step 8 · Party balance

**IMPROVEMENT B7-06 and B7-08** Only the assigned substitute defender receives the direct-hit multiplier. An Assassin without another Assassin on the active roster takes 50% of the incoming amount at this stage of calculation. A paired Assassin takes 58% and a ranged substitute 53%. Previously these values were 60%, 60% and 50%. A trial at 50% for both melee lineups let double Assassin win 27/27. Counting roster slots prevents the second Assassin's death from increasing mitigation. This rule leaves periodic damage, solo heroes and Paladin parties unchanged.

Matched level 26 T3 +5 Demon Wastes rematches, no wards or potions. Normal wins held at 45/45. Time is the median duration of successful hard fights. All matched results (`verification-results/M4-C-Steps7-8/frontline.csv`, local only)

| Hard party | Wins before | Wins now | Deaths before → now | Seconds now |
|---|---:|---:|---:|---:|
| Standard Paladin | 9/9 | 9/9 | 2 → 2 | 112.3 |
| Two Rangers, Mage, Assassin | 9/27 | 23/27 | 73 → 24 | 113.6 |
| Two Assassins, Ranger, Mage | 15/27 | 20/27 | 52 → 33 | 106.4 |
| Two Rangers, Mage | 8/9 | 7/9 | 8 → 13 | 168.5 |
| Three Rangers, Mage | 24/27 | 22/27 | 26 → 33 | 135.3 |
| Total | 65/99 | 81/99 | 161 → 105 | |

Across the 27 hard seeds per lineup, mixed, double Assassin and four ranged guards were alive and not incapacitated for approximately 98.3%, 95.3% and 99.0% of sampled ticks respectively. Median peak HP lost by a single party member over one second was 116, 123 and 90 respectively. These are party-wide peaks. The metric counts an assigned living, non-incapacitated guard, without checking position or shield absorption.

**Lower enhancement** On the same three seeds (1–3), all five lineups went 3/3 on normal at both +3 and +5. On hard, the three-hero ranged lineup went 1/3 at +3 versus 3/3 at +5. Four ranged went 2/3 versus 3/3. The other three lineups held their results, with Paladin at 3/3 and both Assassin lineups at 2/3 each. **WEAK POINT B7-08** Expand the +3 sample before adjusting ranged defenses again.

**Campaigns** All twelve carried-wallet runs reached 26 progression wins. The same 12 randomized seeds produced 408/409 victories, 72/73 hard wins and 10 individual deaths both before and after. The two early ranged rotations switched at fight 22 and won 26/26 combined after the swap with two Rangers and two Mages. Both early Assassin rotations switched at fight 27. These campaign parties, levels and gear differ from the controlled tests. Campaign CSV (`verification-results/M4-C-Steps7-8/campaigns.csv`, local only)

**WEAK POINT** Seed 361684 still wiped at level 21 in fight 27, the first hard rematch after the mixed swap. It entered with 12 gold after spending and won the next attempt. Test a reserve for supplies against immediate upgrading on new seeds before changing mitigation again. The matched sample supports lineup diversity, while these campaign results show no overall win-rate gain. The controlled parties use armor and weapons, so the accessory effects are covered separately by stat and transaction tests.

## Step 8 · Optional spending

**NEW B7-07** After defeating the Wastes boss, choose a ward on the expedition screen. Select it again to cancel. The standard ward still costs 1,500 gold and 20 stone for 20% attack reduction. The greater ward costs 2,700 gold and 30 stone for 25%. The selected tier is saved, charged once at raid start and excluded from outbreaks. With the hard multiplier of 1.4, the greater ward leaves 1.05 times base attack. No reward increase. Portal preview (`verification-results/M4-C-Steps7-8/greater.png`, local only)

Seed 1, three 58-fight runs. All entered postgame with 3,158 gold and cleared 32/32 postgame fights with no postgame deaths. Wallet ledger (`verification-results/M4-C-Steps7-8/ledger.csv`, local only)

| Spending policy | Ward purchases | Final gold | Final stone |
|---|---|---:|---:|
| Free | None | 50,389 | 894 |
| Standard | 20 standard | 20,389 | 494 |
| Greater first when affordable | 16 greater and 3 standard | 2,689 | 354 |

**WEAK POINT** The simulation chose a cheaper ward when needed. The live game requires an explicit choice. Optional spending reduced the surplus on this seed, but the free route still accumulates currency and won just as often. Track voluntary uptake and longer runs before changing prices or adding another sink.

## Verification

- Godot 4.8 syntax checks on all edited scripts. 17 suites (`verification-results/M4-C-Steps7-8/regression.txt`, local only) passed 8,681 checks counting gameplay once. Three identical gameplay traces. Equipment covered all 256 set subsets with three accessory choices and valid and incompatible class combinations.
- Replay the comparison (`verification-results/M4-C-Steps7-8/compare.py`, local only) with Python 3 alongside the retained JSONL files and earlier seed and baseline directories. The campaign ledger checks continuity, progression and balances. The 144 matched fights, 30 lower-enhancement trials, 409 campaign fights and 174 marathon fights are separate samples.
- Windows ZIP extracted and both files hash-matched. Two launches on an isolated copy of a Steps 5–6 profile. Packaged smoke log (`verification-results/M4-C-Steps7-8/windows.txt`, local only) covers UI, farming and combat tray restoration at all three sizes, including staged boss warnings. Manual crowded-play readability remains a follow-up.
- ZIP SHA-256 `07D25F1F09733B3ADB2076B7DE1A5340171FD5EDE9E39CD64663663501FB8282`. Previous version retained for rollback.
