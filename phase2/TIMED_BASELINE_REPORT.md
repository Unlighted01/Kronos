# Phase 2 — archived five-minute reference before frame alignment

Reference release verified on rebuild/game-only. Timestamps and frozen source hashes are in acceptance.json. Phase 3 movement/physics has not started.

## Built

One lively, cheeky russet-and-cream Shiba in the miniature woodland storybook style. Three original transparent raster masters, 37 explicitly mapped poses, and 16 shared animation clips cover idle/breath/blink, walking, turning, sitting, sleep/wake, anticipation/jump/fall/land, pet reaction, eating/chewing and happy/play-bow reactions. No legacy media is reused.

The actor advances on timed pose changes, with no per-frame script callback. Per-pose head/face/neck/body sockets mirror with the character and preview jump offsets. Attachment layers and geometric costume/bite probes establish the future integration contract. Bite/swallow/footstep and reaction cues carry action tokens; cancellation prevents pending cues from the old action. Cues do not consume inventory.

The separate gallery has native-size, 2×, mirrored and true silhouette views, clip selection, slow playback, pause/step, loop, overlays and cancel-to-idle. Native rendering was inspected; 11 headless control checks cover behavior. Desktop automation was stopped with physical Escape and no further desktop input was attempted. The contact sheet was rendered through an offscreen viewport.

## Memory and CPU

Imported atlas payload: **9.33 MiB base RGBA8**, across two 1024×1024 pages and one 1024×341 page; lossless alpha, linear filtering, no mipmaps. The 10-MiB atlas payload and 16-MiB visible engine-texture ceilings passed. Runtime pages are requested lazily and the presentation/cache is released when hidden.

Measured outside the editor/debugger on Ryzen 5600 / 12 logical CPUs, 16 GB, RTX 3050, Windows 11. Motion-only stage is 60 seconds; full-art compact, stress-animated expanded and hidden stages are five wall-clock minutes each. CPU is whole-machine capacity. Private means committed MiB; resident is separate.

| Stage | Private mean / max MiB | Private resident mean MiB | CPU average | Engine textures max MiB | Private mean Δ vs Phase 1 |
|---|---|---|---|---|---|
| motion_only | 127.7459 / 127.7891 | 75.1693 | 0.0544% | 6.4072 | — |
| compact_visible | 134.611 / 142.2461 | 77.1044 | 0.0702% | 14.2424 | 22.9 |
| expanded_visible | 134.2783 / 139.3438 | 77.1738 | 0.0896% | 15.175 | 21.66 |
| inactive_tray | 125.3909 / 125.4219 | 81.1448 | 0.0235% | 0.2028 | 21.23 |

All original private-memory/CPU goals and reference-machine GPU limits passed. Sampled startup/transition private peak: 145.4102 MiB. Resident peak: 160.8203 MiB. Shorter peaks may be missed. The stage deltas include changes in shell, code, warmed allocators and workload; they are not a per-atlas RAM cost. Desktop apps continued to run; brief separate gallery/offscreen checks are documented in README.md.

Twenty hide/restore cycles kept actor node counts bounded. The five-minute hidden sample drew no frames, advanced no world state, and retained zero cached pages; restoring from the native tray callback recreated the Shiba and reconciled elapsed time. Core checks: 43 passed. Animation/asset checks: 166 passed. Gallery checks: 11 passed. Exported release checks: 29 passed. No failed checks.

Resource release is not a promise to return every allocator page to Windows: private committed memory may remain above the art-free baseline even after texture/cache counters fall. Animation tokens are scoped to an actor lifetime; future inventory transactions require their own durable identity.

## Boundaries and next phase

The player uses an authored showcase sequence and a click reaction, not the future autonomous pet brain. Movement, collision physics, rooms, real food transactions and costume art are not implemented. Ground-aligned poses and preview contact points are ready; physical foot locking must be validated against authoritative movement in Phase 3. Do not claim a no-slide moving walk from this stationary art gallery.

The artwork is AI-generated flattened raster source, not layered animation masters. [Exact prompts/provenance](art-provenance.json), [art direction](ART_DIRECTION.md), [source hashes](art-source-manifest.csv) and [contact sheet](shiba-contact-sheet.png) are retained. Real OS sleep/resume, alternate physical DPI/monitors and 8-GB integrated-GPU validation remain hardware follow-up. Normal legacy save hashes are unchanged since the disclosed Phase 0 incident; all Phase 2 player tests used isolated profiles.

## Open and verify

Player: ../release/game-only-phase2/Kronos.exe with Kronos.pck beside it. The Phase 1 player remains at ../release/game-only. Gallery: ../release/shiba-gallery/KronosGallery.exe with KronosGallery.pck beside it, or run pet/gallery.tscn in Godot 4.7.2. [Build/run instructions](README.md).

Evidence: [summary](shiba-release/summary.json), [release checks](shiba-release/integration-results.json), [hardware](shiba-release/hardware.json), [core checks](core-test-results.json), [animation checks](shiba-tests.json), [gallery checks](gallery-tests.json), [gallery export smoke](gallery-release-smoke.json), [build hashes](timed-build-manifest.json), [gallery hashes](gallery-build-manifest.json), [acceptance](timed-acceptance.json). No commit or push was made.

Final frame alignment extends two muzzle regions and one edge border; see frame-alignment-diff.json and PHASE2_REPORT.md for the final-build confirmation. Atlas images/import dimensions are unchanged.

