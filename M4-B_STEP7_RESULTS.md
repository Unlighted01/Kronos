# M4-B Step 7 — Party balance and postgame gold

**Implemented and verified locally.** M4-C remains pending. Windows archive (`release/M4-B-Step7-verified/Kronos-RPG-Windows.zip`, local only) · Step 6 rollback (`release/M4-B-Step6-verified/Kronos-RPG-Windows.zip`, local only)

## Changes

- **B7-01 FIX** — Eligible Assassins now split up to 7 MP per confirmed kill. Kill count rotates the first recipient. Full, incapacitated and cooling-down heroes are skipped. Only recipients start a two-second cooldown.
- **B7-02 IMPROVEMENT** — Crimson Execution against a target with another source’s active bleed uses a 1.35 multiplier and loses its extra 20 percentage points of crit chance. An Assassin’s own bleed alone keeps 2.10 and the crit bonus. The attack still applies bleed if the enemy survives.
- **B7-03 IMPROVEMENT** — When eligible parties lack both ready melee classes, the assigned ranged guard mitigates 50% of direct damage (previously 40%) and gains a shield worth 45% of max HP on a paid cast (previously 32%). Periodic damage bypasses this mitigation. Backline defenses stay unchanged.
- **B7-04 IMPROVEMENT** — After the first Wastes boss clear, six further wins pay full gold. The next expedition pays 95%. Each subsequent win removes five percentage points down to 50% from expedition 16 if undefeated. All regions and Outbreaks count. Defeat and retreat do not advance the counter. Older saves start at zero. The portal shows the reduced rate and previews clear gold. Kill and clear gold scale together. XP, drops, offline income and existing balances are unaffected.
- **B7-05 FIX** — Gold receipts reflect actual credits near the 100 million wallet limit. Save validation bounds the optional win counter to 0–15.

## Controlled combat

Equal level 26, advanced weapons, +5 gear, T3 armor, max Cottage and an active Medical Camp, no potions. Hard Wastes boss without a ward. The first three seeds match Step 6. The nine-seed column includes those three. Times are medians for wins only.

| Party | Step 6 | Step 7 | Step 7 expanded | Hero deaths in 9 | Win time |
|---|---:|---:|---:|---:|---:|
| Paladin, Ranger, Mage, Assassin | 3/3 | 3/3 | 9/9 | 6 | 129 s |
| Two Rangers, Mage, Assassin | 1/3 | 1/3 | 5/9 | 17 | 114 s |
| Two Assassins, Ranger, Mage | 3/3 | 2/3 | 6/9 | 14 | 106 s |
| Two Rangers, Mage | 0/3 | 3/3 | 8/9 | 7 | 156 s |
| Three Rangers, Mage | 0/3 | 3/3 | 9/9 | 7 | 138 s |

With wards, matched hard wins rose from 14/15 to 15/15. Normal fights went 60/60 across all Step 7 groups. The Paladin and mixed lineups matched their prior three seeds exactly. Mana reconciled for each hero. 120 fights plus 60 Step 6 controls (`verification-results/M4-B-Step7/frontline.csv`, local only)

## Fresh campaigns

Seeds, flags and results (`verification-results/M4-B-Step7/seeds.csv`, local only) · Economy ledger (`verification-results/M4-B-Step7/ledger.csv`, local only)

Twelve independent starting profiles varied combat, loot, shopping, investment timing, enhancement order and potion restocking. No resources or unlocks granted. All cleared 20 story stages. Eleven completed six optional hard rematches each. Overall 400/405 victories including 94/94 Outbreaks and 66/71 hard fights. Four wards actually purchased. Two profiles saved and reloaded after each fight. Seed 423678 reproduced byte for byte.

All parties started with the Paladin. Two stayed standard. Eight switched at the first rematch and two switched on attempt 22 before the story boss. Both early switches used two Rangers and two Mages. The four ranged routes recorded zero deaths. The three double-Assassin routes each finished, two after a wipe.

**B7-06 WEAK POINT — mixed party readiness.** Seed 361684 lost three hard fights in succession with two Rangers, Mage and Assassin. Its new Ranger was level 21 against 24 in the two successful mixed starts with the same weapon choices. Only 10, 7 and 94 gold remained before those fights after spending. No ward was purchased. The same-seed control (`verification-results/M4-B-Step7/control.jsonl`, local only) kept the Paladin, matched all first 26 records and then won all eight remaining fights. This extra run is excluded from the 12-profile totals. Recommend showing recruit level gaps and ward affordability before hard departures. Levels, upgrades and supplies vary together, so this does not isolate one cause.

## Long-run economy

Same seed and purchase policies as Step 6. Each 58-fight run matched the old first 32 records exactly. Across 32 postgame victories per route, gross raid gold fell from 112,224 to 74,653 (33.5%). The last 17 yielded 30,331 against 60,028 previously. Both routes spent 27,780 gold on town progression.

| Policy | Previous final gold | New final gold | Wood | Stone |
|---|---:|---:|---:|---:|
| Free departures | 87,620 | 50,049 | 514 | 898 |
| 20 wards at 1,500 gold and 20 stone | 57,620 | 20,049 | 514 | 498 |

**B7-07 WEAK POINT — surplus.** Both postgame routes won 32/32 with zero deaths. Gold still accumulates and stone remains plentiful. Test optional repeatable spending with visible benefits and harder optional encounters before cutting general rewards further.

**B7-08 WEAK POINT — composition evidence.** Double Assassins still win fastest. Four ranged heroes may be too safe. The three-hero party clears more slowly. Expand paired seeds, lower gear tiers and Mage-led formations before another balance adjustment. Automated routes do not establish player experience or full-story viability without the Paladin.

## Release verification

- 6,123 checks across 15 suites. Gameplay passed 117/117 on all three runs.
- 144 four-region encounters plus 144 deterministic replays. Step 6 and 7 both recorded 140 wins, 59 hero deaths and six sole Paladin survivors. Only two full-mana overflow readings differed. Both dropped from 7 to 0.
- A cloned Step 6 profile retained progression, roster, equipment, training, inventory and projects. Offline recovery restored vitals, cleared one full-HP recruit’s incapacitation and credited 240 gold.
- Windows package launch and extraction checks passed. Tray hide, restore and resume passed in farming and combat at all three sizes. Guard and ward survived restoration. Ward preview (`verification-results/M4-B-Step7/hard.png`, local only) · Free preview (`verification-results/M4-B-Step7/formation.png`, local only) · Verification log (`verification-results/M4-B-Step7/verification.log`, local only)
- ZIP SHA-256 `C4C445794D677FF34B6F25427602B6E7D7C12B5FE2045360433DD1B0F7C19375`
