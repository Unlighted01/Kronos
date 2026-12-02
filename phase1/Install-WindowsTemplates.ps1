$ErrorActionPreference='Stop'
$url='https://godot-releases.nbg1.your-objectstorage.com/4.7.2-stable/Godot_v4.7.2-stable_export_templates.tpz'
$entries=Get-Content (Join-Path $PSScriptRoot 'template-archive-directory.json') -Raw | ConvertFrom-Json
$destination=Join-Path $env:APPDATA 'Godot/export_templates/4.7.2.stable'
New-Item -ItemType Directory -Path $destination -Force | Out-Null
$http=[Net.Http.HttpClient]::new()
function Read-Range([long]$start,[long]$length) {
    $request=[Net.Http.HttpRequestMessage]::new([Net.Http.HttpMethod]::Get,$url)
    $request.Headers.Range=[Net.Http.Headers.RangeHeaderValue]::new($start,$start+$length-1)
    $response=$http.Send($request,[Net.Http.HttpCompletionOption]::ResponseHeadersRead)
    try {
        if([int]$response.StatusCode -ne 206){throw 'Server must support bounded range requests.'}
        $bytes=$response.Content.ReadAsByteArrayAsync().GetAwaiter().GetResult()
        if($bytes.Length -ne $length){throw 'Incomplete HTTP range.'}
        return ,$bytes
    } finally {$response.Dispose();$request.Dispose()}
}
Add-Type -TypeDefinition @'
using System; using System.IO;
public static class TemplateCRC {
 public static uint Calculate(string path) {
  uint[] table=new uint[256]; for(uint i=0;i<256;i++){uint c=i;for(int j=0;j<8;j++)c=(c&1)!=0?0xedb88320U^(c>>1):c>>1;table[i]=c;}
  uint crc=0xffffffffU;byte[] buf=new byte[65536];using(var f=File.OpenRead(path)){int n;while((n=f.Read(buf,0,buf.Length))>0)for(int j=0;j<n;j++)crc=table[(crc^buf[j])&255]^(crc>>8);}return crc^0xffffffffU;
 }
}
'@
$installed=foreach($entry in $entries | Where-Object name -Match '^templates/(version.txt|windows_(release|debug)_x86_64(_console)?\.exe)$') {
    $target=Join-Path $destination ([IO.Path]::GetFileName($entry.name))
    if((Test-Path -LiteralPath $target) -and (Get-Item -LiteralPath $target).Length -eq $entry.size -and [TemplateCRC]::Calculate($target) -eq [uint32]$entry.crc) {
        Write-Output ('Verified existing '+$entry.name) | Out-Host
    } else {
        Write-Output ('Downloading '+$entry.name+' ('+[math]::Round($entry.compressed/1MB,1)+' MiB)') | Out-Host
        $header=Read-Range $entry.offset 30
        if([BitConverter]::ToUInt32($header,0) -ne 0x04034b50){throw 'Bad ZIP local header.'}
        $dataOffset=[long]$entry.offset+30+[BitConverter]::ToUInt16($header,26)+[BitConverter]::ToUInt16($header,28)
        $packed=Read-Range $dataOffset $entry.compressed
        $input=[IO.MemoryStream]::new($packed,$false)
        $output=[IO.File]::Create($target+'.download')
        try {
            if($entry.method -eq 8){$inflate=[IO.Compression.DeflateStream]::new($input,[IO.Compression.CompressionMode]::Decompress);try{$inflate.CopyTo($output)}finally{$inflate.Dispose()}}
            elseif($entry.method -eq 0){$input.CopyTo($output)}else{throw 'Unsupported ZIP method.'}
        } finally {$output.Dispose();$input.Dispose()}
        if((Get-Item -LiteralPath ($target+'.download')).Length -ne $entry.size -or [TemplateCRC]::Calculate($target+'.download') -ne [uint32]$entry.crc){throw 'Extracted template failed size/CRC validation.'}
        Move-Item -LiteralPath ($target+'.download') -Destination $target -Force
    }
    [pscustomobject]@{name=$entry.name;bytes=$entry.size;zip_crc32=$entry.crc;sha256=(Get-FileHash -LiteralPath $target).Hash;installed_path=$target}
}
$http.Dispose()
if((Get-Content (Join-Path $destination 'version.txt') -Raw).Trim() -ne '4.7.2.stable'){throw 'Template version mismatch.'}
@{version='4.7.2.stable';official_archive=$url;official_release='https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable';selection='Windows x86_64 debug/release and console wrappers only';verification='Official HTTPS source, exact ZIP entry sizes and CRC32, per-file SHA256 recorded; complete 1.28-GB archive SHA256 not verified because only selected ranges were downloaded.';files=@($installed)} | ConvertTo-Json -Depth 5 | Set-Content (Join-Path $PSScriptRoot 'template-provenance.json')
& (Join-Path $destination 'windows_release_x86_64_console.exe') --version
