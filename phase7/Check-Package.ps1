$ErrorActionPreference='Stop'
$repo=Split-Path -Parent $PSScriptRoot
$packPath=Join-Path $repo 'release/game-only-phase7/Kronos.pck'
$stream=[IO.File]::OpenRead($packPath)
$reader=[IO.BinaryReader]::new($stream)
try {
    if($reader.ReadUInt32() -ne 0x43504447 -or $reader.ReadUInt32() -ne 4){throw 'Unexpected pack header'}
    $stream.Position=32
    $directoryOffset=$reader.ReadUInt64()
    if($directoryOffset -ge $stream.Length){throw 'Invalid directory offset'}
    $stream.Position=$directoryOffset
    $entryCount=$reader.ReadUInt32()
    $entries=@(for($index=0;$index -lt $entryCount;$index++){
        $pathLength=$reader.ReadUInt32()
        if($pathLength -gt 4096){throw 'Invalid pack path'}
        $path=[Text.Encoding]::UTF8.GetString($reader.ReadBytes($pathLength)).TrimEnd([char]0)
        $offset=$reader.ReadUInt64()
        $length=$reader.ReadUInt64()
        $null=$reader.ReadBytes(16)
        $flags=$reader.ReadUInt32()
        [pscustomobject]@{path=$path;bytes=$length;flags=$flags}
    })
}finally{$stream.Dispose()}
$hasVerification=@($entries | Where-Object path -Match '(^|/)verification/').Count -gt 0
$hasCare=@($entries | Where-Object path -EQ 'content/care/props.json').Count -eq 1
$hasShiba=@($entries | Where-Object path -EQ 'content/shiba/frames.json').Count -eq 1
$hasCostumes=@($entries | Where-Object path -EQ 'content/costumes/frames.json').Count -eq 1
$hasHome=@($entries | Where-Object path -EQ 'content/rooms/home-flat.json').Count -eq 1
$hasRooms=@($entries | Where-Object path -EQ 'content/rooms/frames.json').Count -eq 1
if(-not $hasHome -or -not $hasRooms -or $hasVerification -or -not $hasCare -or -not $hasShiba -or -not $hasCostumes){throw 'Player pack content gate failed'}
$entries | Export-Csv (Join-Path $PSScriptRoot 'player-pack-entries.csv') -NoTypeInformation
@{player_pack_bytes=(Get-Item -LiteralPath $packPath).Length;player_pack_sha256=(Get-FileHash -LiteralPath $packPath).Hash;player_contains_verification=$hasVerification;player_contains_care_manifest=$hasCare;player_contains_room_manifest=$hasRooms;player_contains_home_manifest=$hasHome;player_contains_shiba_manifest=$hasShiba;entries=$entryCount} | ConvertTo-Json | Set-Content (Join-Path $PSScriptRoot 'package-checks.json')
Get-Content (Join-Path $PSScriptRoot 'package-checks.json')

