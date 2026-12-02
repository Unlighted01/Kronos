$ErrorActionPreference='Stop'
$engine=@(Import-Csv (Join-Path $PSScriptRoot 'engine-samples.csv'))
$process=@(Import-Csv (Join-Path $PSScriptRoot 'process-samples.csv'))
$hardware=Get-Content (Join-Path $PSScriptRoot 'hardware.json') -Raw | ConvertFrom-Json
$cores=[int]$hardware.cpu.NumberOfLogicalProcessors
function Stats($items,$field,[double]$divisor=1) {
    $values=@($items | Where-Object {$_.$field -ne '' -and $null -ne $_.$field} | ForEach-Object {[double]$_.$field/$divisor} | Sort-Object)
    if(-not $values.Count){return $null}
    @{mean=[math]::Round(($values | Measure-Object -Average).Average,4); min=[math]::Round($values[0],4);max=[math]::Round($values[-1],4);p95=[math]::Round($values[[math]::Max(0,[math]::Ceiling($values.Count*0.95)-1)],4);samples=$values.Count}
}
$summaries=foreach($mode in @('compact_visible','expanded_legacy_studio_idle','minimized_legacy')) {
    $all=@($engine | Where-Object mode -EQ $mode)
    if(-not $all.Count){continue}
    $valid=@($all | Where-Object {
        if($mode -eq 'compact_visible') {return $_.left_open -eq 'false' -and $_.right_open -eq 'false' -and $_.studio_visible -eq 'false' -and $_.window_mode -eq '0'}
        if($mode -eq 'expanded_legacy_studio_idle'){return $_.left_open -eq 'true' -and $_.right_open -eq 'true' -and $_.studio_visible -eq 'true' -and $_.window_mode -eq '0'}
        return $_.studio_visible -eq 'false' -and $_.window_mode -eq '1'
    })
    # Exclude three seconds at either mode boundary; OS and engine clocks start slightly apart.
    $start=[double]$all[0].ticks_ms/1000+3
    $end=[double]$all[-1].ticks_ms/1000-3
    $os=@($process | Where-Object {[double]$_.elapsed_sec -ge $start -and [double]$_.elapsed_sec -le $end})
    $cpuPct=$null
    if($os.Count -gt 1){$cpuPct=100*([double]$os[-1].cpu_total_sec-[double]$os[0].cpu_total_sec)/(([double]$os[-1].elapsed_sec-[double]$os[0].elapsed_sec)*$cores)}
    [pscustomobject]@{
        mode=$mode;engine_samples=$all.Count;valid_state_samples=$valid.Count;state_validation_pass=($valid.Count -eq $all.Count)
        engine_sample_span_sec=[double]$all[-1].ticks_ms/1000-[double]$all[0].ticks_ms/1000
        os_sample_span_sec=$(if($os.Count -gt 1){[double]$os[-1].elapsed_sec-[double]$os[0].elapsed_sec}else{0})
        os_samples=$os.Count;cpu_machine_pct=$(if($null -ne $cpuPct){[math]::Round($cpuPct,4)}else{$null})
        private_mib=(Stats $os 'private_bytes' 1MB);working_set_mib=(Stats $os 'working_set_bytes' 1MB)
        private_working_set_mib=(Stats $os 'private_working_set_bytes' 1MB)
        gpu_busiest_engine_pct=(Stats $os 'gpu_busiest_engine_pct');gpu_dedicated_mib=(Stats $os 'gpu_dedicated_bytes' 1MB);gpu_shared_mib=(Stats $os 'gpu_shared_bytes' 1MB)
        fps=(Stats $all 'fps');process_ms=(Stats $all 'process_sec' 0.001);physics_ms=(Stats $all 'physics_sec' 0.001)
        nodes=(Stats $all 'nodes');resources=(Stats $all 'resources');draw_calls=(Stats $all 'draw_calls')
        engine_texture_mib=(Stats $all 'texture_bytes' 1MB);engine_render_mib=(Stats $all 'render_bytes' 1MB)
        window_sizes=@($all | ForEach-Object {$_.window_width+'x'+$_.window_height} | Sort-Object -Unique)
        private_mib_change=$(if($os.Count -gt 1){[math]::Round(([double]$os[-1].private_bytes-[double]$os[0].private_bytes)/1MB,4)}else{$null})
    }
}
$summary=@{runtime_kind='standalone editor-capable engine / source, no editor UI; not release';logical_cores=$cores;modes=@($summaries);sampled_overall_private_peak_mib=(Stats $process 'private_bytes' 1MB).max;sampled_overall_working_set_peak_mib=(Stats $process 'working_set_bytes' 1MB).max;notes=@('Three 300-second mode windows; warmups excluded. OS samples near boundaries excluded.','Process/physics monitor time is not complete presentation frame time or frame latency.','GPU metric is busiest per-process GPU engine utilization, not whole GPU board power.','No startup/transition high-frequency trace, long soak, active-play test, low-end PC test, DPI test or exported-release budget validation.','Invalid embedded-release and window-state trial data are excluded.')}
$summary | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $PSScriptRoot 'baseline-summary.json')
$summaries | Select-Object mode,state_validation_pass,os_samples,cpu_machine_pct,@{n='private_mean_mib';e={$_.private_mib.mean}},@{n='fps_mean';e={$_.fps.mean}} | ConvertTo-Json
