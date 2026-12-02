param([ValidatePattern('^[a-z0-9-]+$')][string]$RunName='costume-release-verified')
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$run=Join-Path $PSScriptRoot $RunName
& (Join-Path $PSScriptRoot 'Summarize-Costumes.ps1') -RunName $RunName | Out-Null
$status=Get-Content (Join-Path $run 'status.json') -Raw | ConvertFrom-Json
$integration=Get-Content (Join-Path $run 'integration-results.json') -Raw | ConvertFrom-Json
$summary=Get-Content (Join-Path $run 'summary.json') -Raw | ConvertFrom-Json
if(-not $status.completed -or $status.exit_code -ne 0 -or $integration.failed -ne 0 -or $integration.stage -ne 'benchmark'){throw 'Costume benchmark incomplete or failed'}
if($summary.modes.Count -ne 6){throw 'Missing costume stages'}
foreach($mode in $summary.modes){
    if($mode.sample_span_sec -lt 55 -or -not $mode.state_pass -or -not $mode.memory_goal_pass -or -not $mode.memory_ceiling_pass -or -not $mode.cpu_pass -or -not $mode.gpu_pass){throw ('Budget/state failed: '+$mode.mode)}
    if($mode.mode -eq 'inactive_tray'){
        if($mode.frames_delta -ne 0 -or $mode.world_seconds_delta -ne 0 -or $mode.texture_mib.max -gt 1 -or $mode.cached_pages.max -ne 0){throw 'Inactive resources/ticks remained'}
    }elseif($mode.texture_mib.max -gt 16 -or $mode.nodes.max -ne $mode.nodes.min){throw ('Texture/node gate failed: '+$mode.mode)}
}
$testNames=@('core-test-results','shiba-tests','gallery-tests','physics-15','physics-30','physics-60','room-soak','room-input-tests','ledger-tests','care-flow-15','care-flow-30','care-flow-60','care-reach-15','care-reach-30','care-reach-60','costume-tests')
$tests=@(foreach($name in $testNames){
    $result=Get-Content (Join-Path $PSScriptRoot ($name+'.json')) -Raw | ConvertFrom-Json
    if($result.failed -ne 0 -or $result.passed -le 0){throw ('Test failed: '+$name)}
    [pscustomobject]@{suite=$name;passed=$result.passed;failed=$result.failed}
})
$build=Get-Content (Join-Path $PSScriptRoot 'build-manifest.json') -Raw | ConvertFrom-Json
foreach($file in $build.files){if((Get-FileHash -LiteralPath $file.file).Hash -ne $file.sha256){throw ('Artifact changed '+$file.file)}}
$pack=$build.files | Where-Object {$_.preset -eq 'Windows Benchmark' -and $_.file.EndsWith('.pck')}
$stages=@($RunName,'costume-capture-verified','costume-save-verified','costume-restore-verified')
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
$costumes=Get-Content (Join-Path $PSScriptRoot 'costume-tests.json') -Raw | ConvertFrom-Json
foreach($name in @('cap','bandana','vest','combined')){if(-not (Test-Path (Join-Path $PSScriptRoot ('matrix/'+$name+'-matrix.png')))){throw 'Missing pose sheet'}}
@{accepted=$true;checked_utc=[DateTime]::UtcNow.ToString('o');run=$RunName;source=$source;tests=$tests;checks_passed=($tests | Measure-Object passed -Sum).Sum;release_checks=$integration.passed;matrix_entries=$costumes.matrix.Count;costume_base_rgba8_mib=$costumes.costume_rgba8_bytes/1MB;compact_logical_size=@(320,144);menu_logical_size=@(420,320);legacy=$legacy;scope='60 sec per cumulative outfit stage; not a new 30-minute soak. Physical OS suspend/resume, alternate DPI/monitors and 8GB iGPU remain open.'} | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $PSScriptRoot 'acceptance.json')
$rows=@($summary.modes | ForEach-Object {'| '+$_.mode+' | '+$_.private_mib.mean+' / '+$_.private_mib.max+' | '+$_.cpu_machine_pct+'% | '+$_.texture_mib.max+' | '+$_.cached_pages.max+' |'})
$report=@"
# Phase 5 — small transparent game and Shiba costumes

Reference verified on 2026-12-02 with Godot 4.7.2 official Windows x86_64 release. No commit, push or publication was made. Earlier phase players are preserved.

The player now defaults to a 320×144 native transparent window at 100% scale, with a small Move handle and Menu button. The opaque full-window paper and room backdrop were removed. Only the pet, props, supports and small controls draw in compact mode. Exported framebuffer checks prove real alpha pixels and visible content. A fresh profile starts above the taskbar; existing position/scale are retained. F1/Menu opens a focused 420×320 care and wardrobe panel; closing it returns to the pet strip. Relaunch starts compact. The Shiba remains autonomous.

