param([int]$TimeoutSeconds=990)
$ErrorActionPreference='Stop'
$repo = Split-Path -Parent $PSScriptRoot
$release = Join-Path $PSScriptRoot '.work/release'
$engineCsv = Join-Path $PSScriptRoot 'engine-samples.csv'
$osCsv = Join-Path $PSScriptRoot 'process-samples.csv'
$env:KRONOS_PHASE0_ENGINE_CSV = $engineCsv
$hardware = @{
    captured_utc=[DateTime]::UtcNow.ToString('o')
    source_commit=(git -C $repo rev-parse HEAD)
    computer=(Get-CimInstance Win32_ComputerSystem | Select-Object TotalPhysicalMemory)
    cpu=(Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors)
    gpu=@(Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,CurrentHorizontalResolution,CurrentVerticalResolution,CurrentRefreshRate)
    os=(Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber)
    power_scheme=(powercfg /getactivescheme)
    runtime_sha256=(Get-FileHash -LiteralPath (Get-Command Godot_v4.7.2-stable_win64.exe).Source).Hash
    pack_sha256=(Get-FileHash -LiteralPath (Join-Path $release 'Kronos.pck')).Hash
    caveat='Exact current source running standalone in Godot 4.7.2 editor-capable executable, without editor UI or debugger. NOT an exported release baseline. Matching release templates unavailable; bundled 4.7.1 executable has embedded older content and did not run the new probe. Measurement-only autoload; separate generated save namespace; no existing personal state copied.'
}
Add-Type -AssemblyName System.Windows.Forms
$hardware.displays=@([Windows.Forms.Screen]::AllScreens | ForEach-Object { @{primary=$_.Primary;bounds=$_.Bounds.ToString();working_area=$_.WorkingArea.ToString()} })
$hardware | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $PSScriptRoot 'hardware.json')
if (Test-Path -LiteralPath $osCsv) { throw 'Measurement output exists; do not overwrite evidence.' }
$app = Start-Process -FilePath (Get-Command Godot_v4.7.2-stable_win64.exe).Source -WorkingDirectory $release -ArgumentList @('--path',(Join-Path $PSScriptRoot '.work/source'),'--log-file',(Join-Path $PSScriptRoot 'runtime.log')) -WindowStyle Hidden -PassThru -RedirectStandardOutput (Join-Path $PSScriptRoot 'runtime-stdout.log') -RedirectStandardError (Join-Path $PSScriptRoot 'runtime-stderr.log')
@{pid=$app.Id;start_utc=[DateTime]::UtcNow.ToString('o')} | ConvertTo-Json | Set-Content (Join-Path $PSScriptRoot 'running.json')
$clock=[Diagnostics.Stopwatch]::StartNew()
$cores=[int]$hardware.cpu.NumberOfLogicalProcessors
$prevCpu=0.0
$prevTime=0.0
$counter=0
$gpuError=$null
try {
    while ($clock.Elapsed.TotalSeconds -lt $TimeoutSeconds) {
        $app.Refresh()
        if ($app.HasExited) { break }
        $seconds=$clock.Elapsed.TotalSeconds
        $cpu=$app.TotalProcessorTime.TotalSeconds
        $pct=if ($seconds -gt $prevTime) {100*($cpu-$prevCpu)/(($seconds-$prevTime)*$cores)} else {0}
        $privateWs=$null
        $gpuUtil=$null
        $gpuDedicated=$null
        $gpuShared=$null
        if (($counter % 5) -eq 0) {
            $raw=Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -Filter ('IDProcess='+$app.Id) -ErrorAction SilentlyContinue
            if ($raw) { $privateWs=$raw.WorkingSetPrivate }
            try {
                $engines=@(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction Stop | Where-Object Name -Like ('pid_'+$app.Id+'_*'))
                if ($engines.Count) { $gpuUtil=($engines | Measure-Object UtilizationPercentage -Maximum).Maximum }
                $mem=@(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUProcessMemory -ErrorAction Stop | Where-Object Name -Like ('pid_'+$app.Id+'_*'))
                if ($mem.Count) { $gpuDedicated=($mem | Measure-Object DedicatedUsage -Sum).Sum; $gpuShared=($mem | Measure-Object SharedUsage -Sum).Sum }
            } catch { $gpuError=$_.Exception.Message }
        }
        [pscustomobject]@{utc=[DateTime]::UtcNow.ToString('o');elapsed_sec=[math]::Round($seconds,3);cpu_total_sec=$cpu;cpu_machine_pct=[math]::Round($pct,4);private_bytes=$app.PrivateMemorySize64;working_set_bytes=$app.WorkingSet64;private_working_set_bytes=$privateWs;peak_working_set_bytes=$app.PeakWorkingSet64;gpu_busiest_engine_pct=$gpuUtil;gpu_dedicated_bytes=$gpuDedicated;gpu_shared_bytes=$gpuShared;window_handle=$app.MainWindowHandle.ToInt64()} | Export-Csv -LiteralPath $osCsv -NoTypeInformation -Append
        $prevCpu=$cpu
        $prevTime=$seconds
        if (($counter % 30) -eq 0) { Write-Output ('Baseline '+[math]::Round($seconds)+'s; private '+[math]::Round($app.PrivateMemorySize64/1MB,1)+' MiB; CPU '+[math]::Round($pct,2)+'%') }
        $counter++
        Start-Sleep -Milliseconds 1000
    }
    $app.Refresh()
    $completed=$app.HasExited
    $probeComplete=Test-Path -LiteralPath (Join-Path $PSScriptRoot 'runtime.log')
    if($probeComplete){$probeComplete=Select-String -LiteralPath (Join-Path $PSScriptRoot 'runtime.log') -SimpleMatch 'PHASE0_COMPLETE' -Quiet}
    @{completed=($completed -and $probeComplete);process_exited=$completed;probe_complete=$probeComplete;elapsed_sec=$clock.Elapsed.TotalSeconds;exit_code=$(if($completed){$app.ExitCode}else{$null});gpu_counter_error=$gpuError} | ConvertTo-Json | Set-Content (Join-Path $PSScriptRoot 'measurement-status.json')
} finally {
    $app.Refresh()
    if (-not $app.HasExited) { Stop-Process -Id $app.Id }
}
Get-Content (Join-Path $PSScriptRoot 'measurement-status.json')
