> **Current: Phase 7A Home visual benchmark.** A flat, transparent woodland arrangement with no ramps/platforms and a quieter Care/Wardrobe menu. Run release/game-only-phase7/Kronos.exe. [Controls and build](../phase7/README.md) · [visual/performance report](../phase7/PHASE7_HOME_REPORT.md). The sections below retain Phase 6 architecture details; raised supports are superseded by flat production layouts.

# Kronos — small transparent woodland game

Godot 4.7.2 standard, Windows x86_64, Compatibility renderer. The current Phase 6 player defaults to a **320×144 transparent pet strip** at 100% scale. An autonomous storybook Shiba explores, jumps, eats/drinks, naps and plays with a draggable ball. Menu/F1 opens care and a three-slot wardrobe at 420×320; closing it returns to the small view. The legacy productivity project is not loaded or exported.

```powershell
./phase6/Build-Rooms.ps1 -Test -Benchmark
./release/game-only-phase6/Kronos.exe
```

Keep the executable and pack together. The official runtime's disk size is not its process memory use; the Phase 6 game pack is about 1.76 MiB. Earlier phase players are preserved. [Controls and verification](../phase6/README.md) · [Measured report](../phase6/PHASE6_REPORT.md).

## Play

Move is a drag handle. Menu/F1 reveals care and wardrobe controls; Pin and scale live in that menu. The tray supplies restoration, expanded menu, always-on-top and Quit. Hide/close/minimize or Escape enters inactive mode; Ctrl+Q exits. A fresh profile starts above the taskbar; existing window position and accessibility scale are retained. Relaunch starts compact.

Select Berry, Porridge or Water and Serve; click the bowl to invite a taste. Click bed/Nap, Play or Wake to suggest care. Drag/release the cloth ball; click the Shiba for a reaction or empty room space to suggest a route. The pet resumes its autonomous choices afterward. The optional old graybox movement view is `-- --movement-test=true`.

Woodland cap, berry bandana and moss quilt vest are the three starter items. Head, neck and body combine independently. Try previews on the moving Shiba, Equip saves and Remove unequips one slot. Cancel preview, closing the menu or hiding restores the saved outfit. The inventory reports owned copies; equipping never consumes a piece. Crafting/economy and further pieces are later work.

## State and inactivity

Default profile: `%APPDATA%/Godot/app_userdata/KronosGame/game-only`; developer/tests use explicit isolated `--profile-root` paths. Schema 4 migrates game-only schemas 1/2/3, preserving care, food, trust and preferences and adding starter ownership/equipment. Checked temporary writes and rename protect the primary, validated backups allow recovery, future/corrupt saves remain protected and a profile lease prevents concurrent writers. Legacy saves/credentials are not read.

Each food unit has a stable ID and three durable portions. Swallow receipts, capped at 32, prevent duplicate consumption/rewards; partial meals survive interruption/restart. Trust and cooldowns are bounded. Hidden mode cancels preview/care actions, saves partial food/equipment/positions, releases the presentation/physics world/render target/cache, pauses physics, disables rendering and reduces the host to four wakeups per second. It performs no care simulation or consumption. Return applies bounded time reconciliation and restores the outfit with safe velocities.

## Modules and resources

| Module | Responsibility |
|---|---|
| Main.gd / desktop/DesktopShell.gd | Protected lifecycle, native transparent window, menu, tray, positioning and scaling |
| core/StateFormat.gd / SaveRepository.gd / ProfileLease.gd | Validation, migration, checked persistence and single-writer protection |
| core/WorldSession.gd / ContentCatalog.gd | Data-only time state and on-demand resources; eight-entry cache with explicit release |
| pet/ShibaActor.gd / ShibaAnimations.gd | 37 poses, 19 clips, sockets, layers, mirroring and tokened cues |
| room/ShibaController.gd / RoomLayout.gd / ToyBody.gd | 60-Hz movement, authored reachable routes, solid collisions and bounded toy physics |
| care/CareLedger.gd / CareDirector.gd | Durable portions, trust/needs, autonomous care priorities and cancellation |
| care/CareRoom.gd / CareView.gd | Isolated 480×180 world, transparent presentation, scaled input and on-demand controls |
| exploration/ExplorationState.gd / RoomExplorer.gd | Durable journeys/discovery, autonomy and walk-to-door handoff |
| exploration/GardenLayout.gd / RoomArt.gd | Mirrored routes, current-room art and explicit eviction |
| costumes/Wardrobe.gd / WardrobeMenu.gd | Slot/count validation, preview, equip/remove and inventory menu |
| costumes/CostumeSet.gd | Shared costume textures, per-pose fitting, mirroring and explicit resource release |

Imported Shiba pages total 5.25 MiB base RGBA8; care props add 1 MiB; three costume strips add 0.5625 MiB. The current room adds 0.125 MiB (home) or 0.5 MiB (garden); the outgoing room page is evicted. All imports disable mipmaps, original PNG sources remain unchanged, and only visible/equipped resources are acquired. Maximum active cache is eight pages; hidden cache is zero. The visible engine-texture ceiling remains 16 MiB, with process RAM and GPU allocations measured separately. [Current visual contract](DESIGN.md).

## Verify and continue

The Phase 6 suite passes 887 automated checks, including actual autonomous routes, interruption safety, migration and 100 scene swaps. Export checks cover alpha/layout, real-process room/outfit/partial-food restoration and one-time offline arrival. The resource run compares both rooms before/after 100 swaps with full costume, plus menu and hidden samples. Player packaging excludes verification scripts.

Home and Moss Garden connect through authored doorways. Click a doorway, select the room in the menu or use compact Home; the pet walks to the exit before crossing. Autonomous visits have cooldowns. One world is loaded at a time, while separate ball positions and discovery persist. Garden feeding/nap requests return home first. Hidden journeys resolve one scheduled outcome in data without unseen physics. Finished environment dressing, further costume pieces and economy remain later work. Physical OS suspend/resume, alternate physical DPI/monitors and an 8-GB integrated-GPU machine remain hardware follow-up. No commit, push or publication was made.
