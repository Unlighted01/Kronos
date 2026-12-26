# Kronos M4-A stabilization plan

> Milestone record. See the current plan for work after M4-A. [Current overview](PROJECT_SUMMARY.md) · [Handover](DEV_CONTEXT.md) · [Roadmap](ROADMAP.md#m4-f)

**Handoff to the primary developer · 18 December 2026 · Steps 1–6 verified**

**Release decision** — M4-A passed local verification and the player confirmed both tray restores. Preserve the current Godot 4.8 desktop experience, existing saves and pixel art.

## 1. Starting evidence and scope

The December 18 audit ran Godot 4.8 headless with a fresh temporary profile for each run. Core passed 240/240. Gameplay returned 104/105, 105/105, a stalled run, then 105/105. The stalled run first failed the Stage 1 completion check, then several dependent checks, then accessed an empty wares array. The auditor stopped that process. The cause of the first failure remains unproven.

Only the test instability was reproduced during execution. The remaining tickets come from source inspection. Reproduce each in an isolated fixture before changing behavior. If a suspected failure cannot be reproduced, record the scenario and evidence, then retain a regression case for the intended behavior.

| Order | Ticket | Priority | Deliverable | Depends on |
|---|---|---|---|---|
| 1 | K-001 | P0 | Reproducible tests and bounded failure handling | None |
| 2 | K-006, K-016 | P1, P2 | Safe loading, profile ownership and failure fixtures | 1 |
| 3 | K-005 | P1 | Single authoritative outcome for return, abort and wipe | 1–2 |
| 4 | K-002, K-009 | P0, P1 | Reliable tray suspension and restart recovery | 2–3 |
| 5 | K-008 | P1 | Focused fix for critical penetration on projectile impact | 1 |
| 6 | All | Release gate | Repeated verification and Windows smoke test | 1–5 |

**Roadmap order** — M4-A Step 5 → Step 6 release gate → M4-A.5 Combat Foundation & Balance Overhaul → M4-B → M4-C. Start M4-A.5 only after Step 6 passes and the verified candidate is retained for comparison and rollback.

Step 5 is a narrow combat correctness fix brought forward from M4-C. Leave combat tuning, projectile collision, new retreat penalties, campaign restructuring, texture repacking, save batching, VFX and audio for later milestones. Use the existing atomic persistence path throughout.

## 2. Implementation tickets

### Step 1 · K-001 · Make failures reproducible

**Inspect** [gameplay simulation and fixtures](kronos-game/verification/RpgGameplayTests.gd#L21), [first raid](kronos-game/verification/RpgGameplayTests.gd#L112), [wares access](kronos-game/verification/RpgGameplayTests.gd#L871), [combat checks](kronos-game/verification/RpgGameplayTests.gd#L1287) and [RPG randomization](kronos-game/rpg/RpgState.gd#L46).

1. Capture the failing scenario before refactoring. Log the scenario name, seed, simulation tick, phase, party HP, enemy count, pending spawns, clear ID and project status in the test harness. Keep production scripts free of print calls.
2. Inject known seeds into every random source that affects the scenario. Keep normal play randomized. Drive simulation with one clock and a fixed step. Check that manual stepping and scene processing cannot both advance a fixture.
3. Separate the legacy town raid test from the player-facing expedition path. The current test starts a raid directly in town, while [the UI opens the portal](kronos-game/rpg/RpgView.gd#L644). Exercise depart, gather, fight, bank clear and return through the actual player path.
4. Give construction, shop, medical and combat checks independent prerequisites. Fail a scenario immediately if setup fails. Check stock length before indexing. Report skipped dependent checks separately and return a failing exit status.
5. Replace arbitrary completion sleeps with a condition and an explicit simulation deadline. Keep exact duration assertions where timing is the requirement. Split the combined combat check into knockback, stagger, damage, kill count and victory assertions. Measure a one-shot from one damage event against a full-health target. Track cumulative deaths separately. Verify victory with a committed clear ID and reward delta.
6. Run random balance experiments separately and record seeds. Add an external watchdog with a configurable deadline, initially 120 seconds per suite. On timeout, capture output, terminate only that fixture's process tree and report failure.

**Acceptance**

- [x] Two runs of the same seed produce the same relevant event sequence and outcome. A failing seed can be replayed individually.
- [x] Deliberately missing Smithy stock produces one diagnostic failure, no invalid index access and a nonzero exit. An intentionally stalled fixture triggers the watchdog without affecting other Godot sessions.
- [x] No assertion is silently removed. Map replaced checks to their successors. Record the updated suite totals and demonstrate the repeated-run gate in section 4.

### Step 2 · K-006 and K-016 · Protect profiles and recovery

**Inspect** [SaveRepository](kronos-game/core/SaveRepository.gd#L95), [StateFormat](kronos-game/core/StateFormat.gd#L67), [ProfileLease](kronos-game/core/ProfileLease.gd#L6) and [startup](kronos-game/Main.gd#L33).

The current loader passes the state field to a typed backfill helper before checking its presence and type. An interruption between lock directory creation and owner metadata publication can leave a profile inaccessible for writing.

1. Check the JSON root, integral schema version and dictionary state before field access or typed calls. Preserve newer-schema protection and v9 rollback handling. Validate migrated or backfilled data before accepting it.
2. Exercise primary, previous and pending candidates independently. Keep the existing recovery order. Never overwrite the only usable recovery copy while staging a replacement. Preserve original files when recovery is unsafe.
3. Publish owner metadata through a temporary file and rename. Include a unique ownership token. Verify ownership on release and clean up failed acquisition attempts safely. Treat recent or ambiguous ownership as read-only. A timeout alone cannot prove an owner is dead. Provide an explicit recovery path for incomplete locks when exclusive ownership cannot be established automatically.
4. Introduce fixture-only failure injection at the persistence boundary. Cover failed writes, failed promotion and an unavailable profile. Reuse these fixtures in steps 3–4.

**Acceptance** ? [Verified Step 2 results](M4-A_STEP2_RESULTS.md)

- [x] Missing state, null, array, string, malformed JSON, oversized input and fractional schema yield controlled errors or recovery without script exceptions.
- [x] A valid previous or pending copy recovers when appropriate. Unsupported future saves remain read-only even with an older backup. Compare protected file hashes before and after attempted saves.
- [x] Existing migration fixtures pass. Verify the v9 rollback copy byte-for-byte and a v10 load/save/reload round trip.
- [x] Two concurrent launches yield at most one writer. Test a dead owner, absent or truncated owner metadata, interrupted acquisition and release by a stale owner. No test removes a live owner's lease.

### Step 3 · K-005 · Resolve expedition outcomes once

**Inspect** [return handler](kronos-game/rpg/WorldStrip.gd#L658), [death callback](kronos-game/rpg/WorldStrip.gd#L1950), [death delay](kronos-game/rpg/HeroUnit.gd#L323), [return transaction](kronos-game/rpg/RpgState.gd#L1915) and [abort](kronos-game/rpg/RpgState.gd#L2637).

The return handler clears enemies and projectiles before persistence succeeds. The final hero can reach zero HP up to 0.85 seconds before the death callback. During that window a manual return can request full extraction.

1. Resolve the outcome from authoritative party HP and encounter state before accepting UI requests. Lock the result when the last hero falls. Use a stable encounter identifier to reject duplicate completion, abort and return events. Do not let animation timing determine the payout.
2. Compute transfers, casualty recovery, banked construction, training, Tavern and Smithy changes in one candidate. Commit before disposing of the encounter. If persistence fails, pause settlement, retain the prior encounter and offer a safe retry using the same outcome.
3. Apply the same checks to panel actions, hotkeys, automatic breach and callbacks. Clear obsolete raid eligibility and outbreak flags consistently. Prevent abort followed by return from bypassing an already determined wipe.

**Recommended baseline** — Preserve full extraction for a living party that voluntarily retreats. Award no clear for unfinished combat. Preserve existing per-resource and per-material half retention on wipe, rounded down. Keep previously earned banked clears. Defer the proposed 75% retreat rule to design review.

**Acceptance** ? [Verified Step 3 results](M4-A_STEP3_RESULTS.md)

- [x] With 5 wood, 3 stone and 3 units of one material, living extraction transfers 5/3/3 and wipe transfers 2/1/1. Cargo and satchel empty exactly once.
- [x] Request return or abort immediately after lethal damage, during the 0.85-second animation and after the callback. All produce the same wipe settlement. Test simultaneous final enemy and hero deaths with a documented tie rule. Recommended default is wipe precedence before a clear commits.
- [x] Double-clicks, duplicate signals and reload after settlement never repeat rewards, project completion or service progress.
- [x] Inject a failed return write. The prior state and encounter remain recoverable. Retry succeeds once. A failed automatic raid start leaves a retryable transition.

### Step 4 · K-002 and K-009 · Preserve simulation across suspension

**Inspect** [Main.set_mode](kronos-game/Main.gd#L92), [WorldStrip runtime fields](kronos-game/rpg/WorldStrip.gd#L72), [farm initialization](kronos-game/rpg/WorldStrip.gd#L622), [spawn logic](kronos-game/rpg/WorldStrip.gd#L1159), [offline policy](kronos-game/rpg/RpgState.gd#L2752) and [load normalization](kronos-game/core/SaveRepository.gd#L98).

The presentation owns encounter state and is freed on tray hide. A short suspension can restore dungeon mode with no enemies or queued spawns. At 30 seconds offline recovery changes phase and restores HP and mana. Cold loading also normalizes the phase.

| Situation | Recommended policy | Required invariant |
|---|---|---|
| Town | Preserve current offline catch-up and eight-hour cap | Apply elapsed time once |
| Gathering or exploration | Freeze farm and regrowth clocks in the tray | No free healing, refill or timer reset |
| Normal, elite, boss or outbreak combat | Freeze the encounter in the tray | Same opponents, resources and reward eligibility |
| Portal transit or pending defeat | Resume or settle the recorded transition once | No duplicated trip or upgraded payout |
| Process restart | Recover to an explicit safe expedition checkpoint | No fabricated victory, free revive or silent loss of banked progress |

1. Move authoritative encounter data into a session owned above the disposable view, or capture a complete in-memory snapshot before freeing the view. Use stable entity IDs and plain values. Avoid retaining nodes, textures or callbacks referencing freed objects.
2. Preserve phase, timers, node regrowth, party and enemy positions, HP, mana, cooldowns, statuses, pending attacks, projectiles, spawn schedule, boss flags, RNG state, clear ID and pending outcome. Rebuild visual actors from that state before resuming simulation.
3. Separate town offline recovery from expedition restoration. Repeated hide, restore, save and quit actions must not consume elapsed time twice or discard it. Keep the existing tray resource release and paused rendering behavior.
4. Treat cold restart separately. Document exactly which transient encounter details are discarded. Restore a playable checkpoint with an explicit retry or return option. Resolve pending defeat before safe-phase normalization. Preserve committed inventory, kill rewards, cargo, banked clears and outbreak cost. If new persisted fields are essential, document schema compatibility, migration and rollback before changing the format.

[Step 4 verification record](M4-A_STEP4_RESULTS.md)

**Acceptance matrix** — Exercise each row at 5, 29, 30 and 300 simulated seconds hidden. Use a controlled clock. Compare against an uninterrupted control paused for the same interval.

| Scenario | Verify on restore |
|---|---|
| Town with construction and medical beds | Correct offline policy, project progress and camera preferences |
| Farm with 32 seconds remaining and a depleted oak | Same remaining time within one tick, correct regrowth, one automatic breach |
| Wave between spawns, active elite and boss with projectile in flight | No empty stalled combat, duplicated spawn, lost projectile or extra hit |
| Outbreak and sealed portal | Gauge consumed once, boss and clear awarded at most once |
| Final death and both portal directions | Same settlement as step 3, valid world and controls |

- [x] Run 20 hide/restore cycles. Inactive mode releases presentation and cache, disables physics and rendering, and retains the 4 FPS cap. Restore creates one active presentation without duplicate signals.
- [x] Quit while hidden and restart from isolated saves during farming, combat, pending wipe and after victory. Every case has a playable next action. Test a failed checkpoint write as well.

### Step 5 · K-008 · Preserve critical penetration at impact

**Inspect** [launch roll](kronos-game/rpg/RpgState.gd#L1746), [projectile impact](kronos-game/rpg/WorldStrip.gd#L1263) and [penetration rules](kronos-game/rpg/CombatResolver.gd#L163).

Before Step 5, projectile impact lost the 10 percentage point critical penetration bonus. Preserve a pre-rolled critical result through impact. Keep mitigation and penetration caps in the resolver. Apply impact-time defenses and shred without rerolling, doubling the multiplier or advancing the attacker's miss streak twice.

[Step 5 verification record](M4-A_STEP5_RESULTS.md)

**Acceptance**

- [x] Compare matched direct and projectile hits with variance disabled and identical coefficients. Cover physical and magic, critical and ordinary hits, zero defense, 100 defense, high defense, shred and Sunder Edge.
- [x] At 100 defense and zero base penetration, a critical uses 90 effective defense. At 45% base penetration it caps at 50%. Assert intermediate values and final rounded damage.
- [x] Verify Ranger and Mage runtime projectiles, including Ranger skill penetration. A projectile impact consumes no additional critical roll. Check ordinary hits and existing melee results for regressions.

## 3. Development and verification workflow

Follow project engineering rules (`.agents/AGENTS.md`, local only) and [local commands](README.md). Preserve unrelated working-tree edits. Record the starting revision and existing changes before implementation. Keep each step independently reviewable.

1. After each GDScript edit run Godot headless with `--check-only --script res://path/to/edited.gd` against `kronos-game`. Capture failures before fixing them.
2. Run [Core](kronos-game/verification/RpgCoreTests.gd) and [Gameplay](kronos-game/verification/RpgGameplayTests.gd) via the watchdog. For every invocation use a new, nonexistent direct child of `%TEMP%` named `kronos-test-<unique-id>`. Pass its absolute path as `--test-root` and its `profile` child as `--profile-root`. The [fixture](kronos-game/verification/TestFixture.gd) rejects pre-created roots. Store logs outside the fixture.
3. Check exit code, expected completion summary, assertion totals and stderr. Treat timeouts, script errors, unexpected skips and missing summaries as failures even if the process exits cleanly.
4. Rebuild the local Windows EXE, PCK and ZIP after verified changes as required by project rules. Keep unverified builds separate from the last known good package. External publication is outside this handoff.

## 4. Step 6 · Release checklist and handback

[Windows handback](M4-A_STEP6_RESULTS.md) · Both physical tray restores confirmed by the player. [Isolated launcher](kronos-game/verification/Start-TrayCheck.ps1)

- [x] All ticket acceptance checks pass on the same candidate. All six suites pass, including 20 consecutive deterministic Gameplay runs with fresh profiles. Restart the count after any candidate change. Keep every failed run in the report.
- [x] Run a separate multi-seed smoke batch. Report seed, outcome and any invariant violation. A legitimate combat loss alone is not a regression.
- [x] Smoke-test the packaged Windows build using an isolated profile. Cover 1×, 2× and 3× scaling, compact and expanded modes, actual tray hide/restore mid-farm and mid-combat, failed save feedback, quit and reopen.
- [x] Compare SHA-256 for both extracted archive entries against local EXE and PCK. Record build identifier and archive hash.
- [x] Hand back a table of ticket IDs, changed files, reproduction steps, before/after results, seed and log locations, recovery policy, migration impact, known limitations and rollback steps. Update the project summary only with verified results.

**Stop release** if a profile can be overwritten without ownership, a wipe can become a successful extraction, a reward can duplicate, an expedition can stall, or any deterministic run fails. Preserve the failing fixture and logs. Retain the last known good build and use copied profiles for rollback testing.


<a id="combat-foundation"></a>

## 5. M4-A.5 · Combat Foundation & Balance Overhaul

Step 1 passed after M4-A Step 6. [Baseline and data](M4-A.5_STEP1_RESULTS.md). [Step 2](M4-A.5_STEP2_RESULTS.md) fixed the combat boundaries. [Step 3](M4-A.5_STEP3_RESULTS.md) verified fixed mana costs. [Step 4](M4-A.5_STEP4_RESULTS.md) verified attack cadence, calibrated critical rolls and limited Assassin party-kill mana. [Step 5](M4-A.5_STEP5_RESULTS.md) verified layered effects, shields, damage ticks and tray restoration. [Step 6](M4-A.5_STEP6_RESULTS.md) improved survival during T2 progression and verified gear swaps. [Step 7](M4-A.5_STEP7_RESULTS.md) verified contact times, wave limits and the first purchases. [Step 8](M4-A.5_STEP8_RESULTS.md) passed the combat, Windows and rollback checks. M4-A.5 is complete. M4-B has started. Keep each step independently testable. Use the same Godot runtime and isolated profiles for baseline and candidate comparisons. Treat suspected balance issues as hypotheses until measured.

| Step | Work | Evidence required |
|---|---|---|
| 1 | Simulator and telemetry (C-012) · complete | Seeded baseline across levels, gear, stages and outbreaks. Record DPS, survival, mana, crits, casts, consumables and time to kill. |
| 2 | Calculation integrity (C-006–008) · complete | Verify arena reach at both edges. Preserve K-008 parity, centralize cooldowns, define action versus hit triggers and test damage ticks at expiry. |
| 3 | Mana economy (C-002, C-003, C-009) · complete | Compare fixed skill costs with current costs. Measure volley refunds, party kills, tank damage, Mage regeneration and potions across levels. |
| 4 | Attack speed and critical hits (C-004, C-006) · complete | Compare displayed and observed rates, measure animation limits and verify trigger budgets. |
| 5 | Status rules (C-005) · complete | Verify potency, duration, stacking, reduction order and suspension for each effect. |
| 6 | Equipment and progression · complete | Compare item budgets, affixes, mixed and full sets. Flag upgrades that reduce performance. |
| 7 | Encounters (C-010) · complete | Measure Goblin to Orc progression, overlapping multipliers, maximum burst and enemy density. |
| 8 | Verification · complete | Repeat the baseline matrix, regression suites and packaged Windows checks. Document intentional differences and rollback. |

Keep new abilities, partial sets (C-011), advanced effects, new enemies and boss mechanics for M4-C. No balance values are approved by this schedule.

## 6. M4-B

[Step 1. Campaign progression and stage access](M4-B_STEP1_RESULTS.md) passed. Normal boss clears open new regions. Existing access remains intact.

[Step 2. Campaign difficulty and rewards](M4-B_STEP2_RESULTS.md) passed across all four regions.

[Step 3. Party survival and gold per combat minute](M4-B_STEP3_RESULTS.md) passed.

[Step 4. Continuous campaign and economy audit](M4-B_STEP4_RESULTS.md) passed. Review B4-09 through B4-11 for remaining weaknesses.

[Step 5. Long-term economy and progression](M4-B_STEP5_RESULTS.md) passed. Hard rematches are opt-in. Step 6 follows up on party composition and savings.

[Step 6. Party composition, alternative frontlines and endgame spending](M4-B_STEP6_RESULTS.md) passed. Review B6-07 through B6-10 before further balancing.

[Step 7. Party balance and postgame gold](M4-B_STEP7_RESULTS.md) passed verification. Review B7-06 through B7-08 for mixed party readiness, surplus and sample limits. The remaining risks carry into M4-C.

## 7. M4-C

[Step 1. Partial armor sets (C-011)](M4-C_STEP1_RESULTS.md) passed. Keep B7-06 mixed readiness, B7-07 surplus, B7-08 party coverage and C1-04 gear comparison open.

[Step 2. Combat ability and passive skill architecture](M4-C_STEP2_RESULTS.md) passed. All 12 paired campaign logs matched. Carry B7-06, B7-07, B7-08 and C1-04 into Step 3, class identity and additional abilities.

[Step 3. Class identity and additional abilities](M4-C_STEP3_RESULTS.md) passed. Carry B7-06, B7-07, B7-08, C1-04 and C3-05 into Step 4.

[Step 4. Buffs, debuffs and elemental interactions](M4-C_STEP4_RESULTS.md) passed. Keep B7-06, B7-07, B7-08 and C1-04 open. Monitor C3-05 in crowded battles.

[Steps 5 and 6. Enemy abilities, elite variants and regional boss phases](M4-C_STEPS5-6_RESULTS.md) passed integrated verification. See the [roadmap](ROADMAP.md) and [issue tracker](ISSUE_TRACKER.md).

[Steps 7 and 8. Equipment synergies, frontline balance and optional spending](M4-C_STEPS7-8_RESULTS.md) passed integrated verification. Carry the remaining risks in the [issue tracker](ISSUE_TRACKER.md).

## M4-D

[Steps 1 and 2. Expedition preparation and hard victory trophies](M4-D_STEPS1-2_RESULTS.md) passed integrated verification. See the [issue tracker](ISSUE_TRACKER.md).

[Steps 3 and 4. Repeatable objectives and reward choices](M4-D_STEPS3-4_RESULTS.md) passed integrated verification. See the [issue tracker](ISSUE_TRACKER.md).

[Steps 5 and 6. Class specialization and equipment presets](M4-D_STEPS5-6_RESULTS.md) passed integrated verification. See the [issue tracker](ISSUE_TRACKER.md).

[Steps 7 and 8. Party support and integrated progression verification](M4-D_STEPS7-8_RESULTS.md) passed. Keep the [four tracked issues](ISSUE_TRACKER.md) under review.

## M4-E

[Steps 1 and 2. Hero texture packing and Dragoon integration](M4-E_STEPS1-2_RESULTS.md) passed integrated verification. See the [issue tracker](ISSUE_TRACKER.md).

[Steps 3 and 4. Frontline refinement and formation tactics](M4-E_STEPS3-4_RESULTS.md) passed integrated verification. Keep four [issues](ISSUE_TRACKER.md) under review.

[Steps 5 and 6. Town investment, frontline targeting and combat feedback](M4-E_STEPS5-6_RESULTS.md) passed integrated verification. Track remaining risks in the [issue tracker](ISSUE_TRACKER.md).

[Steps 7 and 8. Brace, warning visibility and festival milestones](M4-E_STEPS7-8_RESULTS.md) complete M4-E. Keep the four follow-ups in the [issue tracker](ISSUE_TRACKER.md).
