# Launch only the verified M4-A Step 6 archive against a fresh profile.
$ErrorActionPreference = 'Stop'
$zip = Join-Path $PSScriptRoot '../../release/M4-A-Step6-Compact/Kronos-RPG-Windows.zip'
if ((Get-FileHash -LiteralPath $zip).Hash -ne '18F12562ADA75229A5A142CC8217D5A77BEA257C2F60C5843C842D31395EB549') {
    throw 'Step 6 archive changed. Repeat verification first.'
}
$testRoot = Join-Path $env:TEMP ('kronos-test-' + [guid]::NewGuid().ToString('N'))
Expand-Archive -LiteralPath $zip -DestinationPath $testRoot
Write-Output "Isolated test folder $testRoot"
Write-Output 'Choose Portal, then Depart Expedition. Hide during farming and restore from the Kronos tray icon.'
Write-Output 'Press R during the expedition. Hide with enemies visible and choose Show Kronos in the tray. Check that combat resumes. Quit with Ctrl+Q.'
$log = Join-Path $testRoot 'manual.log'
$profile = Join-Path $testRoot 'profile'
$game = Start-Process -FilePath (Join-Path $testRoot 'Kronos.exe') -ArgumentList @('--log-file',('"' + $log + '"'),'--',('"--profile-root=' + $profile + '"')) -PassThru -Wait
if ($game.ExitCode -ne 0 -or (Test-Path "$profile\session.lock") -or !(Test-Path "$profile\state.json") -or (Select-String -LiteralPath $log -Pattern 'ERROR:')) {
    throw "Review the isolated session in $testRoot"
}
Write-Output 'Clean exit. Record the two visual restore observations separately.'
