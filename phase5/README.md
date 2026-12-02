# Small transparent Kronos and costumes

```powershell
./phase5/Build-Costumes.ps1 -Test -Benchmark
./release/game-only-phase5/Kronos.exe
```

Keep Kronos.exe and Kronos.pck together. The default native window is **320×144 logical pixels at 100% scale**, with a genuinely transparent background. On a fresh profile it starts above the taskbar. Existing window positions and accessibility scale are retained. The Shiba remains autonomous. Move is a drag handle; Menu (or F1) opens the 420×320 care/wardrobe view. Close menu returns to the small pet strip. The game starts small again on the next launch.

The menu offers feeding, nap, play and wake controls plus three costume slots. The woodland cap, berry bandana and moss quilt vest are starter pieces, one owned copy each. Select an item and Try to preview it on the moving pet; Equip saves the selection; Remove unequips that slot. Cancel preview, closing the menu, or hiding the app restores the saved outfit. Preview never changes ownership or consumes an item. The three slots combine freely; there are no outfit-combination pet sheets.

Pin and scale remain in the menu. The tray offers restoration, the menu, always-on-top and Quit. Hide/close/minimize or Escape enters inactive mode; Ctrl+Q exits. The old movement test is still available with `-- --movement-test=true` and uses its separate graybox interface.

Schema 3 migrates game-only schemas 1/2, preserving care, trust, food and preferences while granting the three prototype items once. Equipped slots and ownership counts are validated; future/corrupt saves stay protected. Normal profile: `%APPDATA%/Godot/app_userdata/KronosGame/game-only`; all our verification profiles are isolated under phase5/.work. No legacy credentials or saves are loaded.

Costumes follow per-frame head/neck/body sockets and mirror with their parent anchors. There are standing, seated/eating and curled variants, plus authored bow/stretch fitting offsets. Body, neck, head and mouth cues have explicit layer order. Each item shares one 384×128 imported strip: 0.1875 MiB base RGBA8 each, 0.5625 MiB total, no mipmaps. Original generated PNGs remain unchanged. Unused preview resources and their canvas draw references are released; hidden mode frees the entire presentation and cache.

The four [pose sheets](matrix/combined-matrix.png) review all 37 poses in both directions, individually and combined. The [art provenance](art-provenance.json) records the built-in image-generation prompts and saved source assets. This remains a small physics/care room with new costume art; connected rooms, finished environment illustration, additional pieces and crafting/economy come later.

Verification (choose unused run names to retain evidence):

```powershell
./phase5/Measure-Costumes.ps1 -Stage capture -RunName my-costume-capture -SampleSeconds 30
./phase5/Measure-Costumes.ps1 -Stage restart-save -ProfileName my-wardrobe -RunName my-save
./phase5/Measure-Costumes.ps1 -Stage restart-resume -ProfileName my-wardrobe -RunName my-resume
./phase5/Measure-Costumes.ps1 -RunName my-costume-run -SampleSeconds 60
./phase5/Summarize-Costumes.ps1 -RunName my-costume-run
```

The resource run samples 60 wall-clock seconds each: bare compact, cap, cap+bandana, full outfit, expanded full outfit and hidden. Each stage has a 10-second warmup. All three pet pages are warm for comparison. It then verifies 100 preview cancellations, 100 equipment changes, GPU texture release, one hidden unload and restoration. There is no repeated hide/show loop. Benchmark windows ignore physical input/focus, so the PC remains usable. Capture/readback and the large pose-sheet renderer run separately from memory measurement. This is a phase-specific reference sample, not a repeat of the Phase 4 30-minute active soak.

See [the measured report](PHASE5_REPORT.md) for results, exact hashes and remaining hardware checks. The small taskbar-oriented presentation uses [TBH’s official description](https://store.steampowered.com/app/3678970/TBH_Task_Bar_Hero/) as a form-factor reference; its memory usage is not used as an unmeasured claim.
