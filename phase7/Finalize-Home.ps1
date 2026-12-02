param([ValidatePattern('^[a-z0-9-]+$')][string]$RunName='home-release-final')
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$run=Join-Path $PSScriptRoot $RunName
& (Join-Path $PSScriptRoot 'Summarize-Home.ps1') -RunName $RunName | Out-Null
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
$testNames=@('core-test-results','shiba-tests','gallery-tests','physics-15','physics-30','physics-60','room-soak','room-input-tests','ledger-tests','care-flow-15','care-flow-30','care-flow-60','care-reach-15','care-reach-30','care-reach-60','costume-tests','exploration-tests','woodland-tests')
$tests=@(foreach($name in $testNames){
    $result=Get-Content (Join-Path $PSScriptRoot ($name+'.json')) -Raw | ConvertFrom-Json
    if($result.failed -ne 0 -or $result.passed -le 0){throw ('Test failed: '+$name)}
    [pscustomobject]@{suite=$name;passed=$result.passed;failed=$result.failed}
})
$build=Get-Content (Join-Path $PSScriptRoot 'build-manifest.json') -Raw | ConvertFrom-Json
foreach($file in $build.files){if((Get-FileHash -LiteralPath $file.file).Hash -ne $file.sha256){throw ('Artifact changed '+$file.file)}}
$pack=$build.files | Where-Object {$_.preset -eq 'Windows Benchmark' -and $_.file.EndsWith('.pck')}
$stages=@($RunName,'home-capture-final','home-save-final','home-restore-final','home-offline-save-final','home-offline-restore-final')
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
Write-Output 'Phase 7A Home visual benchmark accepted.'
$rows=@($summary.modes | ForEach-Object {'| '+$_.mode+' | '+$_.private_mib.mean+' / '+$_.private_mib.max+' | '+$_.cpu_machine_pct+'% | '+$_.texture_mib.max+' | '+$_.cached_pages.max+' |'})
$drifts=@($plateau | ForEach-Object {'| '+$_.room+' | '+$_.before_private_mib+' | '+$_.after_private_mib+' | '+$_.delta_mib+' | '+$_.nodes+' / '+$_.resources+' |'})
$report=@"
# Phase 7A — woodland Home visual benchmark

Built and reference-verified 2026-12-02 using official Godot 4.7.2 Windows x86_64 release. This is the requested single-room visual benchmark for review before extending the look or implementing the rest of Phase 7. No commit, push or publication was made; previous phase players remain available.

## Visual direction and controls

Home is an open miniature woodland arrangement on the desktop: a warm root doorway with painted acorn lantern, terracotta ferns, woven pet bed, wooden bowl and cloth ball. The Shiba and its clothes retain the storybook gouache identity. **No ramps, raised platforms, rendered floor strip or floating terrain.** Both playable rooms use only an invisible ground and outer safety boundaries, with every route waypoint at y=170. Collision geometry was removed, not merely hidden. Existing elevated saved positions fall safely onto the new ground. Historical graybox verification remains separate from the production care/exploration view.

The 320×144 transparent native window is retained, including saved position and accessibility scale. Two small cream buttons replace the text toolbar: the dotted grip moves the window; the satchel opens the menu (also F1). A contextual home icon and destination label appear when needed. Icons use authored geometric linework, keyboard focus and accessibility names. Home's idle label/paper strip is absent, leaving open desktop space.

The 420×320 menu uses warm paper, brown ink, a moss-green Serve action and separate Care/Wardrobe tabs. Room selection stays available in both tabs. Try-on cancellation is shown only when needed; switching back to Care or closing the menu discards previews. Bed/bowl hover cues and doorway intent use small markers rather than debug rectangles. Clicking the potted fern gives one short, interruptible sway; repeated touches replace the prior running tween and the plant returns to rest. There is no perpetual ambient loop or particle system.

This establishes a visual direction; garden illustration, wider room content, progression/economy and the rest of Phase 7 remain for later work after review. The user's no-platform direction applies to both playable rooms immediately.

## Assets and resource contract

New Home art uses one original built-in image-generation atlas: [saved asset and complete prompts](art-provenance.json). The source PNG is unchanged; authored alpha regions isolate the arch/lantern and potted fern. Imported size is 512×256, lossless RGBA8, no mipmaps: **0.5 MiB**, replacing the prior Home page's 0.125 MiB (+0.375 MiB base payload). Shared Shiba/care/costume payload remains 6.8125 MiB, so full warm Home/Garden base payload is 7.3125 MiB. Actual render targets, fonts, driver and CPU allocations are measured independently. The terrain draft was rejected after the user clarified the flat-overlay requirement; it is outside production content and is not exported.

