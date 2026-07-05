function Find-Pattern {
    param([byte[]]$bytes, [byte[]]$pattern)
    $positions = New-Object System.Collections.Generic.List[int]
    for ($i = 0; $i -le $bytes.Length - $pattern.Length; $i++) {
        $match = $true
        for ($j = 0; $j -lt $pattern.Length; $j++) {
            if ($bytes[$i + $j] -ne $pattern[$j]) { $match = $false; break }
        }
        if ($match) { $positions.Add($i) }
    }
    return $positions
}
function Decode-Ascii85 {
    param([byte[]]$bytes)
    $out = New-Object System.Collections.Generic.List[byte]
    $tuple = New-Object System.Collections.Generic.List[int]
    foreach ($b in $bytes) {
        $ch = [char]$b
        if ($ch -eq '~') { break }
        if ($ch -eq 'z') {
            $out.AddRange(@(0,0,0,0)); continue
        }
        if ([char]::IsWhiteSpace($ch)) { continue }
        if ($b -lt 33 -or $b -gt 117) { continue }
        $tuple.Add($b - 33)
        if ($tuple.Count -eq 5) {
            $value = 0
            foreach ($v in $tuple) { $value = $value * 85 + $v }
            $out.AddRange([BitConverter]::GetBytes([uint32]$value)[0..3])
            $tuple.Clear()
        }
    }
    if ($tuple.Count -gt 0) {
        $value = 0
        foreach ($v in $tuple) { $value = $value * 85 + $v }
        for ($i = 0; $i -lt $tuple.Count - 1; $i++) {
            $shift = 24 - 8 * $i
            $out.Add([byte](($value -shr $shift) -band 0xFF))
        }
    }
    return $out.ToArray()
}
function Decode-Flate {
    param([byte[]]$bytes)
    $ms = New-Object System.IO.MemoryStream
    $ms.Write($bytes, 0, $bytes.Length)
    $ms.Position = 0
    $ds = New-Object System.IO.Compression.DeflateStream($ms, [System.IO.Compression.CompressionMode]::Decompress)
    $out = New-Object System.IO.MemoryStream
    $buf = New-Object byte[] 4096
    while (($r = $ds.Read($buf,0,$buf.Length)) -gt 0) { $out.Write($buf,0,$r) }
    return $out.ToArray()
}
$path = Join-Path $PWD 'FinalProject_DennisStewart.pdf'
if (-Not (Test-Path $path)) { Write-Error "File not found: $path"; exit 1 }
$bytes = [System.IO.File]::ReadAllBytes($path)
$pattern = [System.Text.Encoding]::ASCII.GetBytes('/Filter [ /ASCII85Decode /FlateDecode ]')
$positions = Find-Pattern -bytes $bytes -pattern $pattern
Write-Output "Found $($positions.Count) matching compressed stream patterns"
$streamStartPattern = [System.Text.Encoding]::ASCII.GetBytes('stream')
$endPattern = [System.Text.Encoding]::ASCII.GetBytes('endstream')
$idx = 0
foreach ($pos in $positions) {
    $idx++
    $searchStart = $pos + $pattern.Length
    $streamPos = [Array]::IndexOf($bytes, $streamStartPattern[0], $searchStart)
    if ($streamPos -lt 0) { Write-Output "Stream keyword not found after match $idx"; continue }
    $streamPos = [Array]::IndexOf($bytes, $streamStartPattern[0], $streamPos)
    while ($streamPos -gt 0 -and ($streamPos + $streamStartPattern.Length - 1 -lt $bytes.Length) -and -not [System.Linq.Enumerable]::SequenceEqual($bytes[$streamPos..($streamPos+$streamStartPattern.Length-1)], $streamStartPattern)) {
        $streamPos = [Array]::IndexOf($bytes, $streamStartPattern[0], $streamPos+1)
        if ($streamPos -lt 0) { break }
    }
    if ($streamPos -lt 0) { Write-Output "Stream keyword not found"; continue }
    $streamDataStart = $streamPos + $streamStartPattern.Length
    while ($streamDataStart -lt $bytes.Length -and ($bytes[$streamDataStart] -eq 13 -or $bytes[$streamDataStart] -eq 10)) { $streamDataStart++ }
    $endPos = [Array]::IndexOf($bytes, $endPattern[0], $streamDataStart)
    while ($endPos -gt 0 -and ($endPos + $endPattern.Length - 1 -lt $bytes.Length) -and -not [System.Linq.Enumerable]::SequenceEqual($bytes[$endPos..($endPos+$endPattern.Length-1)], $endPattern)) {
        $endPos = [Array]::IndexOf($bytes, $endPattern[0], $endPos+1)
        if ($endPos -lt 0) { break }
    }
    if ($endPos -lt 0) { Write-Output "endstream not found for stream $idx"; continue }
    $streamData = $bytes[$streamDataStart..($endPos-1)]
    $decoded = Decode-Ascii85 -bytes $streamData
    try {
        $inflated = Decode-Flate -bytes $decoded
        $text = [System.Text.Encoding]::ASCII.GetString($inflated)
        Write-Output "--- DECoded stream $idx ---"
        Write-Output $text
        Write-Output "--- end decoded stream $idx ---"
    } catch {
        Write-Error "Failed to inflate stream $idx: $_"
    }
}
