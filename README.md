# Kronos — Desktop Auto-Move Platform RPG

A compact, low-memory **Godot 4.7.2** desktop side-scrolling auto-move RPG running inside a 320×144 transparent borderless strip across a 960×144 woodland frontier.

- **Roadmap & Architecture Board (Whimsical):** https://whimsical.com/2MVuAqYTSbRDneqtVA4YGX

## Core Loop
- **Camp (`x: 0..320`):** Build and upgrade the 5-stage slate-and-timber cottage (`stakes → footing → timber frame → plaster walls → finished`) and rest to recover HP.
- **Woodland (`x: 320..640`):** Automatically chop the Oak tree for **Wood** and mine the Stone Deposit for **Stone**.
- **Mine Frontier (`x: 640..960`):** Patrol and battle enemies emerging from the Mine Entrance (`Orc` → `Blood Monster` → `Demon`) for **XP** and **Gold**.

## Controls
- **Auto-Move:** Hero automatically gathers resources, builds the cottage, hunts enemies, and retreats to camp when low on HP.
- **Click:** Click an enemy to focus combat, click the Oak / Stone Deposit / Cottage to prioritize gathering or building, or drag the upper strip to move the desktop window.
- **`B`:** Cycle backdrop (`ground` grass strip with transparent sky → `scene` woodland dusk sky → `clear` floating transparent strip).
- **`F1`:** Toggle the non-overlay **Camp / Stats** view inside the same 320×144 window.
- **`Esc`:** Hide to system tray (pauses simulation & rendering and releases textures).
- **`Ctrl+Q`:** Save and quit.

## Asset Staging
Curated runtime assets live in `kronos-game/content/rpg/` and are staged from `Assets/Game assets/` and `kronos-game/tools/prop_sources/` via:
```powershell
python kronos-game/tools/ImportRpgAssets.py
```

## Running & Testing
```powershell
# Run in Godot 4.7.2
& "C:\Users\netne\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe" --path "c:\Users\netne\Codes\Kronos\Kronos\kronos-game"

# Headless verification suites
& "C:\Users\netne\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\netne\Codes\Kronos\Kronos\kronos-game" -s res://verification/RpgCoreTests.gd -- --test-root="$env:TEMP\kronos-rpg-core"
& "C:\Users\netne\AppData\Local\Microsoft\WinGet\Packages\GodotEngine.GodotEngine_Microsoft.Winget.Source_8wekyb3d8bbwe\Godot_v4.7.2-stable_win64_console.exe" --headless --path "c:\Users\netne\Codes\Kronos\Kronos\kronos-game" -s res://verification/RpgGameplayTests.gd -- --test-root="$env:TEMP\kronos-rpg-play"
```