Only one room/world/pet is live. The outgoing room's page is evicted; the full warm content cache remains bounded at eight pages and becomes zero while inactive. UI caret/icon resources are tiny and are separate from the game-content cache. Hidden mode frees the presentation and physics world, stops rendering/physics/care simulation, and resolves at most one scheduled journey in data on return. Schema 4, durable partial food, outfit ownership, discovery and per-room ball state remain intact.

## Verification

$(($tests | Measure-Object passed -Sum).Sum) automated checks passed: the previous suites plus 20 new flat-world/visual-system checks. They cover all-ground waypoints in both rooms, bounded atlas size, transparent doorway pixels, paper/ink text contrast, tab visibility/layout, accessible compact controls, preview cancellation, fern animation lifetime and real flat doorway travel. Existing exploration/care tests now exercise the flattened production rooms; physics graybox tests continue to verify the movement engine independently.

Final exported captures verify alpha, menu bounds, actual autonomous travel and an empty room rendering no floor/ramps/platforms. Light and dark background captures were visually inspected at shipped size; these backgrounds exist only in the capture fixture. Real process restart restores discovery, one pet, equipped costume and partial food. The isolated offline fixture adjusts only its own timestamp by 30 seconds; it is not a physical suspend test. The runtime reports no errors, player packaging excludes verification scripts, production source/artifact hashes match and legacy save hashes are unchanged since the Phase 0 incident.

$($integration.passed) resource-run checks pass, including 100 measured room swaps after a separate 100-swap allocation warmup. Each transition has one pet/viewport, eight cache pages and no outgoing cached room art. Same-room node/resource counts stay constant. One final hide/restore verifies zero hidden rendered/world/care ticks and one safe scheduled arrival.

## Reference memory and CPU

Ryzen 5600 / 12 logical processors, 16 GB, RTX 3050, Windows 11, outside editor/debugger. Each stage lasts 60 wall-clock seconds following a 10-second stage warmup. Shared pet pages, all clothes, menu tabs and room allocations are warmed first. Capture/readback runs separately. OS sample boundaries exclude two seconds; CPU is whole-machine capacity. Private committed memory differs from resident memory. The benchmark export shares player gameplay code and adds instrumentation overhead; the normal player was not measured separately in this pass. These short phase-specific samples do not replace physical sleep/DPI/monitor or 8-GB iGPU checks, which remain open.

| Mode | Private mean / max MiB | CPU mean | Texture max MiB | Cache |
|---|---|---|---|---|
$($rows -join "`n")

| Same room before/after measured swaps | Before mean MiB | After mean MiB | Delta MiB | Nodes / resources after |
|---|---|---|---|---|
$($drifts -join "`n")

Original mean private-memory goals (150 MiB compact/hidden, 250 menu), process ceilings, CPU/GPU budgets and 16-MiB visible engine-texture ceiling pass. Home settles at 149.9616 MiB against the 150-MiB mean goal, leaving very little reference headroom for further content. Neither same-room mean grows by more than 8 MiB; final-minute last/first 15-sample mean increases stay below 2 MiB. Decreases are allowed; OS/allocator variation is not an exact art cost. Sampled whole-run private peak: $($summary.sampled_private_peak_mib) MiB; shorter peaks may be missed. Hidden cache is zero and texture allocation stays below 1 MiB; CPU/driver allocators may retain process memory after resources are released.

[Play and controls](README.md) · [compact on light background](home-capture-final/home-on-light.png) · [compact on dark background](home-capture-final/home-on-dark.png) · [Care menu](home-capture-final/home-care.png) · [Wardrobe menu](home-capture-final/home-wardrobe.png) · [summary]($RunName/summary.json) · [release checks]($RunName/integration-results.json) · [acceptance](acceptance.json) · [package](package-checks.json) · [hashes](build-manifest.json).

The icon-only controls use Godot's [Control accessibility-name property](https://docs.godotengine.org/en/stable/classes/class_control.html#class-control-property-accessibility-name); OS screen-reader interoperability has not been independently certified.
"@
$report | Set-Content (Join-Path $PSScriptRoot 'PHASE7_HOME_REPORT.md')
