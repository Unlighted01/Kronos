# Phase 1: game-only foundation

Reference-machine release accepted on branch rebuild/game-only; timestamps are recorded in acceptance.json. Physical suspend/resume and alternate display/hardware sign-off remain open. Phase 2 art has not started. Open ../kronos-game/project.godot; the legacy project is historical and remains asset-stripped.

## Delivered

- Separate Godot 4.7.2 standard/GDScript project using Compatibility rendering, with no productivity, AI or legacy asset dependencies.
- Compact 480x240 and expanded 768x432 native windows, drag, pin, UI scale presets, native tray menu and explicit Hide/Quit controls.
- Inactive mode hides the window, releases presentation/cache, pauses the tree, disables physics and rendering, and throttles the host loop to 4 Hz. No world timers run while hidden; bounded elapsed time is reconciled on restore.
- Versioned game state, checked atomic save replacement, validated backup recovery, future-schema/corrupt-save protection, independent profile path and duplicate-writer lease.
- Data-only pet/room IDs and elapsed time, capped eight-hour catch-up, lazy content registry with eight-entry LRU. This is a foundation, not implemented pet gameplay. Count bounds do not replace Phase 2 byte budgets.
- Matching official Windows x86_64 debug/release export templates installed. Selected official HTTPS archive entries have CRC/size and SHA256 evidence; the whole archive digest was not verified.
- Repeatable core tests, release exports, hardware/process/GPU sampling, mode validation and acceptance scripts.

## Accepted release measurement

Five wall-clock minutes per mode, outside the editor/debugger, on Ryzen 5 5600 / 12 logical CPUs, 16 GB RAM, RTX 3050, Windows 11, 1920x1080 at 96 DPI. Private memory is committed MiB; CPU uses whole-machine capacity. Private resident memory is separate.

| Mode | Private mean / max MiB | Private resident mean MiB | CPU average | Sample span sec |
|---|---|---|---|---|
| compact_visible | 111.7097 / 122.2031 | 67.5407 | 0.0335% | 299.725 |
| expanded_visible | 112.6178 / 116.7969 | 58.5534 | 0.0362% | 299.092 |
| inactive_tray | 104.1572 / 104.2227 | 58.5615 | 0.021% | 298.25 |

All original RAM/CPU goals and provisional reference-machine GPU ceilings passed. Sampled startup/transition private peak: 128.1445 MiB; total resident peak: 140.6406 MiB. Sampling can miss shorter peaks.

Inactive mode drew zero additional frames and advanced no world state during the entire sample. Twenty hide/restore cycles kept node counts stable; native minimization entered inactive mode; native topmost/visibility were checked through Windows counters. Restoring reconciled elapsed time and resumed rendering. Core checks: 43 passed, 0 failed. Exported integration checks: 36 passed, 0 failed.

The instrumented release adds a verification node and CSV sampler; the player export excludes verification scripts. Engine static-memory telemetry is unavailable in release builds. Static visible views redraw only on changes, so main-loop FPS is not presented-frame cadence. This empty scene is a baseline, not a promise for finished art/gameplay. Phase 0 used a source/editor-capable runtime and different content, so its numbers are not an equivalent release comparison.

## Evidence and limitations

- [Mode/process summary](release-verified/summary.json), [integration checks](release-verified/integration-results.json), [hardware](release-verified/hardware.json), [core checks](core-test-results.json), [acceptance](acceptance.json), [build hashes](build-manifest.json), [template provenance](template-provenance.json).
- Player: ../release/game-only/Kronos.exe together with Kronos.pck. Sources/instructions: [game README](../kronos-game/README.md). No commit or push was made.
- Normal legacy save hashes are unchanged since the disclosed Phase 0 incident. All Phase 1 runtime tests used isolated profiles.
- Native player controls were visually inspected and exercised. Physical tray-menu selection was not inspected because Explorer's tray surface was unavailable; native-menu availability and its restore callback were tested while rendering was disabled.
- Real OS suspend/resume, another physical DPI/monitor configuration, and an 8-GB integrated-GPU PC remain hardware validation. Clock gaps, backwards time, repeated reconciliation and monitor bounds have automated coverage.
- Phase 2 must establish texture/atlas byte limits before adding all-new woodland/storybook art. Animation, rooms, costumes, food, interactions and physical gameplay remain later phases.
