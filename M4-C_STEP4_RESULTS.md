# M4-C Step 4 — Buffs, debuffs and elemental interactions

The combat rules in [StatusSystem.gd](kronos-game/rpg/StatusSystem.gd) and [WorldStrip.gd](kronos-game/rpg/WorldStrip.gd) extend the existing fire, lightning and physical effects. This build keeps the existing costs, equipment, class roster and save format. Step 5 remains pending.

## Tagged changes

| ID | Type | Rule |
|---|---|---|
| C4-01 | NEW | Purify gives the cleansed ally Fire Ward for 5 seconds. It reduces incoming hellfire and burn damage by 40%. |
| C4-02 | NEW | Fracture applies Shock for 3 seconds to its burning target. Burn ticks gain 20% damage during that window. No immediate extra hit, mana, critical roll or tick reset. |
| C4-03 | NEW | Successful Enfeeble grants the Assassin Brace for 3 seconds. It reduces direct damage by 8%. Periodic damage bypasses it. The target must still be bleeding exclusively from that Assassin. |
| C4-04 | IMPROVEMENT | Demons resist 20% of fire damage. Elite enemies reduce slow and weaken potency by 15%. Bosses reduce both by 30%. Boss resistance takes precedence over elite. |
| C4-05 | FIX | A fully rejected Expose, Fracture or Enfeeble preserves the charge. The follow-up retries on the next paid cast. A retained fallback or successful Shock counts as an application. |
| C4-06 | IMPROVEMENT | Above each hero, teal segments show partial charge. Three gold segments indicate a held use. Zero charge hides the meter. The Skills tab explains the new effects. |

Small (`verification-results/M4-C-Step4/meter1.png`, local only) · Medium (`verification-results/M4-C-Step4/meter2.png`, local only) · Large (`verification-results/M4-C-Step4/meter3.png`, local only) · Mage skills (`verification-results/M4-C-Step4/founder_mage.png`, local only)

### Stacking and damage

- Fire uses the stronger of innate resistance and Fire Ward. Shock multiplies only the burn portion after resistance. A demon takes 0.80 × 1.20 = 0.96 of base burn while shocked, before magic defense, marking, rounding and shields. Bleed retains its true damage rules.
- Only the strongest layer contributes for ordinary statuses. A weaker layer may resume after a stronger one expires. Up to four layers per status are retained, prioritizing the strongest three and longest fallback. Bleed retains two additive layers. Maximum application duration is 30 seconds.
- Rate caps are 50% Mark, 60% Weaken, 55% Slow, 25% Shock, 60% Fire Ward and 20% Brace. Timing at a shared expiry is deterministic. A tick due at the boundary sees the expiring status. Stored effects and charges survive tray suspension.

## Verification

- Godot 4.8 syntax checks and 7,563 checks across 16 isolated suites, including 148 status and 120 ability checks. Gameplay passed 117/117 on three matching runs. Rate independence tested at 1, 30, 60 and 120 updates per second. Log (`verification-results/M4-C-Step4/verification.log`, local only)
- The 12 randomized campaign routes cleared all 408 encounters, including all 72 hard rematches. There were eight individual hero deaths, down from 11 in Step 3, and no wipes. The four ranged routes had no deaths. All parties began with a Paladin. These scripted routes do not establish full-story ranged viability. Route summary (`verification-results/M4-C-Step4/campaigns.csv`, local only) · Seeds and flags (`verification-results/M4-B-Step7/seeds.csv`, local only)
- Two seed-1 marathons reloaded each fight from disk. Both won all 32 postgame fights with zero deaths and earned 74,805 gross raid gold apiece. Starting from 3,172 gold at story completion, the free route ended at 50,197 gold and 895 stone. The other bought 21 wards and ended at 18,697 gold and 475 stone. Both had 511 wood. The surplus persists. Economy ledger (`verification-results/M4-C-Step4/ledger.csv`, local only)
- A cloned Step 3 save retained all character records and progression. Only offline income changed the wallet (+20 gold).
- The extracted Windows executable launched twice. Godot ran tray checks against the extracted PCK at three sizes during farming and combat. The charge screenshots use staged charge values. No manual campaign playthrough was performed.
- Verified archive (`release/M4-C-Step4-verified/Kronos-RPG-Windows.zip`, local only) · Step 3 rollback (`release/M4-C-Step3-verified/Kronos-RPG-Windows.zip`, local only)
- Archive SHA-256 `274AB4C9D08E362417F7DBD62783AD929795C2BB4B7263A848CE56A386D370E8`

### Same-seed comparison against Step 3

Level 26, advanced weapons, +5 equipment, T3 armor, no wards or potions. All 45 normal fights cleared in both builds. Hard clears went from 66/99 to 71/99. Matched the exact seed, difficulty and lineup for each of 144 fights. Mana and follow-up budgets reconciled. Fight records (`verification-results/M4-C-Step4/frontline.csv`, local only)

| Hard party | Previous wins | Current wins | Previous → current hero deaths |
|---|---:|---:|---:|
| Standard Paladin party | 9/9 | 9/9 | 6 → 1 |
| Two Rangers, Mage, Assassin | 11/27 | 10/27 | 67 → 71 |
| Two Assassins, Ranger, Mage | 12/27 | 19/27 | 63 → 36 |
| Two Rangers, Mage | 8/9 | 9/9 | 7 → 6 |
| Three Rangers, Mage | 26/27 | 24/27 | 20 → 23 |

These are combined changes. The comparison cannot attribute wins to one effect. Combat timing can change later targeting and critical rolls.

## Five tracked weak points

| ID | Status | Evidence and recommendation |
|---|---|---|
| B7-06 | High, open | Mixed party reliability remains weak at equal level and gear. Compare its guard uptime and incoming burst with double Assassin before tuning recruitment. |
| B7-07 | Medium, open | Recheck optional spending against the new long-run balances before changing gold rates. |
| B7-08 | Open | Four ranged heroes still won 24/27 hard fights. Three won 9/9 in a smaller sample. Test lower gear tiers and earlier substitutions. |
| C1-04 | Open | Gear comparisons still truncate long bonuses. A detailed comparison view remains outstanding. |
| C3-05 | Implemented, monitor | Live charge segments and the ready state are visible. Review readability with overlapping heroes during manual play. |
