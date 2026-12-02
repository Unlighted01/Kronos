param([ValidatePattern('^[a-z0-9-]+$')][string]$RunName='room-release-final')
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$run=Join-Path $PSScriptRoot $RunName
& (Join-Path $PSScriptRoot 'Summarize-Rooms.ps1') -RunName $RunName | Out-Null
$status=Get-Content (Join-Path $run 'status.json') -Raw | ConvertFrom-Json
$integration=Get-Content (Join-Path $run 'integration-results.json') -Raw | ConvertFrom-Json
$summary=Get-Content (Join-Path $run 'summary.json') -Raw | ConvertFrom-Json
if(-not $status.completed -or $status.exit_code -ne 0 -or $integration.failed -ne 0 -or $integration.stage -ne 'benchmark'){throw 'Room benchmark incomplete or failed'}
if($summary.modes.Count -ne 6){throw 'Missing room stages'}
foreach($mode in $summary.modes){
    if($mode.sample_span_sec -lt 55 -or -not $mode.state_pass -or -not $mode.memory_goal_pass -or -not $mode.memory_ceiling_pass -or -not $mode.cpu_pass -or -not $mode.gpu_pass){throw ('Budget/state failed: '+$mode.mode)}
    if($mode.mode -eq 'inactive_tray'){
        if($mode.frames_delta -ne 0 -or $mode.world_seconds_delta -ne 0 -or $mode.texture_mib.max -gt 1 -or $mode.cached_pages.max -ne 0){throw 'Inactive resources/ticks remained'}
    }elseif($mode.texture_mib.max -gt 16 -or $mode.nodes.max -ne $mode.nodes.min){throw ('Texture/node gate failed: '+$mode.mode)}
}
$testNames=@('core-test-results','shiba-tests','gallery-tests','physics-15','physics-30','physics-60','room-soak','room-input-tests','ledger-tests','care-flow-15','care-flow-30','care-flow-60','care-reach-15','care-reach-30','care-reach-60','costume-tests','exploration-tests')
$tests=@(foreach($name in $testNames){
    $result=Get-Content (Join-Path $PSScriptRoot ($name+'.json')) -Raw | ConvertFrom-Json
    if($result.failed -ne 0 -or $result.passed -le 0){throw ('Test failed: '+$name)}
    [pscustomobject]@{suite=$name;passed=$result.passed;failed=$result.failed}
})
$build=Get-Content (Join-Path $PSScriptRoot 'build-manifest.json') -Raw | ConvertFrom-Json
foreach($file in $build.files){if((Get-FileHash -LiteralPath $file.file).Hash -ne $file.sha256){throw ('Artifact changed '+$file.file)}}
$pack=$build.files | Where-Object {$_.preset -eq 'Windows Benchmark' -and $_.file.EndsWith('.pck')}
$stages=@($RunName,'room-capture-final','room-save-final','room-restore-final','room-offline-save-final','room-offline-restore-final')
foreach($stageName in $stages){
    $stageDir=Join-Path $PSScriptRoot $stageName
    $hardware=Get-Content (Join-Path $stageDir 'hardware.json') -Raw | ConvertFrom-Json
    $result=Get-Content (Join-Path $stageDir 'integration-results.json') -Raw | ConvertFrom-Json
    if($result.failed -ne 0 -or $hardware.pack_sha256 -ne $pack.sha256){throw ('Stage mismatch/failure '+$stageName)}
    if(Select-String -LiteralPath (Join-Path $stageDir 'runtime.log') -Pattern '^ERROR:|^SCRIPT ERROR:' -Quiet){throw ('Runtime errors '+$stageName)}
}
$source=@(Import-Csv (Join-Path $PSScriptRoot 'game-source-manifest.csv') | ForEach-Object {
    $actual=(Get-FileHash -LiteralPath (Join-Path (Join-Path $repo 'kronos-game') $_.path)).Hash
    if($actual -ne $_.sha256){throw ('Production source changed '+$_.path)}
    [pscustomobject]@{path=$_.path;sha256=$actual}
})
$legacyRoot=Join-Path $env:APPDATA 'Godot/app_userdata/Kronos'
$incident=Get-Content (Join-Path $repo 'phase0/legacy-save-incident.json') -Raw | ConvertFrom-Json
$legacy=@($incident.files | ForEach-Object {
    if((Get-FileHash -LiteralPath (Join-Path $legacyRoot $_.name)).Hash -ne $_.sha256){throw ('Legacy save changed '+$_.name)}
    [pscustomobject]@{file=$_.name;unchanged=$true}
})
& (Join-Path $PSScriptRoot 'Check-Package.ps1') | Out-Null
$transitions=@(Import-Csv (Join-Path $run 'transition-samples.csv'))
if($transitions.Count -ne 100){throw 'Expected 100 exported transitions'}
foreach($row in $transitions){if([int]$row.pets -ne 1 -or [int]$row.viewports -ne 1 -or [int]$row.cache -ne 8 -or $row.old_art_cached -ne 'false'){throw 'Transition resource lifetime failed'}}
$plateau=@(foreach($pair in @(@('home_visible','settled_home'),@('garden_visible','settled_garden'))){
    $before=$summary.modes | Where-Object mode -EQ $pair[0]
    $after=$summary.modes | Where-Object mode -EQ $pair[1]
    $drift=[math]::Round($after.private_mib.mean-$before.private_mib.mean,4)
    if($drift -gt 8 -or $before.nodes.max -ne $after.nodes.max -or $before.resources.max -ne $after.resources.max){throw ('Room plateau failed '+$pair[0])}
    [pscustomobject]@{room=$pair[0];before_private_mib=$before.private_mib.mean;after_private_mib=$after.private_mib.mean;delta_mib=$drift;nodes=$after.nodes.max;resources=$after.resources.max}
})
$transitionRooms=@($transitions | Group-Object room | ForEach-Object {
    if(@($_.Group.nodes | Select-Object -Unique).Count -ne 1 -or @($_.Group.resources | Select-Object -Unique).Count -ne 1){throw ('Transition object growth '+$_.Name)}
    [pscustomobject]@{room=$_.Name;transitions=$_.Count;nodes=$_.Group[0].nodes;resources=$_.Group[0].resources}
})
# A stable final minute complements the same-room pre/post comparison.
$engineRows=@(Import-Csv (Join-Path $run 'engine-samples.csv'))
$osRows=@(Import-Csv (Join-Path $run 'process-samples.csv'))
$late=@(foreach($mode in @('settled_home','settled_garden')){
    $rows=@($engineRows | Where-Object mode -EQ $mode)
    $start=[double]$rows[0].ticks_ms/1000+2;$end=[double]$rows[-1].ticks_ms/1000-2
    $os=@($osRows | Where-Object {[double]$_.elapsed_sec -ge $start -and [double]$_.elapsed_sec -le $end})
    $n=[math]::Min(15,[math]::Floor($os.Count/2))
    $a=($os[0..($n-1)].private_bytes | ForEach-Object {[double]$_} | Measure-Object -Average).Average/1MB
    $b=($os[($os.Count-$n)..($os.Count-1)].private_bytes | ForEach-Object {[double]$_} | Measure-Object -Average).Average/1MB
    if($b-$a -gt 2){throw ('Sustained late heap increase '+$mode)}
    [pscustomobject]@{mode=$mode;first_15_mean_mib=$a;last_15_mean_mib=$b;delta_mib=$b-$a}
})
@{accepted=$true;checked_utc=[DateTime]::UtcNow.ToString('o');run=$RunName;tests=$tests;checks_passed=($tests | Measure-Object passed -Sum).Sum;release_checks=$integration.passed;transitions=100;plateau=$plateau;transition_counts=$transitionRooms;late_plateau=$late;compact_logical_size=@(320,144);menu_logical_size=@(420,320);active_cache=8;hidden_cache=0;legacy=$legacy;source=$source;scope='60 sec per stage; two rooms with full outfit; 100 allocation transitions plus separate actual walking routes. Clock-gap fixture is not physical OS suspend. Physical sleep/display/8GB iGPU checks remain open.'} | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $PSScriptRoot 'acceptance.json')
Write-Output 'Phase 6 reference accepted.'
$rows=@($summary.modes | ForEach-Object {'| '+$_.mode+' | '+$_.private_mib.mean+' / '+$_.private_mib.max+' | '+$_.cpu_machine_pct+'% | '+$_.texture_mib.max+' | '+$_.cached_pages.max+' |'})
$drifts=@($plateau | ForEach-Object {'| '+$_.room+' | '+$_.before_private_mib+' | '+$_.after_private_mib+' | '+$_.delta_mib+' | '+$_.nodes+' / '+$_.resources+' |'})
$report=@"
# Phase 6 — connected woodland rooms

