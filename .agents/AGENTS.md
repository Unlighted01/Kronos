# Kronos Project — Agent Rules

## Project Context
- **Engine:** Godot 4.7.2 (GDScript, GL Compatibility / ANGLE D3D11 on Windows)
- **Genre:** Compact desktop side-scrolling auto-move platform RPG (320×144 window over a 960×144 logical ground strip)
- **Art Style:** Crisp pixel art — real 100×100 character sprite sheets (`Soldier`, `Orc`, `Demon_A`, `Blood Monster_A`), curated 16×16 Raven Fantasy Icons, and integer-pixel woodland/cottage/mine props (`TEXTURE_FILTER_NEAREST`, no mipmaps)
- **Project Root:** `c:\Users\netne\Codes\Kronos\Kronos\kronos-game`
- **Raw Asset Library:** `c:\Users\netne\Codes\Kronos\Kronos\Assets\Game assets` (staged into `kronos-game/content/rpg/` via `kronos-game/tools/ImportRpgAssets.py`)
- **Live Roadmap & Handoff Board (Whimsical):** https://whimsical.com/2MVuAqYTSbRDneqtVA4YGX (board ID `2MVuAqYTSbRDneqtVA4YGX`, workspace `ResearchMate`) — keep this board updated when completing milestones or changing architecture.

## Godot Validation — Non-Negotiable

1. **After every GDScript edit**, run the syntax check before declaring success:
   ```powershell
   & "C:\Users\netne\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\netne\Codes\Kronos\Kronos\kronos-game" --check-only -s res://path/to/script.gd 2>&1
   ```
2. **Run headless tests** (`RpgCoreTests.gd` and `RpgGameplayTests.gd`) with isolated `--test-root` before reporting milestone completion.
3. **Never claim code works without verifying.** If the build or test tool fails, quote the exact error and fix it.

## Anti-Hallucination Guards

1. **Keep responses focused** — re-anchor to the task if drifting.
2. **One module at a time** — validate scripts incrementally.
3. **Show the error, then the fix** — always quote exact errors before patching.
4. **No phantom features** — do not describe visual or runtime behavior you have not verified.

## Code Standards (GDScript)

1. No `print()` in production runtime scripts (`verification/` tests may print summaries).
2. Every `_process` / `_physics_process` must be intentional and stop cleanly when hidden (`INACTIVE`).
3. Use `queue_redraw()` (Godot 4 API) and `CanvasItem.TEXTURE_FILTER_NEAREST` for pixel clarity.
4. Keep runtime assets under `res://content/rpg/` loaded through `ContentCatalog` (bounded cache, released on hide).
5. Keep persistence atomic and validated via `SaveRepository` + `StateFormat` + `ProfileLease`.

## Release Workflow — "Push Release"

Whenever Kian asks to **"push release" / "release version" / "push released"**:
1. **Headless Export:**
   ```powershell
   & "C:\Users\netne\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\netne\Codes\Kronos\Kronos\kronos-game" --export-release "Windows Release" "../release/kronos-rpg/Kronos.exe"
   ```
2. **Package Zip:** Compress `release\kronos-rpg\*` into `release\Kronos-RPG-Windows.zip`.
3. **Publish GitHub Release:** Create and publish via `gh release create` with `.zip` attached when explicitly authorized.
