param([string]$Engine='')
$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
if(-not $Engine){$Engine=(Get-Command Godot_v4.7.2-stable_win64_console.exe).Source}
if(-not ((& $Engine --version | Out-String).Trim().StartsWith('4.7.2.stable.'))){throw 'Godot 4.7.2 stable required'}
$source=Join-Path $repo 'kronos-game'
$staging=Join-Path $PSScriptRoot ('.work/gallery-project-'+[Guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path $staging -Force | Out-Null
Get-ChildItem -LiteralPath $source -Force | Where-Object Name -NE '.godot' | ForEach-Object {Copy-Item -LiteralPath $_.FullName -Destination $staging -Recurse}
$configPath=Join-Path $staging 'project.godot'
$config=Get-Content -LiteralPath $configPath -Raw
$config.Replace('run/main_scene="res://main.tscn"','run/main_scene="res://pet/gallery.tscn"').Replace('config/name="KronosGame"','config/name="KronosShibaGallery"') | Set-Content -LiteralPath $configPath
& $Engine --headless --editor --path $staging --import *> (Join-Path $PSScriptRoot 'gallery-import.log')
if($LASTEXITCODE -ne 0){throw 'Gallery staging import failed'}
$destination=Join-Path $repo 'release/shiba-gallery'
New-Item -ItemType Directory -Path $destination -Force | Out-Null
$exe=Join-Path $destination 'KronosGallery.exe'
$log=Join-Path $PSScriptRoot 'gallery-export.log'
& $Engine --headless --path $staging --export-release 'Windows Release' $exe *> $log
if($LASTEXITCODE -ne 0 -or (Select-String -LiteralPath $log -Pattern '^ERROR:|^SCRIPT ERROR:|Parse Error' -Quiet)){throw 'Gallery export failed'}
$files=@(Get-ChildItem -LiteralPath $destination -File | ForEach-Object {[pscustomobject]@{file=$_.FullName;bytes=$_.Length;sha256=(Get-FileHash -LiteralPath $_.FullName).Hash}})
@{engine='4.7.2 stable release';source_project=$source;staged_project=$staging;main_scene='res://pet/gallery.tscn';game_source_unchanged=$true;files=$files;built_utc=[DateTime]::UtcNow.ToString('o')} | ConvertTo-Json -Depth 6 | Set-Content (Join-Path $PSScriptRoot 'gallery-build-manifest.json')
Write-Output $exe
