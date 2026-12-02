# Phase 1 evidence and tools

Player project: ../kronos-game. Build output: ../release/game-only/Kronos.exe and Kronos.pck.
No art has been added. The old project is outside the new resource root and dependency graph.

## Templates

Install-WindowsTemplates.ps1 installs the official 4.7.2 Windows x86_64 debug/release templates and console wrappers.
template-provenance.json records official archive URLs, exact ZIP entry CRC/size checks and extracted SHA256 hashes.
Only selected HTTP ranges were fetched from the official archive, so the full 1.28-GB archive digest was not verified.
The executable version and release-build feature are checked separately. Other platforms are not installed.

## Build and verification

- Build-Game.ps1 pins 4.7.2, runs isolated core tests on request and exports player/benchmark presets with hashes.
- core-test-results.json records save replacement/recovery/failure, schema protection, clock accounting, cache bounds and profile lease tests.
- game-source-manifest.csv fingerprints production game scripts/configuration used for the measurement.
- Measure-Release.ps1 runs one owned benchmark process, records hardware and process/GPU/window counters, and stops only that process on timeout.
- Summarize-Release.ps1 validates actual modes, sizes, rendering/physics flags, native visibility and resource budgets.
- build-manifest.json records the compiled artifacts. Player and instrumented benchmark PCKs are intentionally different.

## Accepted run

release-verified/ is the final five-minute-per-mode run. Earlier smoke and interrupted sampler directories are development evidence only.
The initial release-benchmark/ run was stopped before completion to add actual mode/size fields; it is not accepted evidence.
The final benchmark uses wall-clock deadlines: Godot timers can advance slower under inactive throttling because game delta is clamped.
Benchmark sampling itself adds a small always-processing node; the ordinary player has no verification node.

## Measurement meanings

Private memory means process private committed bytes, MiB. Private resident and total resident memory are recorded separately.
CPU is cumulative process CPU time divided by wall time and all twelve logical processors on this reference PC.
GPU utilization is the busiest per-process GPU engine, not board power. GPU memory counters include driver allocations beyond engine textures.
The release template reports zero for the debug-only static-memory monitor; that is unavailable telemetry, not zero memory use.
FPS is main-loop cadence, not verified presented-frame cadence; static views redraw only on change.
Inactive proof uses a constant Engine.get_frames_drawn counter plus paused physics/presentation and explicit disabled rendering.

## Initial reference-machine GPU ceilings

For this art-free foundation, establish 64 MiB each for dedicated/shared GPU memory, average busiest-engine use <=1% when visible and <=0.2% inactive.
These ceilings include headroom over smoke measurements and apply only to the recorded RTX 3050 setup. They do not replace future art budgets or low-end hardware validation.
The original private-memory/CPU goals from the rebuild plan are unchanged.

## Interactive checks

Computer-use access was initially denied while the user was using the PC. After the user explicitly returned control,
the player was inspected and expanded/compact/Hide/Quit controls were exercised. The opacity and native resize/pinning issues found were fixed.
The automation inventory did not expose Explorer's tray surface, so physical selection of the tray menu was not inspected;
native-menu availability and its restore callback are exercised by the exported integration tests while the renderer is disabled.

No production gameplay changes may be made during the accepted timed run. Keep the measured build and source hashes with the results.
