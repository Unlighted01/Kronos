param([ValidatePattern('^[a-z0-9-]+$')][string]$RunName='shiba-release',[switch]$Confirmation)
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$run=Join-Path $PSScriptRoot $RunName
& (Join-Path $PSScriptRoot 'Summarize-Shiba.ps1') -RunName $RunName | Out-Null
$status=Get-Content (Join-Path $run 'status.json') -Raw | ConvertFrom-Json
$summary=Get-Content (Join-Path $run 'summary.json') -Raw | ConvertFrom-Json
$integration=Get-Content (Join-Path $run 'integration-results.json') -Raw | ConvertFrom-Json
$core=Get-Content (Join-Path $PSScriptRoot 'core-test-results.json') -Raw | ConvertFrom-Json
$animation=Get-Content (Join-Path $PSScriptRoot 'shiba-tests.json') -Raw | ConvertFrom-Json
$gallery=Get-Content (Join-Path $PSScriptRoot 'gallery-tests.json') -Raw | ConvertFrom-Json
$package=Get-Content (Join-Path $PSScriptRoot 'package-checks.json') -Raw | ConvertFrom-Json
$galleryBuild=Get-Content (Join-Path $PSScriptRoot 'gallery-build-manifest.json') -Raw | ConvertFrom-Json
if(-not $package.player_contains_manifest -or $package.player_contains_verification -or -not $package.gallery_smoke){throw 'Player/gallery package check failed'}
foreach($file in $galleryBuild.files){if((Get-FileHash -LiteralPath $file.file).Hash -ne $file.sha256){throw ('Gallery artifact changed: '+$file.file)}}
if(-not $status.completed -or $status.exit_code -ne 0 -or $integration.failed -ne 0 -or $core.failed -ne 0 -or $animation.failed -ne 0 -or $gallery.failed -ne 0){throw 'Incomplete/failed run or tests'}
if($animation.rgba8_total_bytes -gt 10MB){throw 'Pet atlas byte budget exceeded'}
if($summary.modes.Count -ne 4 -or -not $summary.native_topmost_verified){throw 'Missing mode/topmost evidence'}
foreach($mode in $summary.modes){
    $minimum=if($mode.mode -eq 'motion_only'){if($Confirmation){10}else{55}}else{if($Confirmation){25}else{290}}
    if($mode.sample_span_sec -lt $minimum -or -not $mode.state_pass -or -not $mode.native_visibility_pass -or -not $mode.memory_goal_pass -or -not $mode.memory_ceiling_pass -or -not $mode.cpu_pass -or -not $mode.gpu_pass){throw ('Gate failed: '+$mode.mode)}
    if($mode.mode -eq 'inactive_tray'){
        if($mode.frames_drawn_delta -ne 0 -or $mode.world_seconds_delta -ne 0 -or $mode.cached_pages.max -ne 0 -or $mode.engine_texture_mib.max -gt 1){throw 'Inactive resources/work remained'}
    }elseif($mode.engine_texture_mib.max -gt 16 -or $mode.frames_drawn_delta -lt 10){throw 'Visible texture/animation gate failed'}
}
$source=@(Import-Csv (Join-Path $PSScriptRoot 'game-source-manifest.csv') | ForEach-Object {
    $actual=(Get-FileHash -LiteralPath (Join-Path (Join-Path $repo 'kronos-game') $_.path)).Hash
    if($actual -ne $_.sha256){throw ('Measured production source changed: '+$_.path)}
    [pscustomobject]@{path=$_.path;sha256=$actual;unchanged=$true}
})
$build=Get-Content (Join-Path $PSScriptRoot 'build-manifest.json') -Raw | ConvertFrom-Json
foreach($file in $build.files){if((Get-FileHash -LiteralPath $file.file).Hash -ne $file.sha256){throw ('Artifact changed: '+$file.file)}}
$hardware=Get-Content (Join-Path $run 'hardware.json') -Raw | ConvertFrom-Json
$benchmarkPack=$build.files | Where-Object {$_.preset -eq 'Windows Benchmark' -and $_.file.EndsWith('.pck')}
if($benchmarkPack.sha256 -ne $hardware.pack_sha256){throw 'Measured pack mismatch'}
$incident=Get-Content (Join-Path $repo 'phase0/legacy-save-incident.json') -Raw | ConvertFrom-Json
$legacy=@($incident.files | ForEach-Object {
    $hash=(Get-FileHash -LiteralPath (Join-Path (Join-Path $env:APPDATA 'Godot/app_userdata/Kronos') $_.name)).Hash
    if($hash -ne $_.sha256){throw ('Legacy save changed: '+$_.name)}
    [pscustomobject]@{name=$_.name;sha256=$hash;unchanged_since_phase0_incident=$true}
})
$previous=Get-Content (Join-Path $repo 'phase1/release-verified/summary.json') -Raw | ConvertFrom-Json
$rows=@($summary.modes | ForEach-Object {
    $old=$previous.modes | Where-Object mode -eq $_.mode
    $delta=if($old){[math]::Round($_.private_mib.mean-$old.private_mib.mean,2)}else{'—'}
    '| '+$_.mode+' | '+$_.private_mib.mean+' / '+$_.private_mib.max+' | '+$_.private_working_set_mib.mean+' | '+$_.cpu_machine_pct+'% | '+$_.engine_texture_mib.max+' | '+$delta+' |'
})
@{accepted_reference_release=$true;alignment_confirmation=[bool]$Confirmation;timed_reference_run='shiba-release';checked_utc=[DateTime]::UtcNow.ToString('o');run=$RunName;source=$source;legacy_saves=$legacy;core_passed=$core.passed;animation_passed=$animation.passed;gallery_passed=$gallery.passed;release_passed=$integration.passed;atlas_base_bytes=$animation.rgba8_total_bytes;physical_hardware_followup='Real suspend/resume, alternate DPI/monitor and integrated-GPU validation remain open.'} | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $PSScriptRoot 'acceptance.json')
$measurementDescription=if($Confirmation){'Final alignment confirmation: 15 seconds motion-only and 30 seconds per full-art mode. The earlier five-minute-per-mode reference remains archived in TIMED_BASELINE_REPORT.md: compact 134.6 MiB, expanded 134.3 MiB, hidden 125.4 MiB. Subsequent changes only extend two clipped muzzle regions and one edge border in frames.json; atlas PNG/import settings and runtime actor code are unchanged. Both builds pass their budgets; do not describe the shorter confirmation as another five-minute measurement.'}else{'Motion-only stage is 60 seconds; full-art compact, stress-animated expanded and hidden stages are five wall-clock minutes each.'}
$inactiveDescription=if($Confirmation){'final 30-second hidden confirmation'}else{'five-minute hidden sample'}
$report=@"
# Phase 2 — Shiba art and animation foundation

