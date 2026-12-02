param([ValidateSet('capture','benchmark','restart-save','restart-resume','offline-save','offline-resume')][string]$Stage='benchmark',[ValidatePattern('^$|^[a-z0-9-]+$')][string]$ProfileName='',[int]$TimeoutSeconds=900,[ValidateRange(30,300)][int]$SampleSeconds=60,[ValidatePattern('^$|^[a-z0-9-]+$')][string]$RunName='')
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$label=if($RunName){$RunName}else{'room-release'}
$out=Join-Path $PSScriptRoot $label
if(Test-Path -LiteralPath $out){throw 'Use a new output directory; do not overwrite benchmark evidence.'}
New-Item -ItemType Directory -Path $out -Force | Out-Null
$exe=Join-Path $PSScriptRoot '.work/benchmark/Kronos.exe'
$profile=Join-Path $PSScriptRoot ('.work/profiles/'+$(if($ProfileName){$ProfileName}else{$label}))
$hardware=@{
    captured_utc=[DateTime]::UtcNow.ToString('o');source_commit=(git -C $repo rev-parse HEAD)
    cpu=(Get-CimInstance Win32_Processor | Select-Object Name,NumberOfCores,NumberOfLogicalProcessors)
    computer=(Get-CimInstance Win32_ComputerSystem | Select-Object TotalPhysicalMemory)
    gpu=@(Get-CimInstance Win32_VideoController | Select-Object Name,DriverVersion,CurrentHorizontalResolution,CurrentVerticalResolution,CurrentRefreshRate)
    os=(Get-CimInstance Win32_OperatingSystem | Select-Object Caption,Version,BuildNumber)
    power_scheme=(powercfg /getactivescheme)
    runtime_sha256=(Get-FileHash -LiteralPath $exe).Hash
    pack_sha256=(Get-FileHash -LiteralPath (Join-Path (Split-Path -Parent $exe) 'Kronos.pck')).Hash
    runtime_kind='Official Godot 4.7.2 Windows x86_64 release, flat-ground transparent woodland Home visual benchmark. Same production gameplay files as player export; instrumentation adds overhead.'
}
$hardware | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $out 'hardware.json')
$argsList=@('--log-file',(Join-Path $out 'runtime.log'),'--',('--profile-root='+$profile),('--phase7-probe='+$out),('--phase7-sample='+$SampleSeconds),('--phase7-stage='+$Stage))
$start=[Diagnostics.ProcessStartInfo]::new($exe)
$start.WorkingDirectory=Split-Path -Parent $exe
$start.UseShellExecute=$false
$start.CreateNoWindow=$true
$start.WindowStyle=[Diagnostics.ProcessWindowStyle]::Hidden
foreach($arg in $argsList){[void]$start.ArgumentList.Add($arg)}
$app=[Diagnostics.Process]::Start($start)
@{pid=$app.Id;profile=$profile} | ConvertTo-Json | Set-Content (Join-Path $out 'running.json')
Add-Type -TypeDefinition @'
using System; using System.Runtime.InteropServices;
public static class ReleaseWindowRead {
 [DllImport("user32.dll")] public static extern uint GetDpiForWindow(IntPtr h);
 [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr h);
 [DllImport("user32.dll", EntryPoint="GetWindowLongW")] public static extern int GetWindowLong(IntPtr h,int index);
}
'@
$clock=[Diagnostics.Stopwatch]::StartNew()
$cores=[int]$hardware.cpu.NumberOfLogicalProcessors
$prevCpu=0.0;$prevTime=0.0;$counter=0;$gpuError=$null
try {
    while($clock.Elapsed.TotalSeconds -lt $TimeoutSeconds) {
        $app.Refresh()
        if($app.HasExited){break}
        $time=$clock.Elapsed.TotalSeconds;$cpu=$app.TotalProcessorTime.TotalSeconds
        $pct=if($counter -gt 0 -and $time -gt $prevTime){100*($cpu-$prevCpu)/(($time-$prevTime)*$cores)}else{$null}
        $privateWs=$null;$gpu=$null;$dedicated=$null;$shared=$null
        if(($counter % 5) -eq 0) {
            $raw=Get-CimInstance Win32_PerfFormattedData_PerfProc_Process -Filter ('IDProcess='+$app.Id) -ErrorAction SilentlyContinue
            if($raw){$privateWs=$raw.WorkingSetPrivate}
            try {
                $engines=@(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUEngine -ErrorAction Stop | Where-Object Name -Like ('pid_'+$app.Id+'_*'))
                if($engines.Count){$gpu=($engines | Measure-Object UtilizationPercentage -Maximum).Maximum}
                $memory=@(Get-CimInstance Win32_PerfFormattedData_GPUPerformanceCounters_GPUProcessMemory -ErrorAction Stop | Where-Object Name -Like ('pid_'+$app.Id+'_*'))
                if($memory.Count){$dedicated=($memory | Measure-Object DedicatedUsage -Sum).Sum;$shared=($memory | Measure-Object SharedUsage -Sum).Sum}
            }catch{$gpuError=$_.Exception.Message}
        }
        $handle=[IntPtr]::Zero
		$expectedPin=$null
        $enginePath=Join-Path $out 'engine-samples.csv'
        if(Test-Path -LiteralPath $enginePath){$lastLine=Get-Content -LiteralPath $enginePath -Tail 1;if($lastLine){$last=$lastLine.Split(',');if($last.Count -gt 18 -and $last[18] -match '^\d+$'){$handle=[IntPtr][long]$last[18]};if($last.Count -gt 22){$expectedPin=$last[22]}}}
        [pscustomobject]@{utc=[DateTime]::UtcNow.ToString('o');elapsed_sec=[math]::Round($time,3);cpu_total_sec=$cpu;cpu_machine_pct=$(if($null -ne $pct){[math]::Round($pct,4)}else{$null});private_bytes=$app.PrivateMemorySize64;working_set_bytes=$app.WorkingSet64;private_working_set_bytes=$privateWs;gpu_busiest_engine_pct=$gpu;gpu_dedicated_bytes=$dedicated;gpu_shared_bytes=$shared;native_handle=$handle.ToInt64();native_visible=$(if($handle -ne [IntPtr]::Zero){[ReleaseWindowRead]::IsWindowVisible($handle)}else{$false});native_topmost=$(if($handle -ne [IntPtr]::Zero){([ReleaseWindowRead]::GetWindowLong($handle,-20) -band 8) -ne 0}else{$false});dpi=$(if($handle -ne [IntPtr]::Zero){[ReleaseWindowRead]::GetDpiForWindow($handle)}else{0});pinned_requested=$expectedPin} | Export-Csv -LiteralPath (Join-Path $out 'process-samples.csv') -Append -NoTypeInformation
        $prevCpu=$cpu;$prevTime=$time
        if(($counter % 30) -eq 0){Write-Output ('Release '+[math]::Round($time)+'s; private '+[math]::Round($app.PrivateMemorySize64/1MB,1)+' MiB; CPU '+[math]::Round($pct,2)+'%')}
        $counter++
        Start-Sleep -Milliseconds 1000
    }
    $app.Refresh()
    $resultsPath=Join-Path $out 'integration-results.json'
    $completed=$false
    if(Test-Path -LiteralPath $resultsPath){$results=Get-Content -LiteralPath $resultsPath -Raw | ConvertFrom-Json;$completed=$results.failed -eq 0}
    @{completed=($app.HasExited -and $completed);process_exited=$app.HasExited;exit_code=$(if($app.HasExited){$app.ExitCode}else{$null});elapsed_sec=$clock.Elapsed.TotalSeconds;gpu_counter_error=$gpuError} | ConvertTo-Json | Set-Content (Join-Path $out 'status.json')
}finally{$app.Refresh();if(-not $app.HasExited){Stop-Process -Id $app.Id}}
Get-Content (Join-Path $out 'status.json')





