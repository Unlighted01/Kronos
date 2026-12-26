# M4-A Step 2 · Save integrity and profile recovery

Windows candidate `release/M4-A-Step2` · Godot 4.8 · 18 December 2026

| Ticket | Reproduction | Resolution |
|---|---|---|
| K-006 | Load a v10 envelope missing state, then fail promotion with only pending valid. The original probe passed 2/4 and raised a dictionary access error. | SaveRepository checks the envelope before typed calls, validates migrations, preserves recovery order and stages new writes outside recovery candidates. |
| K-016 | Start a child while a parent owns the profile. In the initial contention run the child replaced the live owner, failing one of 54 checks. | ProfileLease publishes a token and PID by rename. Main binds its repository to that lease. Save and release recheck ownership. Standalone writers take a temporary lease. |

An existing lock gets a three-second publication grace period. After that, a negative Godot PID check still requires an independent Windows tasklist result showing this process and excluding the recorded owner. A directory claim serializes stale-lock removal. Unknown or incomplete owners remain read-only. See [offline recovery](README.md#profile-recovery-on-windows). A blocked Windows process listing or reused PID can delay automatic recovery. The lock coordinates local Kronos processes and assumes exclusive local storage.

## Verification

Run `python verification/run_tests.py --godot $godot --repeat 20` from kronos-game in PowerShell with the Godot console path assigned to $godot. RpgProfileRecoveryTests.gd uses a second Godot process to challenge and abandon leases. PersistenceFaults.gd injects a partial write, failed primary promotion and unavailable directory. Both files are excluded from Windows exports.

Two fixture syntax errors and a suite filename mismatch were corrected before the final batch. All changed GDScripts passed syntax checks. Core passed 240/240. Profile recovery passed 56/56 three times. Gameplay passed 117/117 in 20 consecutive fresh profiles with matching traces at seed 20261218.

The packaged application ran headlessly. A second instance left the first owner's metadata and save hashes unchanged. A malformed primary recovered from previous. A future primary and its older backup retained their hashes. A v9 input migrated to v10 and its rollback SHA-256 matched the pre-launch bytes after migration and reopening. The first manual comparison against previous was invalid because the Core sale test had already rotated that file to v10.

- v9 rollback SHA-256 `3BA625E5023EF8E573B426E80A30C0140E2F9D6BEFECD5758E888AD020FD2BCA`
- Candidate ZIP SHA-256 `CEE3C539DD44A794E67FF7C202EFD7BD0B0C9ACDFC83FEB3E554C6325E186953`. Both entries matched their exported files.

No schema change. Prior builds remain available. For rollback close every instance and use a copied profile with the prior package. Older builds lack the live-owner fix. Do not run mixed versions against a shared profile. Graphical tray and expedition recovery remain later milestones. No physical power interruption was simulated.

## Evidence

Temporary fixture IDs follow. The runner writes logs at `%TEMP%\kronos-test-<id>.log`. Packaged logs are inside the temporary directory.

- Core 48bb262e4cc9428fa838c9fcdf7ae0cf
- Recovery d72a8831c7f741a3a28d783fa3a2b8e2, 92ad0a8d4d6249cf8774427555ee1aa9, 94944bb37c6e444fac722ae32cfcbac6
- Packaged contention and recovery 00dcd6e14d3946838a0895057a49a813
- Packaged migration 07054fcea7fc4c0e80c78ba5ccece6ef
- Gameplay b10485c1181a43b4a9d9a5274b3c510c, ba1f245e48e84d72bf8689b223a93fc4, 925c9a90bc81425dbad32ebdeecd0818, df0efae5551f4dbaac20c313ab485d61, eb66c0a1a9f9445e9e29b94a8a247b5d, 9ef89446c3634890b1eec6c3b09f0de8, 8ac9b551b6ce41809f86da17e5c6ca5a, ccbd61af062e4483811c631f6f546518, 80b8e4ef807a47cb88b0eae4bf77e368, 094bae41a31e460093800a5bee13bb90, 5d8a5d30a2be478882018d3ec3b3f156, 89eb06f1e9784735a269117dd1955f1f, 15dc8d2c4dc2411da1e48ebe87508f3f, b165ae85c1c6432ab26bb7aaaa0ebe7c, a1a8773b66e84088865f91070a499375, 110a63f2c2e84eb28565273b475a3d26, c6198bd847364dcaaf4f1e485f1cdd45, 2d9c267a466f4f02b38677bee99d046a, c13bbd18381c474ca6b96888e22e15e1, 020f58296b6c45bc8c6eba1f18a7d285