Three original storybook pieces ship: woodland cap (head), berry bandana (neck), moss quilt vest (body). Try previews on the moving pet, Equip persists, Remove clears one slot, and Cancel/menu-close/hidden entry discards unsaved previews. Counts and slot compatibility are validated; the three owned copies are prototype starter gifts, not a crafting/economy implementation. Schema 3 migrates game-only schemas 1/2 while preserving care and progress. A real process restart restored all equipped pieces.

Each costume shares one imported 384×128 strip with three pose variants. Base RGBA8 payload is 0.1875 MiB per item / 0.5625 MiB total, no mipmaps; pet + care props + costumes total 6.8125 MiB. Original PNG sources are unchanged. Head/neck/body sockets drive fitting and mirroring; shared bow/stretch offsets correct lowered-head poses. Layer order keeps the body under neck/head and food cues above them. No costume-combination pet sheets or per-item pet behavior were added. [Built-in image-generation assets and full prompts](art-provenance.json).

Unused preview resources are removed from the bounded cache and their retained canvas draw commands are cleared. Exported checks verify the GPU texture allocation returns to baseline after preview cancellation. One live pet supplies the preview; no additional pet/gallery scene is retained in normal play. Hidden mode cancels previews, saves equipment/care, frees the presentation and all content pages, pauses physics and renders no frames.

## Verification

$(($tests | Measure-Object passed -Sum).Sum) automated checks passed, including $($costumes.passed) inventory/attachment checks and $($costumes.matrix.Count) item/animation/frame/facing matrix entries. Earlier physics, care, save and input regressions pass. Four rendered pose sheets cover all 37 mapped poses facing both ways, each piece alone and all three combined; visually reviewed for floating, mirroring, face/leg occlusion and sleep/eating/bow fit. The final export passed compact alpha/layout checks, GPU preview release and real-process equipment persistence.

$($integration.passed) resource-run checks passed, including 100 live preview cancellations and 100 equipment changes without node growth, inactive unloading and outfit restoration. The final player excludes verification scripts and includes all three content manifests. All runtime tests use isolated profiles, and legacy save hashes are unchanged since the Phase 0 incident.

## Reference performance

Ryzen 5600 / 12 logical processors, 16 GB, RTX 3050, Windows 11, outside the editor/debugger. Each stage has a 10-second warmup and 60-second wall-clock sample; OS boundary margins are excluded. The outfit stages are cumulative: bare, cap, cap+bandana, then cap+bandana+vest. All three pet pages are warm in every visible stage. Expanded has the full outfit and wardrobe controls. Capture/large pose-sheet readback runs separately. CPU is whole-machine capacity; private committed and resident memory are distinct. These are short phase-specific samples, not another 30-minute soak, and stage RAM deltas include allocator/workload noise rather than an exact item cost.

| Mode | Private mean / max MiB | CPU mean | Engine texture max MiB | Cached pages |
|---|---|---|---|---|
$($rows -join "`n")

Original mean private-memory goals of 150 MiB compact, 250 MiB menu and 150 MiB hidden, original process ceilings, CPU goals and reference GPU limits passed. Visible engine textures stayed below 16 MiB; hidden below 1 MiB. Sampled startup/transition private peak: $($summary.sampled_private_peak_mib) MiB; sampling can miss shorter peaks. The hidden sample rendered zero frames, advanced no world/care simulation and retained zero cached pages. OS/driver allocators can retain memory after content release.

## Run and review

Run ../release/game-only-phase5/Kronos.exe with Kronos.pck beside it. [Controls, inventory and repeatable checks](README.md). The old manual movement view remains an explicit test flag; normal play is autonomous. The repeated hide/show behavior in Phase 4 was a stress test; this phase uses one hidden transition. Finished room illustration, connected rooms, the remaining five release costume pieces and economy are later work.

Physical OS suspend/resume, alternate physical DPI/monitor configurations and an 8-GB integrated-GPU machine remain open hardware checks. The transparent framebuffer and native flags were verified on this Windows reference; physical desktop input was not injected. Original costume PNGs, bounds metadata, prompts and pose matrices remain reviewable.

Evidence: [summary]($RunName/summary.json), [release checks]($RunName/integration-results.json), [capture checks](costume-capture-verified/integration-results.json), [real restart](costume-restore-verified/integration-results.json), [matrix data](costume-tests.json), [combined pose sheet](matrix/combined-matrix.png), [compact capture](costume-capture-verified/compact.png), [wardrobe capture](costume-capture-verified/wardrobe.png), [hashes](build-manifest.json), [acceptance](acceptance.json), [package](package-checks.json).
"@
$report | Set-Content (Join-Path $PSScriptRoot 'PHASE5_REPORT.md')
Write-Output 'Phase 5 reference accepted; report written.'
