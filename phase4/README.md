# Autonomous care slice

Build and run from the repository root:

```powershell
./phase4/Build-Care.ps1 -Test -Benchmark
./release/game-only-phase4/Kronos.exe
```

Keep Kronos.exe and Kronos.pck together. This is a local build; it has not been published or pushed. The previous phase players remain available.

The Shiba explores by itself. Click the bed or Nap to invite a nap; click it again or Wake to stretch. Drag and release the cloth ball, or Play to invite a chase and nudge. The chase chooses a perch on the ball's support surface and replans when it moves, including beneath the ledge. Select Berry, Porridge or Water, then Serve. A prepared portion waits for the pet when it is hungry/thirsty. Click the bowl to invite another attempt. Click the pet for a reaction, or empty room space to suggest a destination. Suggestions interrupt the current action safely; they do not replace autonomy with direct movement.

Each prepared unit has three visible portions. A bite/sip cue shows the food, then a swallow saves one portion. The final swallow consumes that unit and awards a small trust reward once. Berries are the current favorite. A full pet refuses without losing the portion. Bed and ball rewards have cooldowns. The pantry is a free prototype: crafting, stock, economy and unlocks come later.

Phase 3's movement controls were testing tools. They are now hidden from normal play. To open that separate graybox view, use:

```powershell
./release/game-only-phase4/Kronos.exe -- --movement-test=true
```

The title moves the window. Expand/Compact, Pin and scale control its presentation. Hide, Escape, close or minimize enters inactive mode. Restore using the tray menu; Quit or Ctrl+Q exits. Compact care view is 480×280 logical pixels; expanded is 768×432, both presenting the same isolated 480×180 physics world.

Hidden mode cancels in-flight care, saves partial food and positions, frees the room and texture cache, pauses physics and renders no frames. Restore/restart creates a new action identity and resumes a remaining portion if needed. No food or trust is earned while hidden or offline. Bounded elapsed-time reconciliation gently updates needs on return.

The rebuild uses its own profile, `%APPDATA%/Godot/app_userdata/KronosGame/game-only`. Schema 1 migrates to schema 2 with care state and keeps a valid backup. Partial portions, stable food IDs, trust, cooldowns and pet/ball positions survive restart. Future schemas remain protected. All verification uses isolated `phase4/.work` profiles.

Verification commands (new run names prevent overwriting evidence):

```powershell
./phase4/Measure-Care.ps1 -Stage capture -RunName care-review -SampleSeconds 30
./phase4/Measure-Care.ps1 -Stage restart-save -ProfileName restart-review -RunName restart-save
./phase4/Measure-Care.ps1 -Stage restart-resume -ProfileName restart-review -RunName restart-resume
./phase4/Measure-Care.ps1 -Stage benchmark -RunName care-release -SampleSeconds 900
./phase4/Summarize-Care.ps1 -RunName care-release
./phase4/Measure-Care.ps1 -Stage inactive -RunName care-hidden-check -SampleSeconds 300
```

The full benchmark exercises all three foods, naps and play for 15 minutes in each visible mode, then deliberately hides/shows the room 20 times and measures five minutes hidden. That cycling is an automated lifecycle stress test. A benchmark-only fixture serves food repeatedly to exercise the systems; the normal game does not generate food automatically. Framebuffer PNG captures are confined to the separate visual-review run to avoid readback allocations in the memory workload. CPU percentages use the whole machine. Process private, resident and GPU memory are distinct metrics.

For the recorded reference, the user closed the process after its active measurements and cycle checks because the cycling looked like glitching. The completed active samples remain in care-release-verified; the hidden sample was repeated separately in care-inactive-verified after warming every pet/prop page and starting a partial meal. Production files and the player pack are identical; the second benchmark pack only adds a hidden-only probe. The separate hidden sample does not measure retained heap after the entire 30-minute soak. Both runs and their distinct instrumentation hashes are retained. Validate this recorded reference with:

```powershell
./phase4/Finalize-Care.ps1 -RunName care-release-verified -InactiveRun care-inactive-verified
```

The care props use one 512×512 atlas. Shiba imports now cap at 768 pixels: 5.25 MiB base RGBA8 plus 1 MiB props, with no mipmaps. Source PNGs are unchanged. Runtime engine textures retain the original 16-MiB reference ceiling with care props included; original process RAM/CPU goals also remain unchanged. See [the final report](PHASE4_REPORT.md) for measured results and open hardware checks. The room remains a collision graybox; finished environments, costumes, sound and economy are later work.
