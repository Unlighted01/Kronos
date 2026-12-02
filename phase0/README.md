# Phase 0 evidence

The game/art direction is in PRODUCT_AND_ART_CONTRACT.md. Keep/rebuild/retire decisions are in CODE_AND_ASSET_AUDIT.md.
PERFORMANCE_BASELINE.md and PHASE0_REPORT.md are the final measurement/handoff reports when collection is finished.

## Measurement scope

- Current source commit: 1f81a0a0668ee3aa4676c637a3bcb536677b013c, plus a measurement-only autoload in a disposable copy.
- Godot 4.7.2 standalone source execution, without editor UI or attached debugger. This executable is editor-capable: NOT an exported release.
- The old release executable is Godot 4.7.1 and has an embedded older PCK. An attempted temporary payload strip was rejected by Windows,
  and explicit selection of the rebuilt pack did not run the measurement probe. Neither attempt supplies accepted metrics.
- Real user saves and AI configuration are never copied into the measurement fixture. A separate application name creates a fresh profile.
- Exception during the initial packaging investigation: the embedded older release ran with its normal legacy save namespace and updated
  existing save-file timestamps. This was disclosed to the user. No pre-run snapshot exists; no blind rollback was attempted.
  See legacy-save-incident.json for metadata/hashes only. Accepted measurements use an isolated profile; real save contents are not in this evidence folder.
- All runtime sampling is on this workstation, not on the eventual integrated-graphics target machine.

## Raw data

| File | Meaning |
|---|---|
| asset-archive-manifest.csv | SHA256, byte count and path of every tracked archive entry before deletion |
| local-asset-manifest.csv | SHA256, byte count and path of the stale unpacked collection |
| asset-details.csv / asset-summary.json | PNG dimensions, categories, base pixel estimates and duplicate/variant diagnostics |
| code-manifest.csv | Pre-reset source file hashes and line counts |
| hardware.json / window-state.json | Reference machine, power mode, display and native DPI/visibility check |
| engine-samples.csv | 1-Hz in-engine monitor samples plus actual drawer, studio and window-mode validation |
| process-samples.csv | Approximately 1-Hz OS process memory/CPU; private resident memory and GPU counters every fifth sample |
| measurement-status.json | Process exit and explicit probe completion are separate checks |
| baseline-summary.json | Accepted mode statistics; always check complete duration and state-validation fields |
| removed-assets-manifest.csv / asset-removal-result.json | Exact deleted file inventory and checked absence of scoped targets |

Logs are generated locally; the repository's existing *.log ignore rule applies. They may not be in a later checkout.
Invalid/interrupted trial directories are retained as measurement evidence only and are not merged into final samples.
No game-art copies, cached imported textures, PCKs or exported executable snapshots are retained after the requested reset.

## Collector scripts

Prepare-Baseline.ps1 inventories original assets/code and creates .work/source from the original asset ZIP.
Audit-Assets.ps1 reads PNG dimensions from that disposable copy; it does not generate replacement art.
BaselineProbe.gd is a measurement autoload, not part of the production runtime. It schedules 30-second startup warmup,
300 seconds compact, 15-second expanded warmup, 300 seconds expanded studio idle, 15-second minimized warmup,
then 300 seconds minimized and a clean exit. No gameplay optimization is applied to this snapshot.
Measure-Baseline.ps1 collects OS counters for that same process and records runtime/hardware provenance.
Summarize-Baseline.ps1 joins mode windows using engine ticks/process elapsed time and omits three seconds at each boundary.
Remove-LegacyAssets.ps1 defaults to dry-run and requires a successful full probe completion before deletion.

After the asset reset, preparation cannot run against the active checkout because assets.zip is deliberately absent.
To reproduce the OLD baseline, use a separate checkout of the recorded legacy commit, copy these collector scripts there,
and reconstruct the snapshot. Do not restore old assets into the new game as a routine setup step.
Matching exported-release templates and a clean new-runtime benchmark are a Phase 1 gate; source numbers are not a release budget pass.