Reference verified on 2026-12-02 with official Godot 4.7.2 Windows x86_64 release. The player stays 320×144, transparent, at 100% scale. Menu/F1 expands to 420×320; existing window position and accessibility scale persist. Earlier phase players are preserved; no commit, push or publication was made.

Home connects to Moss Garden through painted branch arches. The pet walks to an authored exit before crossing; the location label and arch outline announce intent. Click the doorway, choose a destination in the menu or use the compact Home call. Autonomous visits have a 60-second cooldown; cancellation delays another attempt for 15 seconds. Garden hunger/tiredness can request a homeward journey for care. Tests traverse both routes and return from the garden's raised perch.

Moss Garden mirrors the support/route layout and adds fern clusters and its own cloth ball. Home retains its bed, bowl and ball. Per-room ball IDs/positions, discovery, pet location, pending journey and cooldown persist. These are two transparent room foundations; full environmental dressing, plant interactions, ambience and progression remain Phase 7.

Only one room, isolated World2D, SubViewport and Shiba are live. The old viewport is freed across two process frames before replacement. Shared pet/care/costume pages stay cached; old room art is explicitly evicted. The active cache is eight pages with all three pet pages and the full outfit warm; hidden cache is zero. Imported home art is 256×128 / 0.125 MiB RGBA8; garden 512×256 / 0.5 MiB, no mipmaps. Both use the same clean generated branch/fern source with a warm home tint, imported separately to verify room-local eviction. [Built-in generation prompts, rejected revisions and saved assets](art-provenance.json). Shared base payload remains 6.8125 MiB; current-room payload totals 6.9375/7.3125 MiB. Driver/render target allocations are measured separately below.

