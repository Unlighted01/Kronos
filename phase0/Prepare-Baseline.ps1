param([string]$RepoRoot = (Split-Path -Parent $PSScriptRoot))
$ErrorActionPreference = 'Stop'
$RepoRoot = (Resolve-Path -LiteralPath $RepoRoot).Path
$out = Join-Path $RepoRoot 'phase0'
$work = Join-Path $out '.work'
$snapshot = Join-Path $work 'source'
if (Test-Path -LiteralPath $snapshot) { throw 'Snapshot already exists; inspect it before preparing again.' }
New-Item -ItemType Directory -Path $snapshot -Force | Out-Null
Add-Type -AssemblyName System.IO.Compression.FileSystem
$archivePath = Join-Path $RepoRoot 'assets.zip'
$archive = [IO.Compression.ZipFile]::OpenRead($archivePath)
$manifest = foreach ($entry in $archive.Entries) {
    if ($entry.Name -eq '') { continue }
    $stream = $entry.Open()
    try {
        $sha = [Security.Cryptography.SHA256]::Create()
        $hash = [Convert]::ToHexString($sha.ComputeHash($stream))
        $sha.Dispose()
    } finally { $stream.Dispose() }
    [pscustomobject]@{Source='assets.zip'; Path=$entry.FullName; Bytes=$entry.Length; SHA256=$hash}
}
$manifest | Export-Csv (Join-Path $out 'asset-archive-manifest.csv') -NoTypeInformation
$local = foreach ($file in Get-ChildItem -LiteralPath (Join-Path $RepoRoot 'kronos-godot/assets') -Recurse -File) {
    [pscustomobject]@{Path=[IO.Path]::GetRelativePath($RepoRoot,$file.FullName); Bytes=$file.Length; SHA256=(Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash}
}
$local | Export-Csv (Join-Path $out 'local-asset-manifest.csv') -NoTypeInformation
$source = Join-Path $RepoRoot 'kronos-godot'
foreach ($name in @('scenes','scripts','data','themes','bin')) { Copy-Item -LiteralPath (Join-Path $source $name) -Destination $snapshot -Recurse }
foreach ($name in @('project.godot','icon.png')) { Copy-Item -LiteralPath (Join-Path $source $name) -Destination $snapshot }
foreach ($entry in $archive.Entries) {
    $target = [IO.Path]::GetFullPath((Join-Path $snapshot $entry.FullName))
    if (-not $target.StartsWith($snapshot + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Archive entry escapes snapshot.' }
    if ($entry.Name -eq '') { New-Item -ItemType Directory -Path $target -Force | Out-Null; continue }
    New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$target,$true)
}
$archive.Dispose()
$configPath = Join-Path $snapshot 'project.godot'
$config = Get-Content -LiteralPath $configPath -Raw
$config = $config.Replace('config/name="Kronos"','config/name="Kronos_Phase0_20261201"')
[IO.File]::WriteAllText($configPath,$config)
$release = Join-Path $work 'release'
New-Item -ItemType Directory -Path $release -Force | Out-Null
$zip = [IO.Compression.ZipFile]::OpenRead((Join-Path $RepoRoot 'release/Kronos-v1.0-Windows.zip'))
foreach ($entry in $zip.Entries) {
    if ($entry.Name -notin @('Kronos.exe','kronos_pinner.exe')) { continue }
    $target = [IO.Path]::GetFullPath((Join-Path $release $entry.FullName))
    if (-not $target.StartsWith($release + [IO.Path]::DirectorySeparatorChar,[StringComparison]::OrdinalIgnoreCase)) { throw 'Release entry escapes work directory.' }
    New-Item -ItemType Directory -Path (Split-Path -Parent $target) -Force | Out-Null
    [IO.Compression.ZipFileExtensions]::ExtractToFile($entry,$target,$true)
}
$zip.Dispose()
$preset = @'
[preset.0]
name="Phase0 Windows"
platform="Windows Desktop"
runnable=true
export_filter="all_resources"
include_filter="bin/*.exe"
exclude_filter=""
export_path=""
[preset.0.options]
binary_format/architecture="x86_64"
binary_format/embed_pck=false
texture_format/s3tc_bptc=true
texture_format/etc2_astc=false
'@
[IO.File]::WriteAllText((Join-Path $snapshot 'export_presets.cfg'),$preset)
$code = foreach ($file in Get-ChildItem -LiteralPath $source -Recurse -File | Where-Object { $_.Extension -in @('.gd','.tscn','.tres','.cpp','.py') -and $_.FullName -notmatch '[\\/]\.godot[\\/]|[\\/]assets[\\/]' }) {
    [pscustomobject]@{Path=[IO.Path]::GetRelativePath($RepoRoot,$file.FullName); Lines=(Get-Content -LiteralPath $file.FullName).Count; SHA256=(Get-FileHash -LiteralPath $file.FullName).Hash}
}
$code | Export-Csv (Join-Path $out 'code-manifest.csv') -NoTypeInformation
[pscustomobject]@{ArchiveFiles=$manifest.Count;ArchivePNG=@($manifest | Where-Object Path -Like '*.png').Count;LocalFiles=$local.Count;LocalPNG=@($local | Where-Object Path -Like '*.png').Count;Snapshot=$snapshot;Release=$release;SourceCommit=(git -C $RepoRoot rev-parse HEAD)} | ConvertTo-Json | Set-Content (Join-Path $out 'preparation.json')
Get-Content (Join-Path $out 'preparation.json')
