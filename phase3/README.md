# Phase 3 — movement and physics test room

Build from the repository root with `./phase3/Build-Physics.ps1 -Test -Benchmark`. Player files are `release/game-only-phase3/Kronos.exe` and `Kronos.pck`; keep them together. Earlier phase releases remain separate. Use this script's explicit output path to preserve those snapshots.

## Play the test room

- Hold **Left/Right** buttons, **A/D** or arrow keys to walk.
- **Jump**, **Space**, **W** or **Up** requests a jump. Grounded anticipation, a short jump buffer and coyote interval make input forgiving; no double jump is provided.
- **Roam / T** toggles autonomous exploration. Click a small green perch marker to request a reachable route through the room.
- Drag the **red ball** or the **wooden test crate**. Moving/releasing throws with bounded velocity; leaving the play area or losing focus drops safely without a throw.
- **Reset / R** resets the test room. The Kronos title bar is the separate window-drag region; toy drags cannot move the window.
- Expand/Compact changes presentation scale. Hide/Escape/minimization releases the physics room; tray restore recreates it safely.

This is a collision graybox, not finished environment art. No new image or audio assets were introduced. Feeding, furniture interaction lifecycles, inventory transactions and additional rooms remain later phases.

## Architecture and limits

The simulation is always **480×180 world units at 60 physics Hz** in its own World2D/SubViewport. A fitted TextureRect presents it at either window size. Input maps through the fitted rectangle, so letterboxing, DPI or widget scale do not change physics distances or jump height. Physics interpolation smooths body transforms; authored sprite poses and socket changes remain discrete.

RoomLayout owns solid floor, ceiling, walls, two steps, an elevated ledge, six approach anchors and a directed reachability graph. Breadth-first routes use authored takeoff positions. There is no navmesh, platform solver or collision with the Windows desktop.

ShibaController is a CharacterBody2D with acceleration/braking, floor snap, bounded gravity, grounded anticipation, a 120-ms jump buffer, an 80-ms coyote interval, jump/fall/landing states and obstacle-triggered jumps. Walk pose phase advances from actual horizontal distance rather than wall time; the standalone art gallery retains authored timers. Real jumps disable the gallery's extra pose lift. This is distance-linked sprite animation, not per-paw IK or a final artist-polished gait.

ToyBody is a RigidBody2D with shape CCD, collision-swept kinematic dragging, 240-unit/s throw cap, 300-unit/s flight cap and damping. Limits are written only when exceeded, so settled bodies can sleep. Drag movement runs at physics cadence; unheld toys have no script `_physics_process`. The room has one Shiba, one ball and one crate; no unbounded prop spawning.

Collision layers: terrain 1, Shiba 2, toys 4. Toys collide with terrain, the pet and each other; the pet can nudge them. A short transient contact overlap is normal in the rigid-body solver: the ten-minute soak records about 2.15 world pixels at initial impact, below the 3.5-pixel check. Settled ball drops must return above the floor; crossing through it is a failure.

In-session snapshots preserve pet/toy positions and roaming preference across hidden mode. Held controls, drag ownership and velocities are discarded safely. The entire room, physics space and render target are freed while hidden; no unseen room simulates. These test-room positions reset on application restart and are not yet part of the durable schema. Existing game and legacy saves are not migrated.

## Verification

Evidence has two stages: physics-release/ contains the full five-minute-per-mode reference and actual 15/30/60 render stress; physics-final-controls/ confirms the final controls with 30 seconds per mode. Movement, collision, animation and atlas code/assets are unchanged. The refinements affect control contrast, game-key consumption and editor export destinations. TIMED_BASELINE_REPORT.md, timed-source-manifest.csv and timed-build-manifest.json preserve the earlier reference. Use `Finalize-Physics.ps1 -RunName physics-final-controls -Confirmation` for the short run. Earlier capture/aborted UI-review directories are development evidence only.

`PhysicsTests.gd` runs at simulated render cadences 15/30/60 with 60-Hz physics: walking distance, wall and platform underside collisions, jump height, the complete authored perch loop, 30 ball drops, swept dragging, throw caps, sleeping, crate nudging and pause. The same traversal needs no recovery teleport.

`RoomSoakTests.gd` runs ten simulated minutes with both toys and a deterministic roaming seed; all six perches must be visited, bounds/speed/contact checks pass and node counts stay stable. `RoomInputTests.gd` checks fixed-world scaling, separate physics space, opposing keys, focus release, pointer ownership, drag cancellation and safe airborne restoration. Core save, Shiba asset and gallery suites remain regression checks.

The exported `PhysicsReleaseProbe` tests window-local input, hiding while dragging, real native scaling, 20 world unload/restore cycles and a five-minute hidden interval. Expanded measurement cycles actual 15/30/60 FPS caps with fixed 60-Hz physics. It writes engine/physics CSVs and compact/expanded captures through the game's own renderer; no desktop automation is used.

```powershell
./phase3/Measure-Physics.ps1 -RunName my-physics-run
./phase3/Finalize-Physics.ps1 -RunName my-physics-run
```

The player export excludes verification scripts. Benchmark saves use isolated `phase3/.work/profiles` directories. `game-source-manifest.csv` and `build-manifest.json` pin the measured source/artifacts; do not edit production code during a timed run.

## Performance contract

Original private-memory goals/ceilings remain: compact 150/250 MiB, expanded 250/350 MiB, hidden 150/200 MiB. CPU goals remain 1%/3%/0.2% of the reference machine's whole CPU. Pet atlas payload remains unchanged at 9.33 MiB base RGBA8 across three pages.

Keep the **16 MiB measured engine texture ceiling** at the reference 100% window scale: Phase 2 used up to 15.18 MiB, and this phase adds one 480×180 render target (0.33 MiB base color before renderer overhead), room controls and associated buffers. This is a separate limit from pet payload, process private memory and GPU driver allocations. Physical DPI/other scale configurations still require resource validation. Hidden mode must retain no cached content or live room and draw no frames. Reference GPU limits remain 64 MiB each dedicated/shared and <=1% visible / <=0.2% hidden average busiest-engine use.

Measurements describe the recorded Ryzen 5600, 16-GB, RTX 3050 Windows PC. They do not certify integrated graphics, alternate physical displays or real OS suspend/resume; those hardware follow-ups remain open. No commit, push or release publication is part of this phase.
