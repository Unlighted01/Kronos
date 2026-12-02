# Phase 6 — connected woodland rooms

Reference verified on 2026-12-02 with official Godot 4.7.2 Windows x86_64 release. The player stays 320×144, transparent, at 100% scale. Menu/F1 expands to 420×320; existing window position and accessibility scale persist. Earlier phase players are preserved; no commit, push or publication was made.

Home connects to Moss Garden through painted branch arches. The pet walks to an authored exit before crossing; the location label and arch outline announce intent. Click the doorway, choose a destination in the menu or use the compact Home call. Autonomous visits have a 60-second cooldown; cancellation delays another attempt for 15 seconds. Garden hunger/tiredness can request a homeward journey for care. Tests traverse both routes and return from the garden's raised perch.

Moss Garden mirrors the support/route layout and adds fern clusters and its own cloth ball. Home retains its bed, bowl and ball. Per-room ball IDs/positions, discovery, pet location, pending journey and cooldown persist. These are two transparent room foundations; full environmental dressing, plant interactions, ambience and progression remain Phase 7.

Only one room, isolated World2D, SubViewport and Shiba are live. The old viewport is freed across two process frames before replacement. Shared pet/care/costume pages stay cached; old room art is explicitly evicted. The active cache is eight pages with all three pet pages and the full outfit warm; hidden cache is zero. Imported home art is 256×128 / 0.125 MiB RGBA8; garden 512×256 / 0.5 MiB, no mipmaps. Both use the same clean generated branch/fern source with a warm home tint, imported separately to verify room-local eviction. [Built-in generation prompts, rejected revisions and saved assets](art-provenance.json). Shared base payload remains 6.8125 MiB; current-room payload totals 6.9375/7.3125 MiB. Driver/render target allocations are measured separately below.

Travel cancels feeding callbacks, releases held toys and cancels costume previews before departure; partial food and saved equipment survive. Journey IDs prevent stale/double completion, and checked persistence must succeed before state changes. Schema 4 migrates game-only schemas 1/2/3. Future/corrupt profiles stay protected, and existing single-writer/backup behavior remains. Real exported process restart restored garden discovery, one pet, full costume and a partial meal. All tests use isolated profiles; legacy save hashes are unchanged since the Phase 0 incident.

Inactive mode releases presentation, physics world, render target and content cache; physics/rendering stop. A pending trip becomes a single scheduled outcome after 12 seconds, reconciled on return at a safe doorway. Brief hiding resumes the approach. No unseen physics, food consumption or rewards run. Exported hidden checks prove frozen frames/world/care clock and exactly one arrival on restore. The offline process-restart fixture subtracts 30 seconds from its isolated timestamp; this is not a physical OS suspend test.

## Verification

887 automated checks passed, including 37 exploration checks, prior physics at 15/30/60 FPS, care/input/save regressions and costume fitting. Exploration covers failed writes, duplicate/stale journey tokens, feeding interruption, held-ball release, preview cancellation, per-room identity validation, real route traversal, schema migration and 100 scene swaps. Separate exported capture checks verify real alpha, small size, menu fit and autonomous doorway use; framebuffer images were visually reviewed.

310 resource-run checks passed. Each of 100 exported transitions has one pet/viewport, eight cached pages, no outgoing cached art and constant node/resource counts within each room. The stress fixture places the pet at its exit to isolate repeated allocation; the separate navigation checks walk the actual route. One final hide/restore avoids the earlier Phase 4 repeated native-window visibility stress. Production packaging excludes all verification scripts and includes the room manifest. Frozen production source and both exported artifacts are hash checked.

## Reference performance

Ryzen 5600 / 12 logical processors, 16 GB RAM, RTX 3050, Windows 11, outside editor/debugger. Each stage has a 10-second warmup and 60-second wall-clock sample; 2-second OS boundary margins are excluded. Menu/font, shared pet pages and 100 room swaps are warmed first, full outfit throughout. A separate 100-swap batch is then measured. Capture/readback runs separately. CPU is whole-machine capacity; private committed memory differs from resident working set. These are phase-specific samples, not a new 30-minute soak or a comparison with unmeasured TBH memory. The initial cold allocation run exceeded the 8-MiB pre/post drift gate despite stable object counts; its evidence is retained in room-release-verified with cold-run-review.json. The accepted repeat uses explicit room-allocation warmup with one subsequent room-neutral activity-label correction. The intermediate warmed run was intentionally stopped for that correction (warm-run-review.json).

| Mode | Private mean / max MiB | CPU mean | Engine texture max MiB | Cache pages |
|---|---|---|---|---|
| home_visible | 142.2122 / 142.3164 | 0.4688% | 10.7057 | 8 |
| garden_visible | 134.2183 / 134.3047 | 0.567% | 11.2057 | 8 |
| menu_garden | 137.2485 / 140.8047 | 0.603% | 11.8796 | 8 |
| settled_home | 132.8685 / 136.6328 | 0.4709% | 10.7057 | 8 |
| settled_garden | 135.8481 / 138.7891 | 0.4445% | 11.2057 | 8 |
| inactive_tray | 128.6986 / 129.6875 | 0.0335% | 0.445 | 0 |

| Same room before / after 100 transitions | Before mean MiB | After mean MiB | Delta MiB | Nodes / resources after |
|---|---|---|---|---|
| home_visible | 142.2122 | 132.8685 | -9.3437 | 187 / 38 |
| garden_visible | 134.2183 | 135.8481 | 1.6298 | 187 / 38 |

Neither same-room mean increases beyond the 8-MiB growth gate (a decrease is allowed); final-minute first/last 15-sample means remain within the 2-MiB sustained-growth gate. Node/resource counts plateau with no duplicate room objects. Allocator/workload noise is not an exact per-room cost. Original private-memory mean goals (150 compact/hidden, 250 menu), process ceilings, CPU/GPU limits and 16-MiB visible texture ceiling pass. Hidden retains less than 1 MiB engine textures, zero cache pages and zero rendered/world/care ticks. OS/driver allocators may retain process memory after resource release. Sampled whole-run private peak: 145.9453 MiB; shorter peaks can be missed.

Physical OS suspend/resume, alternate physical DPI/monitors and an 8-GB integrated-GPU machine remain open hardware checks. Desktop input was not injected. Native transparency and exported frame alpha were checked on this Windows reference.

Run ../release/game-only-phase6/Kronos.exe with its pack beside it. [Controls and repeatable checks](README.md) · [summary](room-release-final/summary.json) · [release checks](room-release-final/integration-results.json) · [transition counts](room-release-final/transition-samples.csv) · [compact garden](room-capture-final/garden-compact.png) · [menu](room-capture-final/garden-menu.png) · [restart](room-restore-final/integration-results.json) · [offline restart](room-offline-restore-final/integration-results.json) · [acceptance](acceptance.json) · [hashes](build-manifest.json) · [package](package-checks.json).
