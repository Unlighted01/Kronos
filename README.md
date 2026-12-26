# Kronos — Desktop Auto-Move Platform RPG

Kronos is a Godot 4.8 desktop RPG for Windows. The party moves, gathers and battles automatically. You choose its heroes, builds, formation and destination.

**M4-F Steps 1 and 2 · Source release**

[Releases](https://github.com/Unlighted01/Kronos/releases) · [Game overview](PROJECT_SUMMARY.md) · [Roadmap](ROADMAP.md#m4-f) · [Developer handover](DEV_CONTEXT.md) · [Verification results](M4-F_STEPS1-2_RESULTS.md)

## What is included

The source release contains gameplay code, Godot project files, verification tools, written guides and numerical test results. Current art, asset generators, screenshots, Windows executables and packaged game data are excluded. Older files on the main branch predate the packed Dragoon atlas. They cannot reproduce this build.

## Run a complete local copy

1. On Windows, use Godot 4.8 with the matching M4-F project content. The source archive alone is incomplete.
2. If you have the matching content, place it under `kronos-game/content/`. Keep the packed hero sheet and its matching `rpg/manifest.json` together. Open `kronos-game/project.godot` in Godot, allow resource imports to finish and press F5.
3. If you already have the Windows build, run `release/kronos-rpg/Kronos.exe` with `Kronos.pck` beside it. GitHub's source ZIP does not contain these files.

## First expedition

Open **Portal**, select an unlocked stage and depart. Let the party gather or press **R** to fight early. Hover over hero letters in combat to inspect roles, partners and charges. Return to town with a survivor to bank cargo. Open **Hero → Equip** to inspect upgrades. See [controls](#controls) and [recovery](#profile-recovery-on-windows).

## Profile recovery on Windows

Kronos stores the default profile under `%APPDATA%\Godot\app_userdata\Kronos\kronos-rpg`. A launch with `--profile-root` uses that directory instead. A read-only session cannot save progress. Close the extra instance and use the original one if it is still running.

After a crash, close Kronos and wait at least three seconds before reopening. Kronos checks the recorded process ID against Windows before reclaiming a complete lock. If the owner record is incomplete or the Windows check fails, the profile stays protected.

For a persistent incomplete lock, follow this procedure only when the profile is exclusively yours.

1. Close all copies, including tray and editor runs. Restart Windows if necessary. Confirm in Task Manager that no Kronos or Godot process is using the profile. If you cannot verify this, leave the lock in place.
2. Copy the entire profile to a separate backup directory. Keep all JSON files and the lock directory together.
3. In the original profile, rename only the `session.lock` directory to an unused name such as `session.lock.recovery-1`. Keep that directory for diagnosis.
4. Start one copy and verify your progress. If loading still fails, close the app and preserve the backup. Use a matching or newer build for a newer-schema warning. Renaming a lock cannot repair malformed save content.

Kronos prefers `state.json`, then `state.previous.json`, then `state.pending.json`. A future schema or unresolved v9 migration in any candidate blocks writes. The transient `state.staging.json` is never a recovery source.

## Core Loop
- **Town HQ (`x: 0..1600`):** Expand Cottage (`Stages 0–4`), build and manage multi-instance structures (**Blacksmith**, **Town Hall**, **Barracks**, **Medical Camp**, **Tudor Tavern**), craft/enhance modular gear from monster materials, recruit heroes, and enter the **Town Portal** (`x = 1548`).
- **Expedition Frontier.** Choose up to four heroes from Paladin, Ranger, Mage, Assassin and Dragoon. Gather cargo during the farm timer, then fight timed waves and regional bosses. Press **R** to start a fight early when eligible.
- **Preparation.** Use Portal → Prep for formation, support pairs and endgame choices. Contracts count ready heroes at fight entry. Open Hero → Equip and click the set box to check bonuses and caps.

## Expedition retreat and recovery

Return with at least one active survivor to bring all carried resources and materials home. Abort stops the current fight and keeps the party in the expedition. Neither action earns a clear for unfinished combat.

When the last hero falls, the party evacuates with half of each resource and material, rounded down separately. Earlier clears still count. If the final monster and final hero fall in the same simulation tick, evacuation takes precedence over an uncommitted victory.

If the save retry prompt appears, restore access to the profile and press **R** in the game. Keep the same session open until the save succeeds. A pending settlement is held in memory.

## Expedition suspension and restart

**Hide to tray with Esc** to pause an expedition in place. Restore resumes gathering, regrowth, combat and portal travel at the same point. The party gains no healing or mana while away. Town construction and medical care still use the normal offline rules, capped at eight hours.

**After quitting or restarting**, surviving adventurers wait at a safe checkpoint. Press **R** to begin a fresh fight or choose **Return** to bring the party home. The last successful save keeps injuries, mana, inventory, kill rewards, cargo, satchel contents and banked clears. Spent outbreak gauge stays spent. A defeated party evacuates under the normal defeat rules.

A restart discards the live wave, enemies, positions, attack and animation state, temporary combat effects, projectiles, spawn schedule, portal animation, random sequence and gathering and regrowth timers. It grants no extra gathering period or victory. Pending rewards that failed to save can only be retried in the running session.

## Controls
- **Settings → Size** offers three presets. 1× is 360×162, 2× is 400×180 and 3× is 440×198 before Windows scaling. The labels indicate preset order. New profiles start at 1×. The former 1.5× preview maps to 2×.
- **Auto-move.** The party coordinates gathering, construction, rest and combat.
- **Click / Drag:** Click enemies to prioritize targets, click Town buildings/plots to manage or prioritize builds, click portals to deploy/return, or drag the strip to reposition the desktop window.
- **`B`:** Cycle backdrop (`ground` transparent grass strip → `scene` multi-layer backdrop → `clear` floating transparent strip).
- **`←` / `→`:** Pan camera in Free Camera (`[F]`) mode (`R` triggers dungeon raid when eligible).
- **Esc** closes an open panel first. From the strip it hides Kronos in the tray and pauses play.
- **`Ctrl+Q`:** Save atomically (Schema `v10`) and quit.

## Documentation Index
| Document | Purpose |
| :--- | :--- |
| [Overview](PROJECT_SUMMARY.md) | Current gameplay, milestone history and findings |
| [Developer handover](DEV_CONTEXT.md) | Source map, constraints and next steps |
| [Local roadmap](ROADMAP.md) and [issues](ISSUE_TRACKER.md) | Planned work, evidence and open decisions |
| [Latest verification](M4-F_STEPS1-2_RESULTS.md) | Build evidence, comparisons and benchmark limitations |
| [KRONOS_CODEBASE_REFERENCE.md](./KRONOS_CODEBASE_REFERENCE.md) | Historical Schema `v5` line-by-line reference audit (`2026-12-08`) |
| [KRONOS_GAMEPLAY_SYSTEMS_MATRIX.md](./KRONOS_GAMEPLAY_SYSTEMS_MATRIX.md) | Historical Schema `v5` systems matrix (`2026-12-08`) |

## Running and verification

These commands require the complete local copy described above. To launch from source or run the full isolated suite, use PowerShell from the project folder with Godot 4.8 and Python 3 installed. The example looks for the WinGet console executable. For other installations, set $engine to your console executable.

```powershell
$engine = (Get-ChildItem "$env:LOCALAPPDATA/Microsoft/WinGet/Packages/GodotEngine.GodotEngine_*/Godot_v4.8*console.exe" | Select-Object -First 1).FullName
Set-Location -LiteralPath ./kronos-game
& $engine --path .
# After closing the game, run the isolated verification suites.
python -B verification/run_tests.py --godot $engine --repeat 3 --timeout 300
```

For versioned exports, older-save checks, tray testing and release promotion, follow the [developer handover](DEV_CONTEXT.md#one-integrated-cycle).