Reference release verified on rebuild/game-only. Timestamps and frozen source hashes are in acceptance.json. Phase 3 movement/physics has not started.

## Built

One lively, cheeky russet-and-cream Shiba in the miniature woodland storybook style. Three original transparent raster masters, 37 explicitly mapped poses, and 16 shared animation clips cover idle/breath/blink, walking, turning, sitting, sleep/wake, anticipation/jump/fall/land, pet reaction, eating/chewing and happy/play-bow reactions. No legacy media is reused.

The actor advances on timed pose changes, with no per-frame script callback. Per-pose head/face/neck/body sockets mirror with the character and preview jump offsets. Attachment layers and geometric costume/bite probes establish the future integration contract. Bite/swallow/footstep and reaction cues carry action tokens; cancellation prevents pending cues from the old action. Cues do not consume inventory.

The separate gallery has native-size, 2×, mirrored and true silhouette views, clip selection, slow playback, pause/step, loop, overlays and cancel-to-idle. Native rendering was inspected; 11 headless control checks cover behavior. Desktop automation was stopped with physical Escape and no further desktop input was attempted. The contact sheet was rendered through an offscreen viewport.

## Memory and CPU

Imported atlas payload: **9.33 MiB base RGBA8**, across two 1024×1024 pages and one 1024×341 page; lossless alpha, linear filtering, no mipmaps. The 10-MiB atlas payload and 16-MiB visible engine-texture ceilings passed. Runtime pages are requested lazily and the presentation/cache is released when hidden.

