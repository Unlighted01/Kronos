# Kronos development context

Start with [the roadmap](ROADMAP.md) and [open issues](ISSUE_TRACKER.md). For the full development workspace, consult the local project rules in `.agents/AGENTS.md`. Use [the project summary](PROJECT_SUMMARY.md) for deeper history. The user requested local tracking only.

## Handover for the next session

[Verified M4-F Steps 1 and 2](M4-F_STEPS1-2_RESULTS.md) · [Next batch](ROADMAP.md#m4-f) · [Issue tracker](ISSUE_TRACKER.md) · [Local setup](README.md#run-a-complete-local-copy) · [Releases](https://github.com/Unlighted01/Kronos/releases)

- **Shipped.** Ready-party contract scoring locks at combat entry. Set details use applied stats, caps and signatures. Shadowstalker speed and missing comparison glyphs are fixed. Godot 4.8, save schema v10 and asset manifest v5 remain current.
- **Step 3 planned.** Add a bounded, session-only record for the last fight. Start at combat entry, retain it across tray suspension, then publish once after successful settlement. Cover victory, retreat, wipe and save retry. Include first down and source, guard, pair, ward, potions, settled rewards and one relevant Prep action. Separate carried and banked loot. Keep auto-play uninterrupted.
- **Step 4 planned.** Test warnings with three players, five unseen targets per size and a proposed 80% recognition goal at each size. Record response times. Check guard and partner recognition separately. Compare the +3 ward and +4 options and distinguish mixed Mage from ranged Mage. Check affordability before suggesting a ward.
- **Decision boundaries.** Leave current hard combat available as the control. Optional challenges begin at Step 5. Voluntary festival demand after Royal and quiet performance profiling are unresolved. The automated warning tests do not measure player recognition.
- **Art handoff.** The main developer owns integration and verification. Keep new art and props in an isolated handoff with a preview, asset IDs and a list of changed files. Dragoon is integrated. Preserve the packed hero sheet and the matching manifest together. Use the workspace art skills when changing sprites or VFX.

## Evidence to reuse

Use compare.py (`verification-results/M4-F-Steps1-2/compare.py`, local only) for seed blocks and exact scenario flags. Use audit.entry.guard for the deployed substitute. Empty means no substitute. Match on actual ready IDs, loadouts, upgrades, paths, support and ward costs. [CombatBaseline](kronos-game/verification/CombatBaseline.gd) records diagnostics only in verification. The player recap needs its own runtime data.

Preserve seeds 83942 and 86113 for +3 Dragoon, 83944 for Ranger and 91829 for mixed Mage. Use the formation table (`verification-results/M4-F-Steps1-2/formation.csv`, local only), campaign table (`verification-results/M4-F-Steps1-2/campaigns.csv`, local only) and ledger (`verification-results/M4-F-Steps1-2/ledger.csv`, local only). Historical trials overlap new ones. Count gameplay once when totaling the 17 suites.

Run benchmark.ps1 (`verification-results/M4-F-Steps1-2/benchmark.ps1`, local only) with -Godot pointing to the Godot 4.8 console. It uses the M4-E performance control. Separate loaded runs from idle measurements. The recorded samples (`verification-results/M4-F-Steps1-2/samples.csv`, local only) include mixed machine load.

## Where to work

Godot 4.8 on Windows. Source lives in [kronos-game](kronos-game). Check the current diff and read the specific functions involved before editing. Preserve unrelated changes and isolated art handoffs.

| Area | Source under kronos-game |
|---|---|
| Hero costs, effects, loadouts | rpg/CombatAbilities.gd, CharacterStats.gd, RpgBalance.gd |
| Autocast, attacks and timing | rpg/HeroBrain.gd, HeroUnit.gd, EnemyUnit.gd |
| Raid lifecycle, targeting and payouts | rpg/WorldStrip.gd, RpgState.gd, ExpeditionCatalog.gd |
| Hit resolution and statuses | rpg/CombatResolver.gd, StatusSystem.gd |
| Player information | rpg/ManagementPanel.gd, RpgHud.gd, RpgView.gd, HeroUnit.gd and ui/PixelType.gd |
| Equipment and inventory | rpg/EquipmentCatalog.gd, ItemGenerator.gd, RpgState.gd |
| Tray suspension and persistence | rpg/TraySnapshot.gd, core/StateFormat.gd, SaveRepository.gd, ProfileLease.gd |

## Combat invariants

Only paid signatures charge follow-ups. Keep basic hit and party kill triggers separate. Credit kills after settlement. Keep partial and ready charges, tactical targets and clocks in the tray snapshot. Use character IDs instead of scene references for delayed targeting. Restore through existing attachment paths without repeating entry effects. Separate periodic damage from direct hits. Avoid extra random draws for deterministic mechanics.

## One integrated cycle

1. Group related steps. Keep one baseline, one comparison and one local release. Update the three short documents when their contents change.
2. Check each edited GDScript using Godot with `--headless --check-only --script res://path.gd`. Run focused tests after each module. Record actual failures before fixing them.
3. From kronos-game run `python -B verification/run_tests.py --godot $g --repeat 3 --timeout 300` where $g is the Godot console executable. This runner isolates profiles. For standalone scripts use a unique nonexistent TEMP/kronos-test-GUID root and its profile child.
4. Use EconomyRoute.gd for carried wallets, FrontlineRoute.gd for fixed gear and economy_ledger.py for continuity. Retain compact results and seed flags. Compare like-for-like lineups, difficulties and seeds. Keep stress trials separate from fresh campaign totals.
5. Export Windows Release into a versioned directory. Check the archive, a cloned older save and WindowsTraySmoke.gd against the extracted PCK. Compare hashes before updating the live EXE, PCK and ZIP. Keep the previous release for rollback. No external publication without authorization.
