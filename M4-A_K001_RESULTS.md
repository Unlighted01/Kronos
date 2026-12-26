# M4-A · K-001 verification record

The December 18 Windows candidate is under `release/M4-A-K001`. The prior release is unchanged. Use that original package for rollback. This pass changes no save fields, gameplay tuning or assets.

## Reproduction

From kronos-game in PowerShell with $godot set to the 4.8 console executable, run

```powershell
python verification/run_tests.py --godot $godot --repeat 20
python verification/run_tests.py --godot $godot --balance-only --seed 1
python verification/run_tests.py --godot $godot --fault empty-stock
python verification/run_tests.py --godot $godot --fault stall-fixture --timeout 4
```

The last two commands intentionally exit unsuccessfully. Each run uses a new isolated profile. Logs live alongside each temporary directory as .console and .log files. The gameplay JSON report inside the directory includes trace, seed, checks and skipped work.

## Results

- Audit baseline gameplay runs produced 104/105, 105/105, a stalled execution and 105/105. The original random seeds were unavailable.
- First instrumented run with seed 20261218 scored 114/116. The anvil and party survival checks failed. Forge travel now has a separate deadline and combat starts from a fresh party snapshot after forced knockback. Two subsequent trial runs passed 117/117.
- Final candidate passed syntax checks, Core 240/240 and Gameplay 117/117 on 20 consecutive fresh profiles with matching recorded traces using seed 20261218.
- Empty stock produced one diagnostic failure at 90/91 and skipped the remainder safely. The four-second watchdog stopped the intentional stall while the separate repetition batch continued.
- Balance samples 1 through 5 passed six checks each. All won with 12, 11, 13, 12 and 12 kills respectively and no hero deaths or full-health single-hit kills. These five samples cannot establish overall difficulty.
- Packaged startup and reopen passed headlessly with schema 10 and no leftover lock. Both archived files matched the local candidate by SHA-256. ZIP SHA-256 is `0AE2973173EC31A2D3FF4913870768B4A800AC95CA4A324F3B758097F807C3B1`.

## Coverage changes and limits

RpgGameplayTests.gd retains the legacy direct town raid and uses the stage panel handler in the expedition path. The original combined balance check now covers basic stagger, heavy push, finisher push, encounter start, chip damage, survival, full-health one-shots for both sides, peak HP loss, kills, committed victory and gold separately. HeroUnit.gd and EnemyUnit.gd emit damage_resolved for per-hit observation. The additional anvil arrival check separates travel from forging. The Python runner enforces completion totals and compares selected kill and checkpoint traces.

The legacy construction, medical and shop integration sequence still shares setup. Some prerequisite failures stop the remaining suite. Fully independent fixtures remain follow-up work. Real tray behavior, graphical Windows controls, interrupted saves and expedition recovery remain outside this pass. Hold the candidate from publication.

## Temporary fixture IDs

Core used `kronos-test-0cbf9cdcbf454facb96fb761783afaf4`. Gameplay directories under %TEMP% in execution order follow.

- kronos-test-46f48b52d3864fd3b6e34c5f8dca4047
- kronos-test-35a4520ad9674008abfc30340f64a8db
- kronos-test-2b8ce5a6d9c244cfbec6a2286e7ffc76
- kronos-test-68614d8b0bd84a0098b6b68606f41fc1
- kronos-test-8aaeaca941d34f47beae00516d4999a6
- kronos-test-f372300c9ab2476c9f1bcd5f4a330386
- kronos-test-ec4aa8d86ee6450db1b6716f82c43401
- kronos-test-a51fbfa313aa40fea67dc802793d1c1e
- kronos-test-a55e8aeac42243fe915ed6a3cb1edcd3
- kronos-test-9dafeacd293846079fac91e1aaf5cd41
- kronos-test-d6662b9f82554e93bd9c870e7403c0a3
- kronos-test-20b4f6d016fb41119f398c19db4c9de5
- kronos-test-9cd81771e2f04444963e2aec37b7316b
- kronos-test-b417f4df772a46c3a97f93c1e8545d67
- kronos-test-b904ff9ff0804382b00a6fc91242ca9d
- kronos-test-dfc18c68b2d2493cacfe06a6ebd0a0fc
- kronos-test-7b06f978526b45889c366581285e433b
- kronos-test-f4a2feb8d01244df99c322981486b08f
- kronos-test-0690c9283fc842808934578769af0fd9
- kronos-test-d50d010bac3e44959639e71ecb1728f5
