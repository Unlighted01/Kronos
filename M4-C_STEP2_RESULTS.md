# M4-C Step 2 — Combat ability and passive skill architecture

**Scope.** The four current heroes retain their existing signature skills, combat timing and balance. This step gives the next class or ability a shared implementation path. It adds no playable class, player-selected skill slots, new art or save fields. Step 3 remains pending.

## Changes

- **C2-01 NEW** — [CombatAbilities.gd](kronos-game/rpg/CombatAbilities.gd) defines active IDs, display names, fixed costs, effect handlers and primary tuning values. Class loadouts link to reusable passive rules for basic attacks, defense, regeneration, shields and party kills.
- **C2-02 IMPROVEMENT** — Readiness, potion thresholds, starting mana, level-up mana, displayed skill and payment use the same ability definitions. Maximum mana can change without changing skill cost. Separate handlers in [WorldStrip.gd](kronos-game/rpg/WorldStrip.gd) perform targeting, hit resolution, projectile creation and status application.
- **C2-03 FIX** — A stale combat unit could choose one class effect while its character paid for another. A missing or mismatched character, downed unit, unregistered ability or missing handler is rejected before payment. A paid strike applies the guard shield and healing once before invoking the effect. A stale unit cannot join an Assassin kill payout.
- **C2-04 FIX** — The character overview now uses the selected formation's cast shield rule. Compare the backline Mage (`verification-results/M4-C-Step2/guard.png`, local only) and Ranger guard (`verification-results/M4-C-Step2/guard_skill.png`, local only). The 50% opening shield is separate.
- **C2-05 NEW** — [Ability regression suite](kronos-game/verification/RpgAbilityTests.gd) covers registrations, cost and display parity, all basic/critical/finisher combinations, role-dependent defenses, missing rules and rejected casts. Trigger tests also check a stale kill recipient before exercising a valid double-Assassin split.

## Combat reference

| Class | Active | Cost | Basic hit MP | Additional crit MP | Combat MP/sec | Defensive and kill triggers |
|---|---|---:|---:|---:|---:|---|
| Paladin | Aegis Radiance | 80 | 8 | 0 | 1 | 10 MP on surviving direct contact. Aegis applies its own shield and heal. |
| Ranger | Piercing Rain | 90 | 10 | 8 | 1 | 32% cast shield, 45% and 6 MP per surviving direct hit as guard. |
| Mage | Astral Tempest | 120 | 12 | 0 | 4.5 | Same backline and guard rules as Ranger. |
| Assassin | Crimson Execution | 70 | 7 | 12 | 1 | 35% cast shield. Eligible Assassins split up to 7 MP per committed kill with individual two-second cooldowns. |

A basic finisher grants another 6 MP. Skill damage cannot earn basic attack rewards. Direct hits absorbed by shields qualify, while lethal damage and periodic ticks grant no defensive mana. A substitute guard heals the weakest ally for 14% on a paid cast.

## Extension notes

1. Register the active ID and its parameters in ACTIVES. Assign it to a class through LOADOUTS. Keep the parameter names expected by its handler. New effects need a three-argument world method taking the hero, facing direction and skill record.
2. Reuse existing passive IDs by event. For a new trigger, implement the query in the rules module and call it at the authoritative game event. Keep mutation in the owning state or combat unit. A missing passive produces no effect.
3. Validate the handler and payment at the strike frame. Keep the existing damage resolver, status system and projectile pipeline responsible for their effects. Party kill rewards belong after successful settlement. New timers need explicit raid reset and tray snapshot coverage.
4. Extend the expected class matrix and exercise the handler in combat. Update the expected test count in the isolated runner. Compare seeded results with this build before tuning balance.

**Architecture boundary.** There is one active per class and one passive binding per event. Several effects can share a rule, but multiple simultaneous passives for the same event would need explicit ordering and stacking rules. The existing saved skills array remains unused. Equipment signatures continue through the existing combat resolver.

## Verification

- Godot 4.8 syntax checks and 7,504 passing assertions across 16 isolated suites. Gameplay passed 117/117 on three identical traces. Verification log (`verification-results/M4-C-Step2/verification.log`, local only)
- Same 12 randomized campaign policies (`verification-results/M4-B-Step7/seeds.csv`, local only) as Step 1. Campaign results (`verification-results/M4-C-Step2/campaigns.csv`, local only) · Wallet ledger (`verification-results/M4-C-Step2/ledger.csv`, local only) · Per-route comparisons (`verification-results/M4-C-Step2/comparison.csv`, local only)
- All 12 campaign logs, the summary and the wallet ledger matched Step 1 byte for byte. Four further replays after tightening kill eligibility also matched. All routes completed, with 408 wins in 409 encounters including 72/73 hard fights. This verifies stability on the sampled routes. It provides no evidence that balance improved.
- A copied Step 1 profile kept character records, party, inventory, buildings, campaign and workshop. Offline income credited 12 gold. No migration was required.
- The extracted EXE launched twice. Godot ran the native tray checks against the extracted PCK. Farming and combat resumed at all three sizes with zero tray failures. Two character screenshots were inspected. No manual campaign playthrough was performed.
- Windows build (`release/M4-C-Step2-verified/Kronos-RPG-Windows.zip`, local only) · Step 1 rollback (`release/M4-C-Step1-verified/Kronos-RPG-Windows.zip`, local only)
- ZIP SHA-256 `FE8C3C730F67BF152F8D7B2CA0A2D2A468F585EB43F1309658406D7898A7AD07`

## Remaining weak points

| ID | Priority | Evidence and next check |
|---|---|---|
| B7-06 | High | Seed 361684 entered hard mode with a level 21 Ranger and wiped once. Compare mentoring and a readiness warning before adjusting class defenses. |
| B7-07 | Medium | Earlier long runs accumulated excess gold and stone. Short campaigns cannot establish sustainable spending. Repeat long runs before changing payouts. |
| B7-08 | Medium | All four ranged routes had zero deaths. These profiles began with a Paladin. Add lower-tier and earlier substitution trials using fresh seeds. |
| C1-04 | Medium | Changing sets can still reverse an apparent gear upgrade. Long full-set summaries still truncate. A detailed before/after view remains open. |
