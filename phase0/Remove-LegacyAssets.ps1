param([switch]$Execute)
$ErrorActionPreference='Stop'
$repo=(Resolve-Path -LiteralPath (Split-Path -Parent $PSScriptRoot)).Path
$names=@(
    'assets.zip',
    'release/Kronos-v1.0-Windows.zip',
    'kronos-godot/assets',
    'kronos-godot/.godot',
    'kronos-godot/icon.png',
    'kronos-godot/icon.png.import',
    'kronos-godot/tests/companion_showcase_preview.png',
    'kronos-godot/tests/companion_showcase_preview.png.import',
    'kronos-godot/themes/pixel_theme.tres',
    'kronos-godot/data/PetFrameAnchors.gd',
    'kronos-godot/data/pet_frame_anchors.json',
    'phase0/.work'
)
$targets=foreach($name in $names) {
    $absolute=[IO.Path]::GetFullPath((Join-Path $repo $name))
    if(-not $absolute.StartsWith($repo+[IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) {throw "Target escapes repository: $absolute"}
    if(Test-Path -LiteralPath $absolute) {
        $item=Get-Item -LiteralPath $absolute -Force
        if($item.Attributes -band [IO.FileAttributes]::ReparsePoint) {throw "Refusing reparse point: $absolute"}
        if($item.PSIsContainer) {
            $links=@(Get-ChildItem -LiteralPath $absolute -Recurse -Force | Where-Object { $_.Attributes -band [IO.FileAttributes]::ReparsePoint })
            if($links.Count) {throw "Refusing linked child under $absolute"}
        }
        [pscustomobject]@{Relative=$name;Absolute=$absolute;Directory=$item.PSIsContainer}
    }
}
$manifest=foreach($target in $targets) {
    $files=if($target.Directory){Get-ChildItem -LiteralPath $target.Absolute -Recurse -Force -File}else{Get-Item -LiteralPath $target.Absolute}
    foreach($file in $files) {
        [pscustomobject]@{Path=[IO.Path]::GetRelativePath($repo,$file.FullName);Bytes=$file.Length;SHA256=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash}
    }
}
if(-not $Execute) {
    $targets | Select-Object Relative,Directory | ConvertTo-Json
    'Planned removal files: '+@($manifest).Count
    return
}
$status=Get-Content (Join-Path $PSScriptRoot 'measurement-status.json') -Raw | ConvertFrom-Json
if(-not $status.completed -or $status.exit_code -ne 0) {throw 'The accepted measurement has not finished successfully.'}
if(-not (Select-String -LiteralPath (Join-Path $PSScriptRoot 'runtime.log') -SimpleMatch 'PHASE0_COMPLETE' -Quiet)) {throw 'Benchmark probe did not complete all modes.'}
$summary=Get-Content (Join-Path $PSScriptRoot 'baseline-summary.json') -Raw | ConvertFrom-Json
if(@($summary.modes).Count -ne 3) {throw 'All three mode summaries are required.'}
if(@($summary.modes | Where-Object {-not $_.state_validation_pass -or $_.engine_sample_span_sec -lt 290}).Count) {throw 'Measurement duration or actual window state failed validation.'}
$manifest | Export-Csv (Join-Path $PSScriptRoot 'removed-assets-manifest.csv') -NoTypeInformation
foreach($target in $targets) {
    # Absolute paths have been resolved, bounded and checked for links above.
    Remove-Item -LiteralPath $target.Absolute -Recurse -Force
}
$remaining=@($names | Where-Object {Test-Path -LiteralPath (Join-Path $repo $_)})
if($remaining.Count) {throw ('Removal incomplete: '+($remaining -join ', '))}
@{removed_files=@($manifest).Count;removed_bytes=($manifest | Measure-Object Bytes -Sum).Sum;verified_absent=$names;completed_utc=[DateTime]::UtcNow.ToString('o')} | ConvertTo-Json -Depth 3 | Set-Content (Join-Path $PSScriptRoot 'asset-removal-result.json')
Get-Content (Join-Path $PSScriptRoot 'asset-removal-result.json')
