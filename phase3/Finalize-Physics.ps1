param([ValidatePattern('^[a-z0-9-]+$')][string]$RunName='physics-release',[switch]$Confirmation)
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$run=Join-Path $PSScriptRoot $RunName
& (Join-Path $PSScriptRoot 'Summarize-Physics.ps1') -RunName $RunName | Out-Null
$status=Get-Content (Join-Path $run 'status.json') -Raw | ConvertFrom-Json
$summary=Get-Content (Join-Path $run 'summary.json') -Raw | ConvertFrom-Json
$integration=Get-Content (Join-Path $run 'integration-results.json') -Raw | ConvertFrom-Json
if(-not $status.completed -or $status.exit_code -ne 0 -or $integration.failed -ne 0 -or $integration.capture_only -or $integration.sample_seconds -lt $(if($Confirmation){30}else{300})){throw 'Release run incomplete/failed'}
$testNames=@('core-test-results.json','shiba-tests.json','gallery-tests.json','physics-15.json','physics-30.json','physics-60.json','room-soak.json','room-input-tests.json')
$tests=@(foreach($name in $testNames){
    $result=Get-Content (Join-Path $PSScriptRoot $name) -Raw | ConvertFrom-Json
    if($result.failed -ne 0 -or $result.passed -le 0){throw ('Failed/empty test suite: '+$name)}
    [pscustomobject]@{file=$name;passed=$result.passed;failed=$result.failed}
})
if($summary.modes.Count -ne 3 -or -not $summary.native_topmost_verified){throw 'Missing mode/topmost evidence'}
foreach($mode in $summary.modes){
    if($mode.sample_span_sec -lt $(if($Confirmation){25}else{290}) -or -not $mode.state_pass -or -not $mode.native_visibility_pass -or -not $mode.memory_goal_pass -or -not $mode.memory_ceiling_pass -or -not $mode.cpu_pass -or -not $mode.gpu_pass){throw ('Mode budget/state failed: '+$mode.mode)}
    if($mode.mode -eq 'inactive_tray'){
        if($mode.frames_drawn_delta -ne 0 -or $mode.world_seconds_delta -ne 0 -or $mode.cached_pages.max -ne 0 -or $mode.engine_texture_mib.max -gt 1){throw 'Inactive world/resources remained'}
    }elseif($mode.engine_texture_mib.max -gt 16 -or $mode.frames_drawn_delta -lt 100){throw 'Active texture/drawing gate failed'}
}
$physics=@(Import-Csv (Join-Path $run 'physics-samples.csv'))
$invalid=@($physics | Where-Object {
    if($_.physics_hz -ne '60'){return $true}
    if($_.mode -eq 'inactive_tray'){return $_.room_live -ne 'false'}
    if($_.mode -in @('compact_visible','expanded_visible')){return $_.room_live -ne 'true' -or [double]$_.x -lt 16.5 -or [double]$_.x -gt 463.5 -or [double]$_.y -lt 65.5 -or [double]$_.y -gt 170.5 -or [double]$_.ball_speed -gt 301}
    return $false
})
if($invalid.Count){throw 'Physics telemetry invariant failed'}
$engine=@(Import-Csv (Join-Path $run 'engine-samples.csv'))
$expanded=@($engine | Where-Object mode -EQ expanded_visible)
if(-not $Confirmation -and (-not @($expanded | Where-Object {[double]$_.fps -ge 55}).Count -or -not @($expanded | Where-Object {[double]$_.fps -le 18}).Count)){throw 'Actual low/high render cadence not observed'}
$source=@(Import-Csv (Join-Path $PSScriptRoot 'game-source-manifest.csv') | ForEach-Object {
    $hash=(Get-FileHash -LiteralPath (Join-Path (Join-Path $repo 'kronos-game') $_.path)).Hash
    if($hash -ne $_.sha256){throw ('Measured production source changed: '+$_.path)}
    [pscustomobject]@{path=$_.path;sha256=$hash;unchanged=$true}
})
$build=Get-Content (Join-Path $PSScriptRoot 'build-manifest.json') -Raw | ConvertFrom-Json
foreach($file in $build.files){if((Get-FileHash -LiteralPath $file.file).Hash -ne $file.sha256){throw ('Artifact changed: '+$file.file)}}
$hardware=Get-Content (Join-Path $run 'hardware.json') -Raw | ConvertFrom-Json
$pack=$build.files | Where-Object {$_.preset -eq 'Windows Benchmark' -and $_.file.EndsWith('.pck')}
if($pack.sha256 -ne $hardware.pack_sha256){throw 'Measured pack mismatch'}
$legacyRoot=Join-Path $env:APPDATA 'Godot/app_userdata/Kronos'
$incident=Get-Content (Join-Path $repo 'phase0/legacy-save-incident.json') -Raw | ConvertFrom-Json
$legacy=@($incident.files | ForEach-Object {
    $hash=(Get-FileHash -LiteralPath (Join-Path $legacyRoot $_.name)).Hash
    if($hash -ne $_.sha256){throw ('Legacy save changed: '+$_.name)}
    [pscustomobject]@{name=$_.name;unchanged_since_phase0_incident=$true;sha256=$hash}
})
$soak=Get-Content (Join-Path $PSScriptRoot 'room-soak.json') -Raw | ConvertFrom-Json
$phase2=Get-Content (Join-Path $repo 'phase2/shiba-release/summary.json') -Raw | ConvertFrom-Json
$rows=@($summary.modes | ForEach-Object {
    $old=$phase2.modes | Where-Object mode -EQ $_.mode
    '| '+$_.mode+' | '+$_.private_mib.mean+' / '+$_.private_mib.max+' | '+$_.private_working_set_mib.mean+' | '+$_.cpu_machine_pct+'% | '+$_.engine_texture_mib.max+' | '+[math]::Round($_.private_mib.mean-$old.private_mib.mean,2)+' |'
})
$testTotal=($tests | Measure-Object passed -Sum).Sum
@{accepted=$true;run=$RunName;ui_confirmation=[bool]$Confirmation;checked_utc=[DateTime]::UtcNow.ToString('o');source=$source;tests=$tests;test_checks_passed=$testTotal;release_checks_passed=$integration.passed;legacy_saves=$legacy;physics_hz=60;visible_engine_texture_limit_mib=16;physical_hardware_followup='Real suspend/resume, alternate physical DPI/monitors and integrated-GPU validation remain open.'} | ConvertTo-Json -Depth 9 | Set-Content (Join-Path $PSScriptRoot 'acceptance.json')
$measurementDescription=if($Confirmation){'Final controls confirmation: 30 seconds per mode after improving button contrast, consuming game keys before header-button defaults, and updating editor export destinations. Movement/collision physics, animation and atlas images are unchanged. The five-minute reference and actual 15/30/60 render stress remain archived in TIMED_BASELINE_REPORT.md and physics-release/. These shorter samples are confirmation, not another five-minute benchmark.'}else{'Five wall-clock minutes per mode. Expanded mode cycles actual 15/30/60 FPS caps while physics remains at 60 Hz.'}
$report=@"
# Phase 3 — movement and physics foundation

