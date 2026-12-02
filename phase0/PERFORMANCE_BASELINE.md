# Phase 0 performance baseline

Measured current legacy source in standalone Godot 4.7.2, without editor UI or an attached debugger. This is an editor-capable/debug runtime, NOT an exported release. Do not treat these numbers as release-budget compliance.

## Reference machine

- CPU: AMD Ryzen 5 5600 6-Core Processor; 6 physical cores / 12 logical processors.
- RAM: 15.95 GiB reported physical memory (16-GB class).
- GPU: NVIDIA GeForce RTX 3050; driver 32.0.16.1714.
- OS: Microsoft Windows 11 Pro 10.0.26300 build 26300.
- Display: 1920x1080, 100 Hz; benchmark window DPI 96 (100%); High performance power plan.
- This is not an 8-GB integrated-graphics machine. Do not extrapolate low-end support.

## Method

- Source commit 1f81a0a0668ee3aa4676c637a3bcb536677b013c. Current archive assets restored into a disposable snapshot, not the stale unpacked collection.
- Only project name/save namespace and a measurement autoload were changed in the snapshot. No optimization or gameplay rewrite was applied.
- Separate fresh Kronos_Phase0_20261201_Final profile; default state and autonomous behavior, no copied personal data or AI configuration.
- Three 300-second mode windows, after startup/transition warmups. In-engine monitors sampled at 1 Hz; OS counters about 1 Hz, private resident/GPU counters every fifth sample.
- CPU is cumulative process CPU-time delta divided by wall time and all 12 logical processors. The OS sample window omits three seconds at each mode boundary.
- Actual drawer, studio, native-window mode and dimensions were logged. All accepted mode samples must pass state validation.
- Real system clock, evening/night cycle and autonomous pet behavior were allowed to change. This is an observed app baseline, not an isolated rendering microbenchmark.

## Results

| Observed state | Engine span (s) | Private MiB mean / max | Private resident MiB mean | Total resident MiB mean | CPU % | FPS mean | Nodes mean |
|---|---:|---:|---:|---:|---:|---:|---:|
| compact_visible | 299.5 | 213.2 / 220.8 | 157.7 | 240.5 | 0.908 | 29.74 | 395.1 |
| expanded_legacy_studio_idle | 299.1 | 253.2 / 258.4 | 182.4 | 266.2 | 1.438 | 29.79 | 1357 |
| minimized_legacy | 299.2 | 237.9 / 237.9 | 181.9 | 265.7 | 0.44 | 29.88 | 1357 |

## GPU and engine counters

| State | GPU busiest engine % mean | GPU dedicated MiB mean | GPU shared MiB mean | Engine textures MiB mean | Engine render MiB mean | Draw calls mean |
|---|---:|---:|---:|---:|---:|---:|
| compact_visible | 1.24 | 23.7348 | 35.1562 | 9.8245 | 16.0544 | 262 |
| expanded_legacy_studio_idle | 1.7551 | 40.5759 | 35.1562 | 15.7931 | 22.447 | 648.9 |
| minimized_legacy | 0.06 | 24.4609 | 35.1562 | 12.8093 | 19.0698 | 654 |

Sampled whole-run private-memory peak: 281.2969 MiB; sampled total resident peak: 282.0195 MiB. These are sample maxima, not high-frequency startup/transition peak traces.

GPU counters describe the process, and utilization is its busiest GPU engine, not a board-power reading. Engine render/texture counters are not complete driver VRAM allocation. Null/unavailable counters must remain unknown.

Process/physics monitor timings and p95 sample statistics are in baseline-summary.json. They are not complete presentation frame-time or input-latency measurements.
FPS is the engine monitor, not verified presented-frame cadence. Minimized render counters may retain the last rendered values; they cannot establish ongoing drawing by themselves.

## Interpretation and limits

- The compact source run exceeds the proposed 150-MiB goal. Compare its measured maximum to the 250-MiB ceiling as context only; a release pass/fail is deferred.
- Opening the legacy studio adds many nodes and retained UI/resources. Expanded state includes both drawers and the DTR studio idle, not future expanded gameplay.
- The legacy studio emitted six missing-node errors across DeckStudioTab and TasksStudioTab. Its resource measurements are real, but no healthy interactive studio flow is claimed.
- Minimized legacy state follows opening the studio, with the studio hidden and the main window minimized. It is not the future optimized tray/offline mode. Legacy idle-nudge behavior was not disabled; transient notices may contribute to this observed state.
- The source still updates simulated state and holds loaded resources. A new runtime must explicitly suspend visuals/physics and bound caches; minimizing alone is not the design.
- No long soak, deterministic content fixture, 100-transition leak test, active physics/food/costume test or low-end-machine test was performed in Phase 0.
- Matching 4.7.2 release templates were unavailable. The bundled 4.7.1 release had embedded older content; those failed/invalid attempts and interrupted trials are excluded.
- Initial bundled-release investigation touched normal legacy save files. See legacy-save-incident.json; no pre-run backup exists and no blind rollback was attempted. Accepted measurements use the separate Final profile.

## Phase 1 measurement gate

Obtain matching export templates, export the minimal new entry point, and repeat controlled five-minute mode samples. Establish engine-only overhead, true frame timing, GPU/VRAM limits, startup/transition peaks and inactive-mode behavior before art production.

Raw evidence: hardware.json, window-state.json, engine-samples.csv, process-samples.csv, baseline-summary.json, observed-runtime-errors.json and measurement-status.json.
