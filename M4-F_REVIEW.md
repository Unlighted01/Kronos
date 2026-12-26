# Kronos technical and game design review before M4-F

> Pre-implementation review. M4-F Steps 1 and 2 have since shipped. See the [verified findings](M4-F_STEPS1-2_RESULTS.md). [Current overview](PROJECT_SUMMARY.md) · [Handover](DEV_CONTEXT.md) · [Roadmap](ROADMAP.md#m4-f)

**Decision** — Keep Godot 4.8 and the current combat and save architecture. Make the next milestone about helping players understand a result, change a build and find a reason to try it again. Start with a small measurement and correctness pass. Defer a sixth class, another equipment tier, a new region and higher global enemy multipliers.

[Prioritized M4-F plan](ROADMAP.md#m4-f) · [Tracked issues](ISSUE_TRACKER.md) · [M4-E baseline](M4-E_STEPS7-8_RESULTS.md)

## What the evidence supports

This is a source and recorded-run review. I regenerated the campaign, formation and ledger CSVs in an isolated directory using the archived JSONL files, comparison script (`verification-results/M4-E-Steps7-8/compare.py`, local only) and [ledger checker](kronos-game/verification/economy_ledger.py). All three matched byte for byte. The local ZIP hash matched the recorded version. The 10,591 checks, three matching gameplay traces and Windows results are from the existing regression (`verification-results/M4-E-Steps7-8/regression.txt`, local only) and packaged test (`verification-results/M4-E-Steps7-8/windows.txt`, local only). This review did not rerun Godot, benchmark hardware or conduct human playtests.

### 1. High priority — The strongest tested party outgrows the final encounter

Seed 1 (`verification-results/M4-E-Steps7-8/fest1.jsonl`, local only) and seed 3 (`verification-results/M4-E-Steps7-8/fest3.jsonl`, local only) won 186/186 encounters with no deaths. That includes 100 hard wins. Both repeated Paladin, Ranger, Mage and Dragoon with four Strike paths, Paladin–Mage support and no ward across all hard fights. No campaign encounter began with a missing active member.

| Ten hard rematches per window | Lead level | Average seconds | Average recorded HP damage | Inferno resolutions |
|---|---|---:|---:|---:|
| Seed 1, first ten | 27–38 | 119.5 | 1,312 | 10 |
| Seed 1, last ten | 65–71 | 106.3 | 719 | 1 |
| Seed 3, first ten | 27–38 | 120.1 | 1,454 | 10 |
| Seed 3, last ten | 65–71 | 106.3 | 751 | 2 |

The later groups took about **47% less HP damage** on average. The second boss move resolved 3 times in 20 late fights versus 20 in 20 early fights. Resolution counts exclude interrupted warnings. These windows do not isolate level, upgrades, random variation or target loss.

[EnemyUnit.gd](kronos-game/rpg/EnemyUnit.gd#L63) schedules phases at 70% and 35% HP. [WorldStrip.gd](kronos-game/rpg/WorldStrip.gd#L2063) gives a boss 1.2 seconds of warning and a two-second delay after the first attempt. Dead or distant targets cancel the move. [ExpeditionCatalog.gd](kronos-game/rpg/ExpeditionCatalog.gd#L211) allocates 90 seconds to the stage-five waves. [RpgState.gd](kronos-game/rpg/RpgState.gd#L2986) applies fixed hard multipliers and elite times. Faster kills can bypass a phase while the wave duration still takes up most of the fight.

**[NEW]** Track threshold reached, warning started, target lost, caster defeated and resolved separately. Prototype one optional Wastes challenge with an advertised early backline threat and a formation or support counter. Reuse existing moves, allow burst kills, avoid forced immunity, and preserve the normal and current hard routes. Judge the challenge by whether players change plans and can explain the result. Do not require Inferno to hit every time.

### 2. High priority — Players need a way to learn from a fight

[Clear rewards](kronos-game/rpg/WorldStrip.gd#L2289), deaths and tactics rely on temporary popups. [The HUD](kronos-game/rpg/RpgHud.gd) adds useful slot warnings, charges and hover details. A player looking away from a desktop game can miss the sequence that led to a loss. Warning capture (`verification-results/M4-E-Steps7-8/charges.png`, local only) and hover capture (`verification-results/M4-E-Steps7-8/hover1.png`, local only) show the cues. Only one live warning wins the HUD priority comparison.

**[NEW]** Offer an optional last-fight recap accessible from Prep and the return screen. Show outcome, first down and damage source, ward used, guard, support pair, potion usage and settled rewards. Distinguish a lethal tick from a direct hit. Suggest one relevant action and link to the existing screen. Example — “Slot 3 fell to Inferno. Check its support partner.” Keep it session-only initially. Use IDs, a bounded event history and the existing tray snapshot. Publish once after successful settlement, including retry paths. Separate earned loot from banked loot and avoid guessing the cause when events were not recorded. Keep automatic play uninterrupted.

**[IMPROVEMENT]** Show the slot and hero initial together where space permits, retain a shape cue for color-blind players and keep the timer accessible during warnings. Test people on unknown targets at all three sizes before changing warning duration. For new players surface one next action on the existing Prep view. Keep advanced controls available without making them mandatory.

### 3. High priority — Correctness and credibility of build advice

**[FIX candidate]** [Contract eligibility](kronos-game/rpg/RpgState.gd#L1918) counts every active slot, including a downed character. [Entry](kronos-game/rpg/RpgState.gd#L2995) only requires one living member. [Settlement](kronos-game/rpg/RpgState.gd#L3111) evaluates the roster again. A sidelined third ranged hero can consequently count toward the formation goal. This is a source-level eligibility ambiguity, untested in the two long routes. The intended rule should be explicit. Recommend counting heroes eligible at combat entry, preserving their contribution if they fall in battle. Test down before entry, down mid-fight, healing before entry, partial sets, retry, abort, wipe and tray restore. Preview and payout must agree. If the design intentionally rewards roster ownership, describe that directly instead.

**[FIX]** [Shadowstalker](kronos-game/rpg/EquipmentCatalog.gd#L25) grants an additional 0.08 attack speed modifier. Its set summary omits it. [CharacterStats](kronos-game/rpg/CharacterStats.gd#L118) applies it and [the set panel](kronos-game/rpg/ManagementPanel.gd#L2387) displays the summary. Generate full effect details from applied modifiers, including caps and signature effects. Keep the short label and test the smallest window. No numerical buff is warranted.

**[IMPROVEMENT]** The equipment template list stopped changing after attempt 17 in both campaigns, before the first final-region boss clear on attempt 26. Enhancements, training and other changes continued. [EconomyRoute](kronos-game/verification/EconomyRoute.gd#L245) records six template IDs per member, omitting instance rolls and enhancement levels in that list. Record those details and the actual acting guard. Avoid declaring equipment progression finished based on templates alone. Build alternatives should change play, for example a safer guard versus a faster finisher, with the expected tradeoff visible in the existing preset comparison.

### 4. Medium priority — Endgame spending and replay incentives

Both ledgers (`verification-results/M4-E-Steps7-8/ledger.csv`, local only) show 22 sponsorships, or 44,000 gold spent per campaign, with final wallets of 6,164 and 5,177. Wood and stone ended near 940 and 1,650 respectively. No ward purchases. Each route claimed supplies 16 times. [The route policy](kronos-game/verification/EconomyRoute.gd#L149) asks for supplies first. It also buys festivals automatically. These are scripted choices. Neither route reached Frost at 30 or Royal at 50, so neither measures voluntary spending after Royal.

**[IMPROVEMENT]** Compare saving, ward-first, preset-first and cosmetic-first policies on identical starts. Track purchases forgone, fights to afford the next goal and gold per minute including failures. At 50 sponsors, offer a free selector for previously earned star patterns as the first prototype. Test demand before adding another currency or mandatory upkeep. Keep combat strength independent of sponsorship. Rotate optional contracts across existing regions with a clear reward preview. Respect stage unlocks, existing banked claims, normal progression and offline play. Avoid a second daily obligation.

### 5. Technical health and performance

| Area | Evidence and recommended boundary |
|---|---|
| Simulation and UI | [WorldStrip](kronos-game/rpg/WorldStrip.gd#L1119) requests four layer redraws and emits world_changed after a normal simulation step. [RpgView](kronos-game/rpg/RpgView.gd#L162) reconstructs party tasks, charges and threat state, then redraws the HUD and any open panel. Measure first. Reuse unchanged panel data and invalidate static layers only where profiling shows a gain. Keep timers and target changes immediate. |
| Persistence | [RpgState](kronos-game/rpg/RpgState.gd#L85) validates candidate data before calling the writer. [SaveRepository](kronos-game/core/SaveRepository.gd#L130) validates the full save. Preserve atomic writes, ownership, rollback and settlement protections. Measure save latency separately. Avoid new file writes during combat. |
| Scope of change | RpgState has 3,398 lines and 245 functions, ManagementPanel 2,882 lines and WorldStrip 2,769 lines. Size signals review cost. Extract one shared eligibility calculation and one presentation-only recap as those features change. Keep state mutation and reward ownership in one place. Avoid a broad rewrite. |
| Rendering and tray | [Packed atlas review](M4-E_STEPS1-2_RESULTS.md) recorded about 26% less raw texture storage. Actual GPU residency, startup time and frame times remain unmeasured. [Main](kronos-game/Main.gd#L120) already suspends presentation when hidden. Keep the atlas and frame map paired. Preserve tray resource release and restoration. |

**[NEW] Performance baseline.** Use Godot's profiler and Windows counters on the same machine and test profile. Record cold launch, stationary town, moving camera, open inventory, crowded boss, save, ten hide/restore cycles and hidden idle. Capture three 60-second active samples per scenario at each size. Separate simulation and rendering cost from frame pacing. At the existing 30 FPS target the frame interval is 33.3 ms. Report median and p95, worst stalls, memory before and after, hidden CPU and missed frames. Investigate repeatable regressions above 10% versus baseline or sustained memory growth. These thresholds are proposals.

## Disposition of the four open issues

194 controlled fights (`verification-results/M4-E-Steps7-8/formation.csv`, local only) include different loadouts and targeted retries. Treat the rows as separate comparisons.

| ID | Decision for M4-F | Evidence and next check |
|---|---|---|
| B7-06 | P1 · Keep the +3 risk visible | Dragoon +3 won 34/36. Wards cleared 83942 and 86113. +4 won 24/24 on two blocks. Compare +3, +3 ward and +4 on all the same seeds before judging the gap. Test affordability with carried wallets. |
| B7-07 | P2 · Demand remains unknown | Test choices before and after Royal on disposable profiles. If players prefer saving, keep it voluntary. Do not force spending to balance a spreadsheet. |
| B7-08 | P1 · Keep Ranger and Mage distinct | Ranger +5 won 36/36 with seven deaths. Mage ranged +3 won 12/12 without deaths on one block. Mixed Mage +4 defensive specialization reduced deaths from nine to five on one block but raised them from five to ten on another and lost 91829. Keep 83944 and 91829. Compare guards with paths locked, then vary the path alone. |
| C3-05 | P1 · Human verification pending | Test at least three players on five randomized warnings per size. Aim for at least 80% correct threatened slots before impact at each size. Record errors and reaction time separately from untimed guard and partner recognition. Small-sample usability gate only. |