Measured outside the editor/debugger on Ryzen 5600 / 12 logical CPUs, 16 GB, RTX 3050, Windows 11. $measurementDescription CPU is whole-machine capacity. Private means committed MiB; resident is separate.

| Stage | Private mean / max MiB | Private resident mean MiB | CPU average | Engine textures max MiB | Private mean Δ vs Phase 1 |
|---|---|---|---|---|---|
$($rows -join "`n")

All original private-memory/CPU goals and reference-machine GPU limits passed. Sampled startup/transition private peak: $($summary.sampled_private_peak_mib) MiB. Resident peak: $($summary.sampled_working_set_peak_mib) MiB. Shorter peaks may be missed. The stage deltas include changes in shell, code, warmed allocators and workload; they are not a per-atlas RAM cost. Desktop apps continued to run; brief separate gallery/offscreen checks are documented in README.md.

Twenty hide/restore cycles kept actor node counts bounded. The $inactiveDescription drew no frames, advanced no world state, and retained zero cached pages; restoring from the native tray callback recreated the Shiba and reconciled elapsed time. Core checks: $($core.passed) passed. Animation/asset checks: $($animation.passed) passed. Gallery checks: $($gallery.passed) passed. Exported release checks: $($integration.passed) passed. No failed checks.

Resource release is not a promise to return every allocator page to Windows: private committed memory may remain above the art-free baseline even after texture/cache counters fall. Animation tokens are scoped to an actor lifetime; future inventory transactions require their own durable identity.

## Boundaries and next phase

The player uses an authored showcase sequence and a click reaction, not the future autonomous pet brain. Movement, collision physics, rooms, real food transactions and costume art are not implemented. Ground-aligned poses and preview contact points are ready; physical foot locking must be validated against authoritative movement in Phase 3. Do not claim a no-slide moving walk from this stationary art gallery.

The artwork is AI-generated flattened raster source, not layered animation masters. [Exact prompts/provenance](art-provenance.json), [art direction](ART_DIRECTION.md), [source hashes](art-source-manifest.csv) and [contact sheet](shiba-contact-sheet.png) are retained. Real OS sleep/resume, alternate physical DPI/monitors and 8-GB integrated-GPU validation remain hardware follow-up. Normal legacy save hashes are unchanged since the disclosed Phase 0 incident; all Phase 2 player tests used isolated profiles.

## Open and verify

Player: ../release/game-only-phase2/Kronos.exe with Kronos.pck beside it. The Phase 1 player remains at ../release/game-only. Gallery: ../release/shiba-gallery/KronosGallery.exe with KronosGallery.pck beside it, or run pet/gallery.tscn in Godot 4.7.2. [Build/run instructions](README.md).

Evidence: [summary]($RunName/summary.json), [release checks]($RunName/integration-results.json), [hardware]($RunName/hardware.json), [core checks](core-test-results.json), [animation checks](shiba-tests.json), [gallery checks](gallery-tests.json), [gallery export smoke](gallery-release-smoke.json), [build hashes](build-manifest.json), [gallery hashes](gallery-build-manifest.json), [acceptance](acceptance.json). No commit or push was made.
"@
$report | Set-Content (Join-Path $PSScriptRoot 'PHASE2_REPORT.md')
Write-Output 'Phase 2 reference release accepted; report written.'
