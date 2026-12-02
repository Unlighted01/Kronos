param([ValidatePattern('^[a-z0-9-]+$')][string]$RunName='care-release-verified',[ValidatePattern('^[a-z0-9-]+$')][string]$InactiveRun='care-inactive-verified')
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$run=Join-Path $PSScriptRoot $RunName
& (Join-Path $PSScriptRoot 'Summarize-Care.ps1') -RunName $RunName -InactiveRun $InactiveRun | Out-Null
$status=Get-Content (Join-Path $run 'status.json') -Raw | ConvertFrom-Json
$summary=Get-Content (Join-Path $run 'summary.json') -Raw | ConvertFrom-Json
$hiddenDir=Join-Path $PSScriptRoot $InactiveRun
$integration=Get-Content (Join-Path $hiddenDir 'integration-results.json') -Raw | ConvertFrom-Json
$hiddenStatus=Get-Content (Join-Path $hiddenDir 'status.json') -Raw | ConvertFrom-Json
$interruption=Get-Content (Join-Path $run 'interrupted.json') -Raw | ConvertFrom-Json
$engine=@(Import-Csv (Join-Path $run 'engine-samples.csv'))
if(-not $status.process_exited -or $status.exit_code -ne 0 -or -not $interruption.active_measurements_retained -or -not @($engine | Where-Object mode -EQ inactive_warmup).Count){throw 'Active run did not finish its measurements/cycles before the confirmed user exit'}
if(Select-String -LiteralPath (Join-Path $run 'runtime.log') -Pattern '^ERROR:|^SCRIPT ERROR:' -Quiet){throw 'Active run logged a failed check/runtime error'}
if(-not $hiddenStatus.completed -or $hiddenStatus.exit_code -ne 0 -or $integration.failed -ne 0 -or $integration.stage -ne 'inactive'){throw 'Separate inactive run incomplete/failed'}
$testNames=@('core-test-results.json','shiba-tests.json','gallery-tests.json','physics-15.json','physics-30.json','physics-60.json','room-soak.json','room-input-tests.json','ledger-tests.json','care-flow-15.json','care-flow-30.json','care-flow-60.json','care-reach-15.json','care-reach-30.json','care-reach-60.json')
$tests=@(foreach($name in $testNames){
    $result=Get-Content (Join-Path $PSScriptRoot $name) -Raw | ConvertFrom-Json
    if($result.failed -ne 0 -or $result.passed -le 0){throw ('Failed/empty test suite: '+$name)}
    [pscustomobject]@{file=$name;passed=$result.passed;failed=$result.failed}
})
foreach($stageName in @('care-capture-verified','care-restart-save-verified','care-restart-resume-verified')){
    $result=Get-Content (Join-Path (Join-Path $PSScriptRoot $stageName) 'integration-results.json') -Raw | ConvertFrom-Json
    $stageStatus=Get-Content (Join-Path (Join-Path $PSScriptRoot $stageName) 'status.json') -Raw | ConvertFrom-Json
    if($result.failed -ne 0 -or -not $stageStatus.completed){throw ('Visual/restart check failed: '+$stageName)}
}
if($summary.modes.Count -ne 3 -or -not $summary.native_topmost_verified){throw 'Missing mode/topmost evidence'}
foreach($mode in $summary.modes){
    $hidden=$mode.mode -eq 'inactive_tray'
    if($mode.sample_span_sec -lt $(if($hidden){290}else{890}) -or -not $mode.state_pass -or -not $mode.native_visibility_pass -or -not $mode.memory_goal_pass -or -not $mode.memory_ceiling_pass -or -not $mode.cpu_pass -or -not $mode.gpu_pass){throw ('Mode budget/state failed: '+$mode.mode)}
    if($hidden){
        if($mode.frames_drawn_delta -ne 0 -or $mode.world_seconds_delta -ne 0 -or $mode.cached_pages.max -ne 0 -or $mode.engine_texture_mib.max -gt 1){throw 'Inactive world/resources remained'}
    }elseif($mode.engine_texture_mib.max -gt 16 -or $mode.frames_drawn_delta -lt 100){throw 'Active texture/drawing gate failed'}
}
$care=@(Import-Csv (Join-Path $run 'care-samples.csv'))
$invalid=@($care | Where-Object {
    if([int]$_.receipts -gt 32 -or [int]$_.remaining -lt 0 -or [int]$_.remaining -gt 3 -or [double]$_.manual_direction -ne 0){return $true}
    if($_.mode -eq 'inactive_tray'){return $_.room_live -ne 'false' -or $_.phase -ne 'hidden'}
    if($_.mode -in @('compact_visible','expanded_visible')){return $_.room_live -ne 'true'}
    return $false
})
if($invalid.Count){throw 'Care telemetry invariant failed'}
foreach($modeName in @('compact_visible','expanded_visible')){
    $rows=@($care | Where-Object mode -EQ $modeName)
    if([int]$rows[-1].consumed - [int]$rows[0].consumed -lt 5){throw ('Care stress did not exercise feeding: '+$modeName)}
}
$hiddenCare=@(Import-Csv (Join-Path $hiddenDir 'care-samples.csv'))
$hiddenRows=@($hiddenCare | Where-Object mode -EQ inactive_tray)
if(@($hiddenRows | Where-Object {$_.room_live -ne 'false' -or $_.phase -ne 'hidden' -or [int]$_.remaining -ne 2 -or [int]$_.receipts -gt 32 -or [double]$_.manual_direction -ne 0}).Count){throw 'Hidden partial-food invariant failed'}
if([double]$hiddenRows[-1].care_clock -ne [double]$hiddenRows[0].care_clock -or [int]$hiddenRows[-1].consumed -ne [int]$hiddenRows[0].consumed){throw 'Hidden care advanced'}
$previousConsumed=0;$previousFood=0
foreach($row in $care){
    if([int]$row.consumed -lt $previousConsumed -or [int]$row.food_id -lt $previousFood){throw 'Food identity/consumption regressed'}
    $previousConsumed=[int]$row.consumed;$previousFood=[int]$row.food_id
}
$source=@(Import-Csv (Join-Path $PSScriptRoot 'game-source-manifest.csv') | ForEach-Object {
    $hash=(Get-FileHash -LiteralPath (Join-Path (Join-Path $repo 'kronos-game') $_.path)).Hash
    if($hash -ne $_.sha256){throw ('Measured production source changed: '+$_.path)}
    [pscustomobject]@{path=$_.path;sha256=$hash;unchanged=$true}
})
$build=Get-Content (Join-Path $PSScriptRoot 'build-manifest.json') -Raw | ConvertFrom-Json
& (Join-Path $PSScriptRoot 'Check-Package.ps1') | Out-Null
foreach($file in $build.files){if((Get-FileHash -LiteralPath $file.file).Hash -ne $file.sha256){throw ('Artifact changed: '+$file.file)}}
$hardware=Get-Content (Join-Path $run 'hardware.json') -Raw | ConvertFrom-Json
$pack=$build.files | Where-Object {$_.preset -eq 'Windows Benchmark' -and $_.file.EndsWith('.pck')}
$activeBuild=Get-Content (Join-Path $PSScriptRoot 'active-build-manifest.json') -Raw | ConvertFrom-Json
$activePack=$activeBuild.files | Where-Object {$_.preset -eq 'Windows Benchmark' -and $_.file.EndsWith('.pck')}
$activePlayer=$activeBuild.files | Where-Object {$_.preset -eq 'Windows Release' -and $_.file.EndsWith('.pck')}
$currentPlayer=$build.files | Where-Object {$_.preset -eq 'Windows Release' -and $_.file.EndsWith('.pck')}
if($activePlayer.sha256 -ne $currentPlayer.sha256 -or $activePack.sha256 -ne $hardware.pack_sha256 -or (Get-FileHash (Join-Path $PSScriptRoot '.work/active-benchmark.pck')).Hash -ne $activePack.sha256){throw 'Active player/archived benchmark mismatch'}
$hiddenHardware=Get-Content (Join-Path $hiddenDir 'hardware.json') -Raw | ConvertFrom-Json
if($pack.sha256 -ne $hiddenHardware.pack_sha256 -or $hiddenHardware.cpu.Name -ne $hardware.cpu.Name -or $hiddenHardware.cpu.NumberOfLogicalProcessors -ne $hardware.cpu.NumberOfLogicalProcessors){throw 'Inactive pack/reference hardware mismatch'}
foreach($stageName in @('care-capture-verified','care-restart-save-verified','care-restart-resume-verified')){
    $stageHardware=Get-Content (Join-Path (Join-Path $PSScriptRoot $stageName) 'hardware.json') -Raw | ConvertFrom-Json
    if($stageHardware.pack_sha256 -ne $activePack.sha256){throw ('Stage pack mismatch: '+$stageName)}
}
$legacyRoot=Join-Path $env:APPDATA 'Godot/app_userdata/Kronos'
$incident=Get-Content (Join-Path $repo 'phase0/legacy-save-incident.json') -Raw | ConvertFrom-Json
$legacy=@($incident.files | ForEach-Object {
    $hash=(Get-FileHash -LiteralPath (Join-Path $legacyRoot $_.name)).Hash
    if($hash -ne $_.sha256){throw ('Legacy save changed: '+$_.name)}
    [pscustomobject]@{name=$_.name;unchanged_since_phase0_incident=$true;sha256=$hash}
})
@{accepted=$true;run=$RunName;inactive_run=$InactiveRun;active_exit=$interruption;active_pack_sha256=$activePack.sha256;inactive_pack_sha256=$pack.sha256;player_unchanged_between_runs=$true;checked_utc=[DateTime]::UtcNow.ToString('o');source=$source;tests=$tests;test_checks_passed=($tests | Measure-Object passed -Sum).Sum;inactive_checks_passed=$integration.passed;legacy_saves=$legacy;physics_hz=60;visible_engine_texture_limit_mib=16;pet_prop_base_rgba8_mib=6.25;physical_hardware_followup='Real suspend/resume, alternate physical DPI/monitors and integrated-GPU validation remain open.'} | ConvertTo-Json -Depth 9 | Set-Content (Join-Path $PSScriptRoot 'acceptance.json')
Write-Output 'Phase 4 reference release accepted.'
& (Join-Path $PSScriptRoot 'Write-Report.ps1') -RunName $RunName

