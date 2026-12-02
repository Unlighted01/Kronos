# Phase 0 report

Completed: source/asset audit, confirmed new direction, source-runtime measurement and requested legacy asset reset. Exported-release budget validation remains an explicit Phase 1 gate.

## Confirmed direction

Miniature woodland home with illustrated storybook art. All visual and sound content must be new. Windows-first, offline, game-only pet care/exploration/collection. No mythology, pixel-art or productivity constraints carried forward.

## Keep and rebuild

Keep the Godot/Compatibility desktop foundation, small drag/clamping algorithms, typed-event principle, per-frame costume socket concept and single-current-room concept. Rebuild the pet controller, animation data/rendering, physical movement, interactions, room loader, content catalog, inventory/progression and saves. Retire productivity, AI/study, old minigame dependencies and the old asset/sound generation pipeline.

Full rationale: CODE_AND_ASSET_AUDIT.md. Product/art rules: PRODUCT_AND_ART_CONTRACT.md. Bounded implementation scope: PHASE1_HANDOFF.md.

## Asset reset

Audited 476 PNGs in the tracked archive: 177 pet, 142 room, 103 item, 46 UI and 8 plant images. The local folder had only 390 PNGs.
Deleted 3735 files / 183.75 MiB including duplicate benchmark copies, import caches and old release packaging. This disk total is not a runtime-memory saving.
Removed old assets/, assets.zip, old release ZIP, icon, showcase image, pixel theme, old numeric socket data and disposable benchmark artifacts. Removal manifest hashes record the exact scope; verified target paths are absent.
Legacy source scripts/scenes, C++ helper source/binary utility, developer-skill assets, Git history and user-save files remain. Old procedural drawing/audio recipes remain only as retired legacy source; none is approved for the new game.
The legacy main scene is intentionally non-runnable after this reset. No placeholder art or gameplay rewrite was added. Phase 1 owns the clean entry point.

## Performance baseline

See PERFORMANCE_BASELINE.md for measured mode tables, hardware, counters, caveats and the release-build gap. Accepted data uses source commit 1f81a0a in a matching standalone 4.7.2 runtime without editor UI; it is not an exported release.

## Save incident

The initial bundled old-release launch updated normal legacy save files. This was disclosed during the task. There is no pre-run snapshot, so they were left in place rather than restored blindly. Metadata/hashes are recorded in legacy-save-incident.json; real save contents are not copied into this repository. Accepted sampling uses an isolated profile.

## Verification

Collector/deletion PowerShell scripts parsed successfully. The probe completed all three windows and exited cleanly; actual mode states and durations validated. The old studio produced six recorded missing-node errors. Asset removal verified every bounded target absent. No old-game test pass is claimed after deleting its dependencies.

No commit or push performed. Phase 1 has not started.
