param([ValidatePattern('^[a-z0-9-]+$')][string]$RunName='costume-release-verified')
$ErrorActionPreference='Stop'
$out=Join-Path $PSScriptRoot $RunName
$engine=@(Import-Csv (Join-Path $out 'engine-samples.csv'))
$process=@(Import-Csv (Join-Path $out 'process-samples.csv'))
$hardware=Get-Content (Join-Path $out 'hardware.json') -Raw | ConvertFrom-Json
$cores=[int]$hardware.cpu.NumberOfLogicalProcessors
function Stats($items,$field,[double]$divisor=1) {
    $values=@($items | Where-Object {$_.$field -ne '' -and $null -ne $_.$field} | ForEach-Object {[double]$_.$field/$divisor} | Sort-Object)
    if(-not $values.Count){return $null}
    @{mean=[math]::Round(($values | Measure-Object -Average).Average,4);min=[math]::Round($values[0],4);max=[math]::Round($values[-1],4);samples=$values.Count}
}
$names=@('bare_compact','cap_compact','bandana_compact','vest_compact','expanded_full','inactive_tray')
$modes=@(foreach($name in $names){
    $rows=@($engine | Where-Object mode -EQ $name)
    if(-not $rows.Count){continue}
    $hidden=$name -eq 'inactive_tray';$expanded=$name -eq 'expanded_full'
    $cache=if($hidden){0}elseif($expanded -or $name -eq 'vest_compact'){7}elseif($name -eq 'bandana_compact'){6}elseif($name -eq 'cap_compact'){5}else{4}
    $invalid=@($rows | Where-Object {
        if([int]$_.cache_count -ne $cache){return $true}
        if($hidden){return $_.window_visible -ne 'false' -or $_.tree_paused -ne 'true' -or $_.render_loop -ne 'false' -or $_.physics_enabled -ne 'false' -or $_.presentation_live -ne 'false'}
        return $_.window_visible -ne 'true' -or $_.tree_paused -ne 'false' -or $_.render_loop -ne 'true' -or $_.presentation_live -ne 'true' -or [int]$_.logical_width -ne $(if($expanded){420}else{320}) -or [int]$_.logical_height -ne $(if($expanded){320}else{144})
    })
    $start=[double]$rows[0].ticks_ms/1000+2;$end=[double]$rows[-1].ticks_ms/1000-2
    $os=@($process | Where-Object {[double]$_.elapsed_sec -ge $start -and [double]$_.elapsed_sec -le $end})
    $cpu=if($os.Count -gt 1){100*([double]$os[-1].cpu_total_sec-[double]$os[0].cpu_total_sec)/(([double]$os[-1].elapsed_sec-[double]$os[0].elapsed_sec)*$cores)}else{$null}
    $private=Stats $os 'private_bytes' 1MB
    $gpu=Stats $os 'gpu_busiest_engine_pct'
    $dedicated=Stats $os 'gpu_dedicated_bytes' 1MB
    $shared=Stats $os 'gpu_shared_bytes' 1MB
    $memoryGoal=if($expanded){250}else{150};$ceiling=if($hidden){200}elseif($expanded){350}else{250}
    $cpuGoal=if($hidden){0.2}elseif($expanded){3}else{1}
    [pscustomobject]@{mode=$name;sample_span_sec=([double]$rows[-1].ticks_ms-[double]$rows[0].ticks_ms)/1000;state_pass=($invalid.Count -eq 0);private_mib=$private;private_resident_mib=(Stats $os 'private_working_set_bytes' 1MB);cpu_machine_pct=$(if($null -ne $cpu){[math]::Round($cpu,4)}else{$null});texture_mib=(Stats $rows 'texture_bytes' 1MB);nodes=(Stats $rows 'nodes');resources=(Stats $rows 'resources');cached_pages=(Stats $rows 'cache_count');frames_delta=([double]$rows[-1].frames_drawn-[double]$rows[0].frames_drawn);world_seconds_delta=([double]$rows[-1].world_seconds-[double]$rows[0].world_seconds);memory_goal_pass=($private.mean -le $memoryGoal);memory_ceiling_pass=($private.max -le $ceiling);cpu_pass=($null -ne $cpu -and $cpu -le $cpuGoal);gpu_engine_pct=$gpu;gpu_dedicated_mib=$dedicated;gpu_shared_mib=$shared;gpu_pass=($null -ne $gpu -and $null -ne $dedicated -and $null -ne $shared -and $gpu.mean -le $(if($hidden){0.2}else{1}) -and $dedicated.max -le 64 -and $shared.max -le 64)}
})
@{modes=$modes;sampled_private_peak_mib=(Stats $process 'private_bytes' 1MB).max;measurement='60 seconds per stage, 10-second warmups, 2-second OS boundary margins. Cumulative pieces: bare -> cap -> cap+bandana -> cap+bandana+vest. Expanded includes full outfit. All three pet pages are warm in every visible stage. GUI/framebuffer capture is separate. CPU is whole-machine capacity.'} | ConvertTo-Json -Depth 8 | Set-Content (Join-Path $out 'summary.json')
$modes | Select-Object mode,sample_span_sec,@{n='private_mib';e={$_.private_mib.mean}},cpu_machine_pct,state_pass,memory_goal_pass,cpu_pass,gpu_pass | ConvertTo-Json
