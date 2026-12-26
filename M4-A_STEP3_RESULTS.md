# M4-A Step 3 · Expedition settlement

K-005 · Godot 4.8 Windows · 18 December 2026

## Player-facing rules

| Event | Result |
|---|---|
| Return with a living party member | Transfer all remaining cargo and satchel materials. No clear for unfinished combat. |
| Abort with a living party member | Stop combat in the expedition. Keep cargo and already banked progress. |
| No active survivor | Evacuate to town. Keep half of each resource and material, rounding down independently. Apply previously earned clears and existing casualty recovery. |
| Last enemy and last hero fall in the same simulation tick | Wipe takes precedence over an uncommitted stage clear. Previously awarded kills, gold and XP stand. |
| Save fails | Pause settlement and press R to retry in the running session. Retry the recorded result without rolling new rewards. A failed automatic breach can also be retried. |

## Implementation

- [RpgState](kronos-game/rpg/RpgState.gd) owns eligibility, outcome, candidate state and receipt. The existing return transaction covers cargo, satchel, revive, construction, training, Tavern and Smithy changes. Ordinary commits cannot replace a pending outcome.
- [StateFormat](kronos-game/core/StateFormat.gd) validates the optional v10 `world.encounter_id`. Old profiles default to zero. The identifier advances on phase and world changes, including aborts. It is independent of the number of completed stages.
- [WorldStrip](kronos-game/rpg/WorldStrip.gd) disposes of encounters after commit, ignores departed enemies and resolves victory after damage and enemy death callbacks. Enemy iteration uses a snapshot so removal does not skip the next actor.
- [RpgView](kronos-game/rpg/RpgView.gd) routes R through retry before normal raid input. [Main](kronos-game/Main.gd) clears save failure feedback after successful persistence.
- [RpgSettlementTests](kronos-game/verification/RpgSettlementTests.gd) uses the Step 2 fault repository. [run_tests.py](kronos-game/verification/run_tests.py) enforces all four suite totals.

## Verification record

Run `python verification/run_tests.py --godot $godot --repeat 20` inside kronos-game, where $godot points to the Godot console executable. To sample combat separately, use `--balance-only --seed 3`.

The first two-check probe used a differently formatted profile path, preventing the raid from starting. Its results are invalid as baseline evidence. The original full-return bypass was identified by source inspection. With the corrected fixture and HP check, the failed-save probe still reproduced enemy loss before the world cleanup fix. A type inference error in the return handler and an invalid trainee fixture key were corrected before final verification.

| Final check | Result |
|---|---|
| Syntax | All changed GDScripts passed |
| Core | 240/240 |
| Profile recovery | 56/56 |
| Settlement | 78/78 on four independent profiles |
| Gameplay | 117/117 on 20 consecutive profiles with matching traces at seed 20261218 |
| Packaged Windows, headless | A synthetic v10 combat wipe after 120 seconds offline settled on launch. Both launch and reopen showed town, encounter 51, 2 wood, 1 stone, 1 fang and zero clears. The outbreak flag and lease were cleared. |

The settlement suite exercises immediate, 0.4-second and 0.9-second return and abort, 5/3/3 versus 2/1/1 transfers, a same-tick lethal projectile, stale and repeated events, save failures, automatic breach, kill and stage retries, banked projects and services, and reload.

Seeds 1–5 each passed six focused checks with 13 credited kills, victory and no full-health one-shots. Seed 3 had one casualty in all three executions. Earlier K-001 samples recorded 12, 11, 13, 12 and 12 kills with no casualties. Enemy iteration and clear timing changed. No damage constants were tuned. Revisit the distribution in the balance milestone.

## Delivery and limits

The candidate is under `release/M4-A-Step3`. Both ZIP entries matched the exported files. ZIP SHA-256 is `C19053E1F16F2542D7807EA87E75F49AB68460A797E9057ED3B18740F713A12C`.

The pending receipt is in memory. A process exit before a successful write can lose uncommitted progress. Retry in the same session. Full tray suspension and restart continuity are Step 4. GUI rendering and live tray controls were not tested here. For rollback close Kronos and use the retained Step 2 build with a copied pre-Step 3 profile.

## Isolated evidence

Runner logs use `%TEMP%\kronos-test-<id>.log`. Packaged logs live inside the named temporary directory.

- Core 2ba10c1c085e4eaba83574cc2e0dca26
- Profile recovery 2549fd2652ad4bbcaf0fbfd493ec38c9
- Settlement f32248bf1ebe4763ba9b31ad11c2ab05, 7e1c0f8883364a40ac264a1d3a40549c, d792003a94974ae99fea19538866da63, b63e780734094d4b9fa66dd23e2e582f
- Packaged 1ce0360dbda64f268cc84cf3df5b01f3
- Gameplay eccfcc9edfe74feb956162ea6ef7408c, 88b1363864504816a79ab2d5556b8994, 7687494f078048ea8771527aba57f64e, 1eb8ec4580b94df2a7729b6ee146d502, c104399be49a4a4d89f3650f83d12f1c, 9f7936419ab641b3983831fefeb7b209, cc4f30f3c1c6491da190a4f2876f59d3, 8292fc5cc5ef4cb8aee1a2823e5647b1, 55998fefc6d24fda8be009e056121682, 4324f6e1af11425581d941f4886894de, 344ee72cea214b3b8eb07eddaa882b65, 23613b6d63044fc18fe3761549136194, 6b09c668e21147ed9ae29a3ac10e467d, af190749878742fcb12d323c23124810, 43e2be6744934599a6244510bddc8d83, 8beaeac821ad454a8ba00f63f364668e, b717f14949d4485380e6ed468a79bfd1, 8a1caffd52ed4cf9be852b65242c9eec, e3ef685f72064dd5bc4488b5cf78722c, 34158f26233f4917a7ad22d68178dfcb