Reference release accepted on rebuild/game-only; timestamps and exact source/artifact hashes are in acceptance.json. Phase 4 room interactions/feeding have not started.

## Delivered

A simple collision test room with solid walls/floor/ceiling, two steps, an elevated ledge, six reachable perches, the storybook Shiba, a draggable ball and a movable crate. New code lives under kronos-game/room. No new texture or audio assets were added.

Shiba movement uses a 60-Hz CharacterBody2D controller with acceleration/braking, floor snap, anticipation, buffered/coyote jumps and gravity-driven jump/fall/landing. Real movement drives walk pose phase by distance; physics interpolation smooths body transforms without adding the gallery's artificial jump lift. Perch selection uses authored directed paths and takeoff positions, with obstacle-triggered jumping when a toy blocks a launch point.

Ball and crate are rigid bodies with shape CCD, damping, automatic sleeping, swept dragging and bounded throw/flight speeds. The Shiba can nudge toys. Window title dragging and room gestures have separate ownership. Focus loss, pointer exit and hidden-mode entry clear held controls/drag state. Visible room positions survive hide/restore in session, with velocities reset safely; positions reset on app restart and no save schema migration is introduced.

The fixed 480×180 simulation has an isolated World2D and scales into either desktop window. Hidden mode frees the complete room, physics space, textures and render target; no offscreen physical world continues running.

