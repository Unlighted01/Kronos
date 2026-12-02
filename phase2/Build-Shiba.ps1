param([switch]$Benchmark,[switch]$Test,[string]$Engine='')
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
if(-not $Engine){$Engine=(Get-Command Godot_v4.7.2-stable_win64_console.exe).Source}
$version=(& $Engine --version | Out-String).Trim()
if(-not $version.StartsWith('4.7.2.stable.')){throw ('Expected Godot 4.7.2 stable; found '+$version)}
$project=Join-Path $repo 'kronos-game'
& $Engine --headless --editor --path $project --import *> (Join-Path $PSScriptRoot 'import.log')
if($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath (Join-Path $PSScriptRoot 'import.log') -Pattern '^ERROR:|^SCRIPT ERROR:|Parse Error' -Quiet)){throw 'Import failed; see phase2/import.log'}
if($Test){
    $testRoot=Join-Path $PSScriptRoot ('.work/tests/'+[Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $testRoot -Force | Out-Null
    & $Engine --headless --path $project --script res://verification/CoreTests.gd -- ('--test-root='+$testRoot) *> (Join-Path $PSScriptRoot 'core-tests.log')
    if($LASTEXITCODE -ne 0){Get-Content (Join-Path $PSScriptRoot 'core-tests.log');throw 'Core tests failed.'}
    Copy-Item -LiteralPath (Join-Path $testRoot 'results.json') -Destination (Join-Path $PSScriptRoot 'core-test-results.json') -Force
    & $Engine --headless --path $project --script res://verification/ShibaTests.gd -- ('--test-output='+(Join-Path $PSScriptRoot 'shiba-tests.json')) *> (Join-Path $PSScriptRoot 'shiba-tests.log')
    if($LASTEXITCODE -ne 0){Get-Content (Join-Path $PSScriptRoot 'shiba-tests.log');throw 'Shiba tests failed.'}
    & $Engine --headless --path $project --script res://verification/GalleryTests.gd -- ('--test-output='+(Join-Path $PSScriptRoot 'gallery-tests.json')) *> (Join-Path $PSScriptRoot 'gallery-tests.log')
    if($LASTEXITCODE -ne 0){Get-Content (Join-Path $PSScriptRoot 'gallery-tests.log');throw 'Gallery tests failed.'}
}
$targets=@(@{name='Windows Release';dir=(Join-Path $repo 'release/game-only-phase2');log='export-release.log'})
if($Benchmark){$targets+=@{name='Windows Benchmark';dir=(Join-Path $PSScriptRoot '.work/benchmark');log='export-benchmark.log'}}
$built=foreach($target in $targets){
    New-Item -ItemType Directory -Path $target.dir -Force | Out-Null
    $log=Join-Path $PSScriptRoot $target.log
    & $Engine --headless --path $project --export-release $target.name (Join-Path $target.dir 'Kronos.exe') *> $log
    if($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $log -Pattern '^ERROR:|^SCRIPT ERROR:|Parse Error' -Quiet)){Get-Content $log -Tail 30;throw ('Export failed: '+$target.name)}
    foreach($name in @('Kronos.exe','Kronos.pck')){
        $file=Join-Path $target.dir $name
        [pscustomobject]@{preset=$target.name;file=$file;bytes=(Get-Item -LiteralPath $file).Length;sha256=(Get-FileHash -LiteralPath $file).Hash}
    }
}
@{engine=$version;branch=(git -C $repo branch --show-current);built_utc=[DateTime]::UtcNow.ToString('o');art='Three new storybook Shiba atlases; bounded imports and authored animation metadata';files=@($built)} | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $PSScriptRoot 'build-manifest.json')
$built | ConvertTo-Json

