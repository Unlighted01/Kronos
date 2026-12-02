# Phase 3 — archived five-minute reference before UI contrast refinement

Reference release accepted on rebuild/game-only; timestamps and exact source/artifact hashes are in acceptance.json. Phase 4 room interactions/feeding have not started.

## Delivered

A simple collision test room with solid walls/floor/ceiling, two steps, an elevated ledge, six reachable perches, the storybook Shiba, a draggable ball and a movable crate. New code lives under kronos-game/room. No new texture or audio assets were added.

Shiba movement uses a 60-Hz CharacterBody2D controller with acceleration/braking, floor snap, anticipation, buffered/coyote jumps and gravity-driven jump/fall/landing. Real movement drives walk pose phase by distance; physics interpolation smooths body transforms without adding the gallery's artificial jump lift. Perch selection uses authored directed paths and takeoff positions, with obstacle-triggered jumping when a toy blocks a launch point.

Ball and crate are rigid bodies with shape CCD, damping, automatic sleeping, swept dragging and bounded throw/flight speeds. The Shiba can nudge toys. Window title dragging and room gestures have separate ownership. Focus loss, pointer exit and hidden-mode entry clear held controls/drag state. Visible room positions survive hide/restore in session, with velocities reset safely; positions reset on app restart and no save schema migration is introduced.

The fixed 480×180 simulation has an isolated World2D and scales into either desktop window. Hidden mode frees the complete room, physics space, textures and render target; no offscreen physical world continues running.

## Verification

331 core/art/gallery/physics/input/soak checks passed, plus 31 exported lifecycle checks. The physics suite passes at 15/30/60 simulated render cadences with identical measured walking distance and jump peak. It covers wall/corner and underside collisions, the full authored perch circuit, 30 ball drops, swept dragging, throw bounds, sleeping, crate nudging and pause.

The final ten-simulated-minute roaming soak visited all six perches with both toys present, no node growth and 0 route recoveries. Maximum initial-impact floor penetration was 2.1461181640625 world pixels (below the explicit 3.5-pixel transient solver check); settled drops remain above the floor. Continuous collision detection prevents tunneling, not every sub-step contact overlap.

Input tests cover compact/expanded coordinate mapping, separate physics spaces, opposing keys, focus release, out-of-play-area drag cancellation, window-level release and safe airborne restoration. Window-local synthetic InputEvent objects exercise handlers; physical desktop input was not automated after the earlier Escape stop. Compact/expanded captures come from the exported game's own renderer.

## Exported performance

Five wall-clock minutes per mode. Expanded mode cycles actual 15/30/60 FPS caps while physics remains at 60 Hz. All runs are outside editor/debugger on Ryzen 5600 / twelve logical CPUs, 16 GB, RTX 3050, Windows 11. CPU uses whole-machine capacity. Private means committed MiB; private resident memory is separate.

| Mode | Private mean / max MiB | Private resident mean MiB | CPU average | Engine textures max MiB | Private mean Δ vs Phase 2 reference |
|---|---|---|---|---|---|---|
| compact_visible | 135.0559 / 138.4844 | 80.5823 | 0.4999% | 14.3043 | 0.44 |
| expanded_visible | 137.1818 / 139.5586 | 78.5288 | 0.4149% | 15.9566 | 2.9 |
| inactive_tray | 131.011 / 136.5898 | 73.5262 | 0.0164% | 0.3252 | 5.62 |

Original RAM/CPU goals and reference GPU limits passed. Visible engine texture allocation stayed under the 16-MiB reference ceiling; pet atlas payload remains 9.33 MiB. Sampled startup/transition private peak: 165.6602 MiB; resident peak: 154.7461 MiB. Sampling can miss shorter peaks. Deltas include runtime/workload/allocator changes and are not a per-object allocation cost.

Twenty hide/restore cycles kept room node counts bounded. The entire hidden sample drew no frames, advanced no world time, retained no content cache and had no live physics room. Native tray restoration recreated the room. Engine/driver allocators may retain committed memory after resource release; do not infer zero RAM from zero cached pages.

## Open and continue

Run ../release/game-only-phase3/Kronos.exe with Kronos.pck beside it. [Controls and build instructions](README.md). Hold Left/Right or A/D/arrows to walk; Jump/Space/W/Up to jump; Roam/T to explore; drag ball/crate; Reset/R to reset. Small green perch markers request routes.

This is a graybox movement foundation. No decorative room art, real bed/bowl/food interactions or inventory effects were added. Distance-driven sprite cadence is not per-paw IK; final gait/contact polish remains a refinement. Real OS suspend/resume, alternate physical DPI/monitors and low-end integrated graphics remain hardware follow-up. Earlier phase releases are preserved, normal legacy save hashes are unchanged since the Phase 0 incident, and all runtime tests use isolated profiles. No commit, push or release publication was made.

Evidence: [summary](physics-release/summary.json), [release checks](physics-release/integration-results.json), [physics CSV](physics-release/physics-samples.csv), [hardware](physics-release/hardware.json), [soak](room-soak.json), [input checks](room-input-tests.json), [15 FPS](physics-15.json), [30 FPS](physics-30.json), [60 FPS](physics-60.json), [hashes](timed-build-manifest.json), [acceptance](timed-acceptance.json), [compact capture](physics-release/compact.png), [expanded capture](physics-release/expanded.png).

