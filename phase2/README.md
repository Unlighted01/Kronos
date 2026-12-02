# Phase 2 — Shiba art and animation

Player sources: ../kronos-game. Exported player: ../release/game-only-phase2/Kronos.exe + Kronos.pck. Phase 1's player and evidence remain in their original locations.

The user selected a lively, cheeky Shiba in the miniature woodland storybook style. [Art direction and contracts](ART_DIRECTION.md), [all-pose contact sheet](shiba-contact-sheet.png), and [generation prompts/provenance](art-provenance.json) describe the new artwork. No old media is reused.

## Build and run

```powershell
./phase2/Build-Shiba.ps1 -Test -Benchmark
./release/game-only-phase2/Kronos.exe
```

Click the Shiba to trigger its reaction. The compact player uses a low-frequency authored showcase sequence; movement/AI, room exploration, real costume art and food interactions are later phases.

Build and launch the separate gallery to inspect all clips:

```powershell
./phase2/Build-Gallery.ps1
./release/shiba-gallery/KronosGallery.exe
```

Or run pet/gallery.tscn from the Godot editor. Official release templates disable scene path overrides, so passing that scene to the player executable is unsupported. Build-Gallery.ps1 stages a separate project with the gallery as its main scene; production game sources are not changed. The gallery never instantiates Main or opens game saves. It has native-size, 2×, mirrored and silhouette previews; clip selection; slow playback; pause/step; loop; socket/proxy toggles; and cancellation. Outlined costume/bite probes are inspection geometry, not finished game assets.

## Asset pipeline and budget

- Three original flattened transparent PNG masters under content/shiba; exact file hashes in art-source-manifest.csv.
- Explicit regions and pose-specific sockets in frames.json handle the irregular generated expression sheet. The runtime never scans alpha or rebuilds images.
- Imports cap each edge at 1024, disable mipmaps and preserve lossless alpha. Tests record actual imported dimensions: 1024×1024 twice and 1024×341 once, totaling 9.33 MiB base RGBA8.
- Pet ceiling: three pages, 10 MiB base RGBA8, 16 MiB measured engine texture allocation in visible modes. The texture counter includes UI/engine overhead and must not be equated with process RAM or VRAM counters.
- No atlases are globally preloaded. Actor requests go through ContentCatalog. Hiding frees the actor and clears the texture cache; restore creates a new actor.
- BuildShibaManifest.gd is an authoring-only source analyzer. It does not alter PNGs. Image.load_from_file warnings about export are expected for this tool; production uses imported textures and the prebuilt JSON manifest.

## Verification and reproducibility

Evidence is split deliberately: shiba-release/ is the completed five-minute-per-mode reference before final region alignment; shiba-aligned/ confirms the final build with a 15-second motion stage and 30 seconds per mode. Two muzzle regions and one edge border changed; original atlas PNGs, import settings and actor code did not. TIMED_BASELINE_REPORT.md, timed-source-manifest.csv, timed-frames.json and timed-build-manifest.json preserve the earlier build; frame-alignment-diff.json records the exact metadata changes. Finalize-Shiba.ps1 -RunName shiba-aligned -Confirmation validates the shorter confirmation without presenting it as a five-minute run. A new full run uses the default durations and omits -Confirmation.

Build-Shiba.ps1 runs isolated core and animation tests, then exports separate player/benchmark presets. Player excludes verification scripts. All benchmark saves use phase2/.work/profiles.

Measure-Shiba.ps1 runs the owned release process, samples OS CPU/private/resident memory, per-process GPU counters and native window flags, and stops only that process on timeout. ShibaReleaseProbe records one minute with the motion atlas, then five minutes each with full-art compact, stress-animated expanded and inactive modes. Twenty hide/restore cycles exercise unloading. Summarize-Shiba.ps1 checks modes, sizes, cache counts and budgets. Finalize-Shiba.ps1 verifies complete evidence and frozen source/build hashes before writing the report.

CPU is process time divided by wall time and all twelve logical CPUs. Committed and resident memory are distinct. This reference PC is a 16-GB Ryzen 5600 / RTX 3050 workstation; desktop apps continued to run, and brief gallery/offscreen render checks used separate processes. Results describe this actual environment, not controlled low-end hardware certification. GPU limits remain reference-machine limits.

Native gallery rendering was inspected. Desktop automation was stopped after physical Escape, so further desktop input was not attempted. File-based tests and offscreen rendering continue independently. Real sleep/resume, alternate physical DPI/monitors and integrated graphics remain the Phase 1 hardware follow-up; this phase does not claim those checks passed.

gallery-captures contains early in-engine review captures. The refreshed shiba-contact-sheet.png is the final all-pose image after region corrections.

Foot contacts are grounded pose origins and preview markers. No authoritative movement has been integrated, so a no-slide physical walk remains a Phase 3 integration check. Bite/swallow are cosmetic cues with action tokens, not inventory transactions.
