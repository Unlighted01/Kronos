param([string]$RunName='release-verified')
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$run=Join-Path $PSScriptRoot $RunName
& (Join-Path $PSScriptRoot 'Summarize-Release.ps1') -RunName $RunName | Out-Null
$status=Get-Content (Join-Path $run 'status.json') -Raw | ConvertFrom-Json
$summary=Get-Content (Join-Path $run 'summary.json') -Raw | ConvertFrom-Json
$integration=Get-Content (Join-Path $run 'integration-results.json') -Raw | ConvertFrom-Json
$core=Get-Content (Join-Path $PSScriptRoot 'core-test-results.json') -Raw | ConvertFrom-Json
if(-not $status.completed -or $status.exit_code -ne 0 -or $integration.failed -ne 0 -or $core.failed -ne 0){throw 'Run or tests incomplete/failed'}
if($summary.modes.Count -ne 3 -or -not $summary.native_topmost_verified){throw 'Missing mode/topmost evidence'}
foreach($mode in $summary.modes){
    if($mode.sample_span_sec -lt 290 -or -not $mode.state_pass -or -not $mode.native_visibility_pass -or -not $mode.memory_goal_pass -or -not $mode.memory_ceiling_pass -or -not $mode.cpu_pass -or -not $mode.gpu_pass){throw ('Gate failed: '+$mode.mode)}
}
$inactive=$summary.modes | Where-Object mode -eq inactive_tray
if($inactive.frames_drawn_delta -ne 0 -or $inactive.world_seconds_delta -ne 0){throw 'Inactive work continued'}
$source=@(Import-Csv (Join-Path $PSScriptRoot 'game-source-manifest.csv') | ForEach-Object {
    $actual=(Get-FileHash -LiteralPath (Join-Path (Join-Path $repo 'kronos-game') $_.path)).Hash
    if($actual -ne $_.sha256){throw ('Measured source changed: '+$_.path)}
    [pscustomobject]@{path=$_.path;sha256=$actual;unchanged=$true}
})
$legacyRoot=Join-Path $env:APPDATA 'Godot/app_userdata/Kronos'
$incident=Get-Content (Join-Path $repo 'phase0/legacy-save-incident.json') -Raw | ConvertFrom-Json
$legacy=@($incident.files | ForEach-Object {
    $actual=(Get-FileHash -LiteralPath (Join-Path $legacyRoot $_.name)).Hash
    if($actual -ne $_.sha256){throw ('Legacy save changed since Phase 0 incident: '+$_.name)}
    [pscustomobject]@{name=$_.name;sha256=$actual;unchanged_since_phase0_incident=$true}
})
$manifestPath=Join-Path $PSScriptRoot 'build-manifest.json'
$build=Get-Content $manifestPath -Raw | ConvertFrom-Json
foreach($file in $build.files){$file.bytes=(Get-Item -LiteralPath $file.file).Length;$file.sha256=(Get-FileHash -LiteralPath $file.file).Hash}
$hardware=Get-Content (Join-Path $run 'hardware.json') -Raw | ConvertFrom-Json
$benchmarkPack=$build.files | Where-Object {$_.preset -eq 'Windows Benchmark' -and $_.file.EndsWith('.pck')}
if($benchmarkPack.sha256 -ne $hardware.pack_sha256){throw 'Measured benchmark pack changed'}
$build | Add-Member -NotePropertyName hashes_verified_utc -NotePropertyValue ([DateTime]::UtcNow.ToString('o')) -Force
$build | ConvertTo-Json -Depth 8 | Set-Content $manifestPath
@{accepted=$true;run=$RunName;checked_utc=[DateTime]::UtcNow.ToString('o');source=$source;legacy_saves=$legacy;core_passed=$core.passed;integration_passed=$integration.passed} | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $PSScriptRoot 'acceptance.json')
$rows=@($summary.modes | ForEach-Object {'| '+$_.mode+' | '+$_.private_mib.mean+' / '+$_.private_mib.max+' | '+$_.private_working_set_mib.mean+' | '+$_.cpu_machine_pct+'% | '+$_.sample_span_sec+' |'})
$report=@"
# Phase 1: game-only foundation