Travel cancels feeding callbacks, releases held toys and cancels costume previews before departure; partial food and saved equipment survive. Journey IDs prevent stale/double completion, and checked persistence must succeed before state changes. Schema 4 migrates game-only schemas 1/2/3. Future/corrupt profiles stay protected, and existing single-writer/backup behavior remains. Real exported process restart restored garden discovery, one pet, full costume and a partial meal. All tests use isolated profiles; legacy save hashes are unchanged since the Phase 0 incident.

Inactive mode releases presentation, physics world, render target and content cache; physics/rendering stop. A pending trip becomes a single scheduled outcome after 12 seconds, reconciled on return at a safe doorway. Brief hiding resumes the approach. No unseen physics, food consumption or rewards run. Exported hidden checks prove frozen frames/world/care clock and exactly one arrival on restore. The offline process-restart fixture subtracts 30 seconds from its isolated timestamp; this is not a physical OS suspend test.

## Verification

$(($tests | Measure-Object passed -Sum).Sum) automated checks passed, including 37 exploration checks, prior physics at 15/30/60 FPS, care/input/save regressions and costume fitting. Exploration covers failed writes, duplicate/stale journey tokens, feeding interruption, held-ball release, preview cancellation, per-room identity validation, real route traversal, schema migration and 100 scene swaps. Separate exported capture checks verify real alpha, small size, menu fit and autonomous doorway use; framebuffer images were visually reviewed.

$($integration.passed) resource-run checks passed. Each of 100 exported transitions has one pet/viewport, eight cached pages, no outgoing cached art and constant node/resource counts within each room. The stress fixture places the pet at its exit to isolate repeated allocation; the separate navigation checks walk the actual route. One final hide/restore avoids the earlier Phase 4 repeated native-window visibility stress. Production packaging excludes all verification scripts and includes the room manifest. Frozen production source and both exported artifacts are hash checked.

## Reference performance

Ryzen 5600 / 12 logical processors, 16 GB RAM, RTX 3050, Windows 11, outside editor/debugger. Each stage has a 10-second warmup and 60-second wall-clock sample; 2-second OS boundary margins are excluded. Menu/font, shared pet pages and 100 room swaps are warmed first, full outfit throughout. A separate 100-swap batch is then measured. Capture/readback runs separately. CPU is whole-machine capacity; private committed memory differs from resident working set. These are phase-specific samples, not a new 30-minute soak or a comparison with unmeasured TBH memory. The initial cold allocation run exceeded the 8-MiB pre/post drift gate despite stable object counts; its evidence is retained in room-release-verified with cold-run-review.json. The accepted repeat uses explicit room-allocation warmup with one subsequent room-neutral activity-label correction. The intermediate warmed run was intentionally stopped for that correction (warm-run-review.json).

| Mode | Private mean / max MiB | CPU mean | Engine texture max MiB | Cache pages |
|---|---|---|---|---|
$($rows -join "`n")

| Same room before / after 100 transitions | Before mean MiB | After mean MiB | Delta MiB | Nodes / resources after |
|---|---|---|---|---|
$($drifts -join "`n")

Neither same-room mean increases beyond the 8-MiB growth gate (a decrease is allowed); final-minute first/last 15-sample means remain within the 2-MiB sustained-growth gate. Node/resource counts plateau with no duplicate room objects. Allocator/workload noise is not an exact per-room cost. Original private-memory mean goals (150 compact/hidden, 250 menu), process ceilings, CPU/GPU limits and 16-MiB visible texture ceiling pass. Hidden retains less than 1 MiB engine textures, zero cache pages and zero rendered/world/care ticks. OS/driver allocators may retain process memory after resource release. Sampled whole-run private peak: $($summary.sampled_private_peak_mib) MiB; shorter peaks can be missed.

Physical OS suspend/resume, alternate physical DPI/monitors and an 8-GB integrated-GPU machine remain open hardware checks. Desktop input was not injected. Native transparency and exported frame alpha were checked on this Windows reference.

Run ../release/game-only-phase6/Kronos.exe with its pack beside it. [Controls and repeatable checks](README.md) · [summary]($RunName/summary.json) · [release checks]($RunName/integration-results.json) · [transition counts]($RunName/transition-samples.csv) · [compact garden](room-capture-final/garden-compact.png) · [menu](room-capture-final/garden-menu.png) · [restart](room-restore-final/integration-results.json) · [offline restart](room-offline-restore-final/integration-results.json) · [acceptance](acceptance.json) · [hashes](build-manifest.json) · [package](package-checks.json).
"@
$report | Set-Content (Join-Path $PSScriptRoot 'PHASE6_REPORT.md')
