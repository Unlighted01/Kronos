# Connected woodland rooms

```powershell
./phase6/Build-Rooms.ps1 -Test -Benchmark
./release/game-only-phase6/Kronos.exe
```

Keep Kronos.exe and Kronos.pck together. The normal window remains **320×144**, transparent, at 100% scale. Move drags it; Menu/F1 opens the 420×320 care/wardrobe view. Existing scale and position are retained. The Shiba remains autonomous.

Home and Moss Garden connect through painted branch arches. Click a doorway or choose Home/Moss Garden in the menu: the Shiba walks to the exit before crossing. The compact Home button calls it back through the doorway. A location label announces travel. Autonomous visits have a 60-second cooldown; garden hunger or tiredness can bring it home for care. Direct interaction cancels travel, with a short cooldown before another autonomous attempt.

Home retains bed, bowl and cloth ball. Moss Garden has mirrored steps/perch, fern clusters and its own cloth ball. Each room retains its own ball position. Feeding and napping requests made in the garden queue a journey home first. Travel safely interrupts a meal, held ball or costume preview; partial portions and equipped clothes survive. Only one room, physics world and Shiba exist at a time. The outgoing world is freed before the next is built; its local art page is evicted while shared pet/costume/care pages stay cached.

The room art uses the built-in image generator. [Prompts and saved asset paths](art-provenance.json) describe the chosen clean branch-arch/fern atlas, warm home tint and two bounded imports. Home imports at 256×128 (0.125 MiB base RGBA8), garden at 512×256 (0.5 MiB); only the current page is loaded. No mipmaps. These are transparent room foundations with simple collision supports; full environmental dressing and richer plant interactions belong to Phase 7.

Schema 4 migrates game-only schemas 1/2/3. It stores discovery, stable room/object IDs, separate room positions, journey tokens and cooldowns alongside existing care/outfit data. A journey must save successfully before departure/arrival. Stale callbacks cannot consume food or complete a second arrival. Normal profile remains `%APPDATA%/Godot/app_userdata/KronosGame/game-only`; verification uses isolated profiles under phase6/.work. Legacy saves are untouched.

Hide/close/minimize/Escape enters inactive mode; restore using the tray, Ctrl+Q quits. Inactive mode releases the entire presentation/cache, stops rendering and physics, and runs no unseen movement or care. A pending journey becomes one scheduled data outcome after 12 seconds. Return/restart resolves it once at a safe doorway, with bounded elapsed-time reconciliation. Brief hiding resumes the approach. Food, rewards and trust are never simulated by the journey.

Verification (use new run names to preserve evidence):

```powershell
./phase6/Measure-Rooms.ps1 -Stage capture -RunName my-room-capture
./phase6/Measure-Rooms.ps1 -Stage restart-save -ProfileName my-rooms -RunName my-save
./phase6/Measure-Rooms.ps1 -Stage restart-resume -ProfileName my-rooms -RunName my-restore
./phase6/Measure-Rooms.ps1 -Stage benchmark -RunName my-room-run -SampleSeconds 60
./phase6/Summarize-Rooms.ps1 -RunName my-room-run
```

The memory run warms all shared pages, the menu and 100 room swaps, samples both compact rooms and the garden menu, performs 100 scene swaps, samples both rooms again and performs one hide/restore. Each measured stage lasts 60 seconds after 10 seconds of warmup. The allocation stress fixture places the Shiba at the exit; separate tests traverse actual authored routes, including the garden ledge. The native window does not repeatedly hide/show. Benchmark windows ignore physical input; no desktop input is injected. Framebuffer captures run separately from memory measurement.

The isolated offline restart fixture adjusts only its own timestamp by 30 seconds. It tests data reconciliation, not physical OS sleep. Physical suspend/resume, alternate DPI/monitor configurations and an 8-GB integrated-GPU machine remain follow-up checks. See [the measured report](PHASE6_REPORT.md) and [acceptance gates](acceptance.json). Previous phase players are preserved; no commit, push or publication was made.
