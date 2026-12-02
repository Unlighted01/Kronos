param([ValidatePattern('^[a-z0-9-]+$')][string]$RunName='care-release-verified',[ValidatePattern('^$|^[a-z0-9-]+$')][string]$InactiveRun='')
$ErrorActionPreference='Stop'
$out=Join-Path $PSScriptRoot $RunName
$engine=@(Import-Csv (Join-Path $out 'engine-samples.csv'))
$process=@(Import-Csv (Join-Path $out 'process-samples.csv'))
$hardware=Get-Content (Join-Path $out 'hardware.json') -Raw | ConvertFrom-Json
$cores=[int]$hardware.cpu.NumberOfLogicalProcessors
$hiddenEngine=@();$hiddenProcess=@()
if($InactiveRun){
    $hiddenEngine=@(Import-Csv (Join-Path (Join-Path $PSScriptRoot $InactiveRun) 'engine-samples.csv'))
    $hiddenProcess=@(Import-Csv (Join-Path (Join-Path $PSScriptRoot $InactiveRun) 'process-samples.csv'))
}
function Stats($items,$field,[double]$divisor=1) {
    $values=@($items | Where-Object {$_.$field -ne '' -and $null -ne $_.$field} | ForEach-Object {[double]$_.$field/$divisor} | Sort-Object)
    if(-not $values.Count){return $null}
    @{mean=[math]::Round(($values | Measure-Object -Average).Average,4);min=[math]::Round($values[0],4);max=[math]::Round($values[-1],4);p95=[math]::Round($values[[math]::Max(0,[math]::Ceiling($values.Count*0.95)-1)],4);samples=$values.Count}
}
$modes=foreach($name in @('compact_visible','expanded_visible','inactive_tray')) {
    $sampleEngine=if($name -eq 'inactive_tray' -and $InactiveRun){$hiddenEngine}else{$engine}
    $sampleProcess=if($name -eq 'inactive_tray' -and $InactiveRun){$hiddenProcess}else{$process}
    $rows=@($sampleEngine | Where-Object mode -EQ $name)
    if(-not $rows.Count){continue}
    $inactive=$name -eq 'inactive_tray'
    $expectedMode=if($inactive){'2'}elseif($name -eq 'expanded_visible'){'1'}else{'0'}
    $invalid=@($rows | Where-Object {
        if($_.app_mode -ne $expectedMode -or $_.tray_visible -ne 'true'){return $true}
        if(-not $inactive -and $_.cache_count -ne $(if($name -eq 'motion_only'){'1'}else{'4'})){return $true}
        if($inactive){return $_.window_visible -ne 'false' -or $_.tree_paused -ne 'true' -or $_.render_loop -ne 'false' -or $_.physics_enabled -ne 'false' -or $_.presentation_live -ne 'false' -or $_.native_handle -ne '0' -or $_.cache_count -ne '0'}
        $width=if($expectedMode -eq '0'){'480'}else{'768'}
        $height=if($expectedMode -eq '0'){'280'}else{'432'}
        return $_.window_visible -ne 'true' -or $_.tree_paused -ne 'false' -or $_.render_loop -ne 'true' -or $_.physics_enabled -ne 'true' -or $_.presentation_live -ne 'true' -or $_.logical_width -ne $width -or $_.logical_height -ne $height
    })
    $start=[double]$rows[0].ticks_ms/1000+3
    $end=[double]$rows[-1].ticks_ms/1000-3
    $os=@($sampleProcess | Where-Object {[double]$_.elapsed_sec -ge $start -and [double]$_.elapsed_sec -le $end})
    $badNative=@($os | Where-Object {if($inactive){$_.native_handle -ne '0' -or $_.native_visible -ne 'False'}else{$_.native_handle -eq '0' -or $_.native_visible -ne 'True'}})
    $cpu=$null
    if($os.Count -gt 1){$cpu=100*([double]$os[-1].cpu_total_sec-[double]$os[0].cpu_total_sec)/(([double]$os[-1].elapsed_sec-[double]$os[0].elapsed_sec)*$cores)}
    $private=Stats $os 'private_bytes' 1MB
    $memoryGoal=if($name -eq 'expanded_visible'){250}else{150}
    $memoryCeiling=if($inactive){200}elseif($name -eq 'expanded_visible'){350}else{250}
    $cpuGoal=if($inactive){0.2}elseif($name -eq 'expanded_visible'){3.0}else{1.0}
    $gpuGoal=if($inactive){0.2}else{1.0}
    $gpu=Stats $os 'gpu_busiest_engine_pct'
    $dedicated=Stats $os 'gpu_dedicated_bytes' 1MB
    $shared=Stats $os 'gpu_shared_bytes' 1MB
    $frames=Stats $rows 'frames_drawn'
    [pscustomobject]@{
        mode=$name;engine_samples=$rows.Count;sample_span_sec=([double]$rows[-1].ticks_ms-[double]$rows[0].ticks_ms)/1000
        state_pass=($invalid.Count -eq 0);invalid_state_samples=$invalid.Count;native_visibility_pass=($os.Count -gt 0 -and $badNative.Count -eq 0);invalid_native_samples=$badNative.Count;os_samples=$os.Count
        cpu_machine_pct=$(if($null -ne $cpu){[math]::Round($cpu,4)}else{$null});private_mib=$private;working_set_mib=(Stats $os 'working_set_bytes' 1MB);private_working_set_mib=(Stats $os 'private_working_set_bytes' 1MB)
        gpu_engine_pct=$gpu;gpu_dedicated_mib=$dedicated;gpu_shared_mib=$shared;fps=(Stats $rows 'fps');process_ms=(Stats $rows 'process_sec' 0.001);physics_ms=(Stats $rows 'physics_sec' 0.001)
        cached_pages=(Stats $rows 'cache_count');nodes=(Stats $rows 'nodes');resources=(Stats $rows 'resources');engine_texture_mib=(Stats $rows 'texture_bytes' 1MB);engine_render_mib=(Stats $rows 'render_bytes' 1MB);frames_drawn_delta=($frames.max-$frames.min)
        world_seconds_delta=([double]$rows[-1].world_seconds-[double]$rows[0].world_seconds)
        memory_goal_mib=$memoryGoal;memory_ceiling_mib=$memoryCeiling;cpu_goal_pct=$cpuGoal
        memory_goal_pass=($private.mean -le $memoryGoal);memory_ceiling_pass=($private.max -le $memoryCeiling);cpu_pass=($null -ne $cpu -and $cpu -le $cpuGoal)
        reference_gpu_limits=@{engine_mean_pct=$gpuGoal;dedicated_max_mib=64;shared_max_mib=64}
        gpu_pass=$(if($null -eq $gpu -or $null -eq $dedicated -or $null -eq $shared){$null}else{$gpu.mean -le $gpuGoal -and $dedicated.max -le 64 -and $shared.max -le 64})
    }
}
$pinSamples=@($process | Where-Object {$_.pinned_requested -eq 'true' -and $_.native_topmost -eq 'True' -and $_.native_visible -eq 'True'})
$summary=@{runtime='Official 4.7.2 release; instrumented verification preset';logical_processors=$cores;modes=@($modes);native_topmost_verified=($pinSamples.Count -gt 0);sampled_private_peak_mib=(Stats $process 'private_bytes' 1MB).max;sampled_working_set_peak_mib=(Stats $process 'working_set_bytes' 1MB).max;notes=@('Fifteen minutes per active mode plus a separate five-minute hidden run; production files unchanged. User ended the first process after the cycle checks. Framebuffer capture is a separate review run. Warmups and three-second OS boundary margins excluded.','FPS is main-loop cadence; static views render only on change. Minimized/disabled render counters can be stale; frames_drawn is the inactivity proof.','Engine static-memory monitor is unavailable/zero in the release template, not zero actual engine RAM.','Reference GPU limits apply to this care room with three Shiba atlases and one 512px prop page on the measured RTX 3050, not all GPUs or future content.','No real OS sleep, alternate monitor topology or system DPI change was performed; clock gaps and monitor bounds have automated coverage.')}
$summary.inactive_run=$InactiveRun
$summary.sampled_private_peak_mib=(Stats (@($process)+@($hiddenProcess)) 'private_bytes' 1MB).max
$summary.sampled_working_set_peak_mib=(Stats (@($process)+@($hiddenProcess)) 'working_set_bytes' 1MB).max
$summary | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $out 'summary.json')
$modes | Select-Object mode,sample_span_sec,state_pass,native_visibility_pass,@{n='private_mib';e={$_.private_mib.mean}},cpu_machine_pct,memory_goal_pass,cpu_pass,gpu_pass | ConvertTo-Json








