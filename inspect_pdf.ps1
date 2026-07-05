$path = Join-Path $PWD 'FinalProject_DennisStewart.pdf'
if (-not (Test-Path $path)) { Write-Error "Missing file: $path"; exit 1 }
$bytes = [System.IO.File]::ReadAllBytes($path)
$ascii = [System.Text.Encoding]::ASCII
$text = $ascii.GetString($bytes)
Write-Output "PDF length: $($bytes.Length)"
$patterns = @('/Filter', '/FlateDecode', '/ASCII85Decode', 'stream', 'endstream', 'BT', 'ET', 'Tj', 'TJ')
foreach ($pat in $patterns) {
    $count = ([regex]::Matches($text, [regex]::Escape($pat))).Count
    Write-Output "$pat => $count"
}
$matches = [regex]::Matches($text, 'stream\s*([\s\S]{1,1000}?)\s*endstream')
Write-Output "Found streams: $($matches.Count)"
for ($i = 0; $i -lt [Math]::Min($matches.Count, 5); $i++) {
    $s = $matches[$i].Groups[1].Value
    Write-Output "--- stream $($i+1) raw prefix ---"
    Write-Output ($s.Substring(0, [Math]::Min(200, $s.Length)))
}
