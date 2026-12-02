# Phase 1 handoff: lean game-only foundation

This is a queued scope, not implementation performed during Phase 0.

## Decisions carried forward

- New woodland/storybook identity and all-new assets. Legacy visuals, sound recipes, frame anchors and mythology UI are retired.
- Existing repository/history retained; implementation should use a dedicated rebuild branch once Phase 1 starts.
- Windows-first, offline, Godot 4.7.2 standard/GDScript as verified locally. Obtain matching export templates and record their provenance.
- One new Shiba-like pet and one small room before multiplying content. Use a deliberately simple temporary shape in Phase 1;
  polished character art belongs to Phase 2. No restoration of the old art ZIP.
- New save namespace/schema. Do not reuse legacy GameState or old timer/currency coupling.

## Ordered work

1. Establish the new isolated game entry point and minimal project configuration. Keep legacy scripts out of the autoload/scene dependency graph.
2. Export a minimal 4.7.2 release and measure fixed engine overhead before adding art/animation systems.
3. Implement DesktopShell with compact, expanded and tray modes, dragging, monitor clamping and optional topmost.
4. Validate native topmost behavior before deciding whether to compile the preserved Win32 helper source.
5. Add WorldSession with stable object IDs and a simulation clock; pause visuals/physics in tray mode.
6. Add versioned SaveRepository with checked writes, recovery and one-time elapsed-progress accounting.
7. Add a small on-demand ContentCatalog. Empty rooms and placeholder pet state are enough; no global preload of future rooms.
8. Run matching release-mode, display-state, save/recovery and sleep/resume checks. Revisit the 150-MiB compact goal against actual empty-engine overhead.

## Required gates

- Compact and expanded content use logical layout sizing; OS scaling must not be confused with game zoom.
- Hidden/tray state is verified, not inferred from a minimized window or a mode label.
- Fresh save, corrupt-save recovery and schema mismatch produce controlled outcomes.
- No productivity autoload, scene, reward source, AI credential access or focus nudge in the new runtime.
- Matching release measurements: five-minute mode windows with warmups, private bytes + private resident memory, CPU normalized to all logical cores,
  GPU/VRAM counters where supported, sampled peaks and actual display/window state. Source-runtime Phase 0 numbers are comparison context only.
- Record CPU/GPU/RAM and frame-time limits that the measured minimal runtime can support. Do not silently weaken ceilings to pass a gate.
- Test sleep/resume, close/reopen, display scale and monitor bounds before Phase 2 art production.

## Do not mix into Phase 1

No polished pet art, eight-species migration, food/costume catalogs, physics toys, second room, crafting economy or ambience production.
No attempt to repair the asset-empty legacy main scene. Its references are intentionally retired; build the clean entry point.