## Verification

$testTotal core/art/gallery/physics/input/soak checks passed, plus $($integration.passed) exported lifecycle checks. The physics suite passes at 15/30/60 simulated render cadences with identical measured walking distance and jump peak. It covers wall/corner and underside collisions, the full authored perch circuit, 30 ball drops, swept dragging, throw bounds, sleeping, crate nudging and pause.

The final ten-simulated-minute roaming soak visited all six perches with both toys present, no node growth and $($soak.recoveries) route recoveries. Maximum initial-impact floor penetration was $($soak.max_floor_penetration) world pixels (below the explicit 3.5-pixel transient solver check); settled drops remain above the floor. Continuous collision detection prevents tunneling, not every sub-step contact overlap.

Input tests cover compact/expanded coordinate mapping, separate physics spaces, opposing keys, focus release, out-of-play-area drag cancellation, window-level release and safe airborne restoration. Window-local synthetic InputEvent objects exercise handlers; physical desktop input was not automated after the earlier Escape stop. Compact/expanded captures come from the exported game's own renderer.

## Exported performance

$measurementDescription All runs are outside editor/debugger on Ryzen 5600 / twelve logical CPUs, 16 GB, RTX 3050, Windows 11. CPU uses whole-machine capacity. Private means committed MiB; private resident memory is separate.

| Mode | Private mean / max MiB | Private resident mean MiB | CPU average | Engine textures max MiB | Private mean Δ vs Phase 2 reference |
|---|---|---|---|---|---|---|
$($rows -join "`n")

Original RAM/CPU goals and reference GPU limits passed. Visible engine texture allocation stayed under the 16-MiB reference ceiling; pet atlas payload remains 9.33 MiB. Sampled startup/transition private peak: $($summary.sampled_private_peak_mib) MiB; resident peak: $($summary.sampled_working_set_peak_mib) MiB. Sampling can miss shorter peaks. Deltas include runtime/workload/allocator changes and are not a per-object allocation cost.

Twenty hide/restore cycles kept room node counts bounded. The entire hidden sample drew no frames, advanced no world time, retained no content cache and had no live physics room. Native tray restoration recreated the room. Engine/driver allocators may retain committed memory after resource release; do not infer zero RAM from zero cached pages.

## Open and continue

Run ../release/game-only-phase3/Kronos.exe with Kronos.pck beside it. [Controls and build instructions](README.md). Hold Left/Right or A/D/arrows to walk; Jump/Space/W/Up to jump; Roam/T to explore; drag ball/crate; Reset/R to reset. Small green perch markers request routes.

This is a graybox movement foundation. No decorative room art, real bed/bowl/food interactions or inventory effects were added. Distance-driven sprite cadence is not per-paw IK; final gait/contact polish remains a refinement. Real OS suspend/resume, alternate physical DPI/monitors and low-end integrated graphics remain hardware follow-up. Earlier phase releases are preserved, normal legacy save hashes are unchanged since the Phase 0 incident, and all runtime tests use isolated profiles. No commit, push or release publication was made.

Evidence: [summary]($RunName/summary.json), [release checks]($RunName/integration-results.json), [physics CSV]($RunName/physics-samples.csv), [hardware]($RunName/hardware.json), [soak](room-soak.json), [input checks](room-input-tests.json), [15 FPS](physics-15.json), [30 FPS](physics-30.json), [60 FPS](physics-60.json), [hashes](build-manifest.json), [acceptance](acceptance.json), [compact capture]($RunName/compact.png), [expanded capture]($RunName/expanded.png).
"@
$report | Set-Content (Join-Path $PSScriptRoot 'PHASE3_REPORT.md')
Write-Output 'Phase 3 reference release accepted; report written.'
