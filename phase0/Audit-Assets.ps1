$ErrorActionPreference='Stop'
$root=Join-Path $PSScriptRoot '.work/source/assets'
Add-Type -AssemblyName System.Drawing
$rows=foreach($file in Get-ChildItem -LiteralPath $root -Recurse -File -Filter '*.png') {
    $relative=[IO.Path]::GetRelativePath($root,$file.FullName).Replace('\','/')
    $parts=$relative.Split('/')
    $bitmap=[Drawing.Bitmap]::new($file.FullName)
    try {
        $cornerAlpha=@($bitmap.GetPixel(0,0).A,$bitmap.GetPixel($bitmap.Width-1,0).A,$bitmap.GetPixel(0,$bitmap.Height-1).A,$bitmap.GetPixel($bitmap.Width-1,$bitmap.Height-1).A)
        [pscustomobject]@{Path=$relative;Category=$parts[1];Family=$(if($parts.Length -gt 3){$parts[2]}else{''});Width=$bitmap.Width;Height=$bitmap.Height;Bytes=$file.Length;RGBA8BaseBytes=($bitmap.Width*$bitmap.Height*4);OpaqueCorners=@($cornerAlpha | Where-Object {$_ -eq 255}).Count;Variant=($file.BaseName -match '_hires|_preview|^test_');SHA256=(Get-FileHash -LiteralPath $file.FullName).Hash;Disposition='DELETE; create entirely new art'}
    } finally { $bitmap.Dispose() }
}
$rows | Export-Csv (Join-Path $PSScriptRoot 'asset-details.csv') -NoTypeInformation
$summary=@{
    png_count=$rows.Count
    png_bytes=($rows | Measure-Object Bytes -Sum).Sum
    rgba8_base_bytes=($rows | Measure-Object RGBA8BaseBytes -Sum).Sum
    note='RGBA8 estimate is base-level pixel payload only, not runtime memory; excludes mipmaps, compression, driver allocations and node overhead. Opaque corners are diagnostic, not proof of an unwanted background.'
    categories=@($rows | Group-Object Category | ForEach-Object {@{category=$_.Name;count=$_.Count;bytes=($_.Group | Measure-Object Bytes -Sum).Sum}})
    sizes=@($rows | Group-Object Width,Height | Sort-Object Count -Descending | Select-Object -First 12 Name,Count)
    variants=@($rows | Where-Object Variant | Select-Object Path,Width,Height)
    duplicate_pixel_files=@($rows | Group-Object SHA256 | Where-Object Count -GT 1 | ForEach-Object { @{count=$_.Count;paths=@($_.Group.Path)} })
}
$summary | ConvertTo-Json -Depth 7 | Set-Content (Join-Path $PSScriptRoot 'asset-summary.json')
$summary.categories | ConvertTo-Json
'Base RGBA8 estimate MiB: '+[math]::Round($summary.rgba8_base_bytes/1MB,2)
