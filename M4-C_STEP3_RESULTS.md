# M4-C Step 3 — Class identity and secondary abilities

**Scope.** Four automatic follow-ups join the existing paid signature skills. Heroes have a fixed class kit. There are no new bindings or manual skill slots. Signature costs, combat stats, full-set bonuses, prices, save format and art remain unchanged. Step 4 remains pending.

## Tagged changes

**C3-01 NEW — Class abilities.** Each hero charges independently on paid signature strikes. At three charges the hero attempts a follow-up after resolving the primary attack or launching the volley. It consumes no extra mana and grants no basic attack or kill rewards. If there is no eligible target it stays ready until the next paid cast. The maximum stored is one use. The original effect strength and duration rules apply, so a stronger existing debuff can mask a weaker one.

| Hero | Automatic skill | Target and effect |
|---|---|---|
| Paladin | Purify | Select the living affected party member with the lowest HP percentage, including self. Remove one effect, preferring burn over weaken. |
| Ranger | Expose | Reduce the nearest enemy’s armor by 8 for four seconds within 150 px. Use 14 if already marked when the volley launches. |
| Mage | Fracture | Reduce the nearest burning enemy’s magic resistance by 16 for four seconds within 220 px. A fresh Tempest burn qualifies. |
| Assassin | Enfeeble | Reduce a nearby enemy’s outgoing attack damage by 10% for three seconds. All retained bleed layers must belong to the caster. Range is 80 px. |

**C3-02 IMPROVEMENT — Visibility and recovery.** Open Hero → Skills to see the current class, core mana triggers, cost and follow-up. The skill name appears over its target on activation. Charges reset on death and combat cleanup. The tray snapshot preserves partial and ready charges per hero. Paladin (`verification-results/M4-C-Step3/founder_paladin.png`, local only) · Ranger (`verification-results/M4-C-Step3/founder_ranger.png`, local only) · Mage (`verification-results/M4-C-Step3/founder_mage.png`, local only)

**C3-03 FIX — Stale melee strikes.** Defeated enemies still referenced by the world could pass the melee strike callback. The callback now rejects them before contact damage or debuffs.

**C3-04 IMPROVEMENT — Test coverage.** Campaign telemetry records paid casts and follow-ups by hero. The controlled fight harness can disable follow-ups for a paired comparison. Ability tests cover payment, eligibility, range, expiry, cleanse priority, shared bleed suppression and charge reset. Suspension tests verify partial and fully charged heroes together.

## Results

- Godot 4.8 syntax checks and 7,530 checks across 16 suites passed. Gameplay repeated 117/117 with matching traces. Verification log (`verification-results/M4-C-Step3/verification.log`, local only)
- All 12 randomized profiles completed 20 story stages and six hard rematches each. The game recorded 407/408 victories including 72/72 hard fights. A double-Assassin party wiped on attempt 28 in a Demon Wastes Outbreak on seed 408100, then completed the route. Seed 361684 finished without a wipe. All four ranged campaigns recorded zero deaths. The recorded follow-ups were 2,227 Purify, 2,263 Expose, 1,453 Fracture and 606 Enfeeble. No hero exceeded one use per three paid casts. These counts include applications that may be masked by stronger statuses.
- Campaign summary (`verification-results/M4-C-Step3/campaigns.csv`, local only) · Wallet ledger (`verification-results/M4-C-Step3/ledger.csv`, local only) · Seeds and flags (`verification-results/M4-B-Step7/seeds.csv`, local only)
- The original nine seeds (`verification-results/M4-C-Step3/frontline.csv`, local only) produced 45/45 normal wins. Hard wins without wards were 9/9 standard, 5/9 mixed, 4/9 double Assassin, 8/9 three ranged and 9/9 four ranged. Double Assassin previously had 6/9 in M4-B Step 7. That comparison spans several changes.
- The additional paired sample (`verification-results/M4-C-Step3/paired.csv`, local only) isolates follow-ups using seeds 71100–71117. All controlled battles used level 26, +5 equipment, advanced weapons, T3 armor, no wards and no potions. Mana balances and activation budgets were checked per hero across all 198 fights.

| Hard mode | Wins disabled | Wins enabled | Deaths disabled → enabled | Median winning time disabled → enabled |
|---|---:|---:|---:|---:|
| Two Rangers, Mage, Assassin | 7/18 | 6/18 | 47 → 49 | 114.0 → 114.4 s |
| Two Assassins, Ranger, Mage | 9/18 | 8/18 | 37 → 42 | 107.0 → 105.8 s |
| Three Rangers, Mage | 15/18 | 17/18 | 25 → 14 | 139.0 → 136.6 s |

Across paired hard trials the total stayed at 31/54 wins. The four-ranged lineup gained two while each other lineup lost one. Changes to combat timing can shift later critical hits and target selection. These small samples flag a risk of favoring ranged parties. They do not establish a reliable win-rate change.

- A copied Step 2 save retained all character records and progression. Offline income added 240 gold. The extracted Windows build launched twice. Godot ran six successful farm and combat tray cycles with the extracted PCK. The founder tabs were visually inspected. Assassin was tested in combat. No manual campaign playthrough was performed.
- Windows ZIP (`release/M4-C-Step3-verified/Kronos-RPG-Windows.zip`, local only) · Step 2 rollback (`release/M4-C-Step2-verified/Kronos-RPG-Windows.zip`, local only)
- ZIP SHA-256 `F40CAEE2B2C67B5F0BD22E27524814BD41446740730911367E44976F0A8C1135`

## Open weak points

| ID | Priority | Finding and follow-up |
|---|---|---|
| B7-06 | High | Mixed frontline reliability still varies. Check the effect of mentoring and readiness warnings before making class-wide changes. |
| B7-07 | Medium | Endgame surplus remains open. The six hard rematches per campaign are too short to establish long-term sustainability. |
| B7-08 | Medium | Ranged parties remain strong in the initial hard sample. Compare earlier swaps and lower gear tiers before changing defenses. |
| C1-04 | Medium | Equipment tradeoffs and truncated set summaries still need a detailed comparison view. |
| C3-05 | Medium | The Skills tab explains the trigger but has no live charge meter. Measure whether the activation popup is readable in busy fights. |
