param([switch]$Benchmark,[switch]$Test,[string]$Engine='')
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
if(-not $Engine){$Engine=(Get-Command Godot_v4.7.2-stable_win64_console.exe).Source}
$version=(& $Engine --version | Out-String).Trim()
if(-not $version.StartsWith('4.7.2.stable.')){throw ('Expected Godot 4.7.2 stable; found '+$version)}
$project=Join-Path $repo 'kronos-game'
& $Engine --headless --editor --path $project --import *> (Join-Path $PSScriptRoot 'import.log')
if($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath (Join-Path $PSScriptRoot 'import.log') -Pattern '^ERROR:|^SCRIPT ERROR:|Parse Error' -Quiet)){throw 'Import failed; see phase7/import.log'}
if($Test){
    foreach($fps in @(15,30,60)){
        & $Engine --headless --fixed-fps $fps --path $project --script res://verification/PhysicsTests.gd -- ('--test-output='+(Join-Path $PSScriptRoot ('physics-'+$fps+'.json'))) *> (Join-Path $PSScriptRoot ('physics-'+$fps+'.log'))
        if($LASTEXITCODE -ne 0){throw ('Physics tests failed at '+$fps+' FPS')}
    }
    foreach($suite in @('RoomSoakTests','RoomInputTests')){
        $resultName=if($suite -eq 'RoomSoakTests'){'room-soak'}else{'room-input-tests'}
        & $Engine --headless --fixed-fps 30 --path $project --script ('res://verification/'+$suite+'.gd') -- ('--test-output='+(Join-Path $PSScriptRoot ($resultName+'.json'))) *> (Join-Path $PSScriptRoot ($resultName+'.log'))
        if($LASTEXITCODE -ne 0){throw ($suite+' failed')}
    }
    $testRoot=Join-Path $PSScriptRoot ('.work/tests/'+[Guid]::NewGuid().ToString('N'))
    New-Item -ItemType Directory -Path $testRoot -Force | Out-Null
    & $Engine --headless --fixed-fps 30 --path $project --script res://verification/ExplorationTests.gd -- ('--test-root='+(Join-Path $testRoot 'exploration')) ('--test-output='+(Join-Path $PSScriptRoot 'exploration-tests.json')) *> (Join-Path $PSScriptRoot 'exploration-tests.log')
    if($LASTEXITCODE -ne 0){throw 'Exploration tests failed'}
    & $Engine --headless --fixed-fps 30 --path $project --script res://verification/WoodlandTests.gd -- ('--test-output='+(Join-Path $PSScriptRoot 'woodland-tests.json')) *> (Join-Path $PSScriptRoot 'woodland-tests.log')
    if($LASTEXITCODE -ne 0){throw 'Woodland tests failed'}
    & $Engine --headless --path $project --script res://verification/CostumeTests.gd -- ('--test-root='+(Join-Path $testRoot 'wardrobe')) ('--test-output='+(Join-Path $PSScriptRoot 'costume-tests.json')) *> (Join-Path $PSScriptRoot 'costume-tests.log')
    if($LASTEXITCODE -ne 0){throw 'Costume tests failed'}
    & $Engine --headless --path $project --script res://verification/CareLedgerTests.gd -- ('--test-root='+(Join-Path $testRoot 'care-ledger')) ('--test-output='+(Join-Path $PSScriptRoot 'ledger-tests.json')) *> (Join-Path $PSScriptRoot 'ledger-tests.log')
    if($LASTEXITCODE -ne 0){throw 'Care ledger tests failed'}
    foreach($fps in @(15,30,60)){
        & $Engine --headless --fixed-fps $fps --path $project --script res://verification/CareFlowTests.gd -- ('--test-output='+(Join-Path $PSScriptRoot ('care-flow-'+$fps+'.json'))) *> (Join-Path $PSScriptRoot ('care-flow-'+$fps+'.log'))
        if($LASTEXITCODE -ne 0){throw ('Care flow tests failed at '+$fps+' FPS')}
        & $Engine --headless --fixed-fps $fps --path $project --script res://verification/CareReachabilityTests.gd -- ('--test-output='+(Join-Path $PSScriptRoot ('care-reach-'+$fps+'.json'))) *> (Join-Path $PSScriptRoot ('care-reach-'+$fps+'.log'))
        if($LASTEXITCODE -ne 0){throw ('Care reachability failed at '+$fps+' FPS')}
    }
    & $Engine --headless --path $project --script res://verification/CoreTests.gd -- ('--test-root='+$testRoot) *> (Join-Path $PSScriptRoot 'core-tests.log')
    if($LASTEXITCODE -ne 0){Get-Content (Join-Path $PSScriptRoot 'core-tests.log');throw 'Core tests failed.'}
    Copy-Item -LiteralPath (Join-Path $testRoot 'results.json') -Destination (Join-Path $PSScriptRoot 'core-test-results.json') -Force
    & $Engine --headless --path $project --script res://verification/ShibaTests.gd -- ('--test-output='+(Join-Path $PSScriptRoot 'shiba-tests.json')) *> (Join-Path $PSScriptRoot 'shiba-tests.log')
    if($LASTEXITCODE -ne 0){Get-Content (Join-Path $PSScriptRoot 'shiba-tests.log');throw 'Shiba tests failed.'}
    & $Engine --headless --path $project --script res://verification/GalleryTests.gd -- ('--test-output='+(Join-Path $PSScriptRoot 'gallery-tests.json')) *> (Join-Path $PSScriptRoot 'gallery-tests.log')
    if($LASTEXITCODE -ne 0){Get-Content (Join-Path $PSScriptRoot 'gallery-tests.log');throw 'Gallery tests failed.'}
}
$targets=@(@{name='Windows Release';dir=(Join-Path $repo 'release/game-only-phase7');log='export-release.log'})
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
@{engine=$version;branch=(git -C $repo branch --show-current);built_utc=[DateTime]::UtcNow.ToString('o');art='Storybook Home arch/fern512x256; shared Shiba/care/costumes; no mipmaps, no terrain';files=@($built)} | ConvertTo-Json -Depth 4 | Set-Content (Join-Path $PSScriptRoot 'build-manifest.json')
$built | ConvertTo-Json