Reference-machine release accepted on branch rebuild/game-only; timestamps are recorded in acceptance.json. Physical suspend/resume and alternate display/hardware sign-off remain open. Phase 2 art has not started. Open ../kronos-game/project.godot; the legacy project is historical and remains asset-stripped.

## Delivered

- Separate Godot 4.7.2 standard/GDScript project using Compatibility rendering, with no productivity, AI or legacy asset dependencies.
- Compact 480x240 and expanded 768x432 native windows, drag, pin, UI scale presets, native tray menu and explicit Hide/Quit controls.
- Inactive mode hides the window, releases presentation/cache, pauses the tree, disables physics and rendering, and throttles the host loop to 4 Hz. No world timers run while hidden; bounded elapsed time is reconciled on restore.
- Versioned game state, checked atomic save replacement, validated backup recovery, future-schema/corrupt-save protection, independent profile path and duplicate-writer lease.
- Data-only pet/room IDs and elapsed time, capped eight-hour catch-up, lazy content registry with eight-entry LRU. This is a foundation, not implemented pet gameplay. Count bounds do not replace Phase 2 byte budgets.
- Matching official Windows x86_64 debug/release export templates installed. Selected official HTTPS archive entries have CRC/size and SHA256 evidence; the whole archive digest was not verified.
- Repeatable core tests, release exports, hardware/process/GPU sampling, mode validation and acceptance scripts.

## Accepted release measurement

Five wall-clock minutes per mode, outside the editor/debugger, on Ryzen 5 5600 / 12 logical CPUs, 16 GB RAM, RTX 3050, Windows 11, 1920x1080 at 96 DPI. Private memory is committed MiB; CPU uses whole-machine capacity. Private resident memory is separate.

| Mode | Private mean / max MiB | Private resident mean MiB | CPU average | Sample span sec |
|---|---|---|---|---|
$($rows -join "`n")

All original RAM/CPU goals and provisional reference-machine GPU ceilings passed. Sampled startup/transition private peak: $($summary.sampled_private_peak_mib) MiB; total resident peak: $($summary.sampled_working_set_peak_mib) MiB. Sampling can miss shorter peaks.

Inactive mode drew zero additional frames and advanced no world state during the entire sample. Twenty hide/restore cycles kept node counts stable; native minimization entered inactive mode; native topmost/visibility were checked through Windows counters. Restoring reconciled elapsed time and resumed rendering. Core checks: $($core.passed) passed, $($core.failed) failed. Exported integration checks: $($integration.passed) passed, $($integration.failed) failed.

The instrumented release adds a verification node and CSV sampler; the player export excludes verification scripts. Engine static-memory telemetry is unavailable in release builds. Static visible views redraw only on changes, so main-loop FPS is not presented-frame cadence. This empty scene is a baseline, not a promise for finished art/gameplay. Phase 0 used a source/editor-capable runtime and different content, so its numbers are not an equivalent release comparison.

## Evidence and limitations

- [Mode/process summary]($RunName/summary.json), [integration checks]($RunName/integration-results.json), [hardware]($RunName/hardware.json), [core checks](core-test-results.json), [acceptance](acceptance.json), [build hashes](build-manifest.json), [template provenance](template-provenance.json).
- Player: ../release/game-only/Kronos.exe together with Kronos.pck. Sources/instructions: [game README](../kronos-game/README.md). No commit or push was made.
- Normal legacy save hashes are unchanged since the disclosed Phase 0 incident. All Phase 1 runtime tests used isolated profiles.
- Native player controls were visually inspected and exercised. Physical tray-menu selection was not inspected because Explorer's tray surface was unavailable; native-menu availability and its restore callback were tested while rendering was disabled.
- Real OS suspend/resume, another physical DPI/monitor configuration, and an 8-GB integrated-GPU PC remain hardware validation. Clock gaps, backwards time, repeated reconciliation and monitor bounds have automated coverage.
- Phase 2 must establish texture/atlas byte limits before adding all-new woodland/storybook art. Animation, rooms, costumes, food, interactions and physical gameplay remain later phases.
"@
$report | Set-Content (Join-Path $PSScriptRoot 'PHASE1_REPORT.md')
Write-Output 'Phase 1 accepted; report and hashes written.'
