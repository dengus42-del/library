function Decode-Ascii85 {
    param([byte[]]$bytes)
    $chars = [System.Text.Encoding]::ASCII.GetString($bytes)
    $chars = $chars.Trim()
    $output = New-Object System.Collections.Generic.List[byte]
    $group = ''
    foreach ($ch in $chars.ToCharArray()) {
        if ($ch -eq '~') { break }
        if ([char]::IsWhiteSpace($ch)) { continue }
        if ($ch -eq 'z') {
            $output.AddRange(@(0,0,0,0))
            continue
        }
        $group += $ch
        if ($group.Length -eq 5) {
            $value = 0
            foreach ($g in $group.ToCharArray()) {
                $value = $value * 85 + ([int][char]$g - 33)
            }
            $bytes4 = [System.BitConverter]::GetBytes([uint32]$value)
            $output.AddRange($bytes4[0..3])
            $group = ''
        }
    }
    if ($group.Length -gt 0) {
        $value = 0
        foreach ($g in $group.ToCharArray()) {
            $value = $value * 85 + ([int][char]$g - 33)
        }
        for ($i = 0; $i -lt $group.Length - 1; $i++) {
            $shift = 24 - 8 * $i
            $output.Add([byte](($value -shr $shift) -band 0xFF))
        }
    }
    return $output.ToArray()
}

function Decode-Flate {
    param([byte[]]$bytes)
    $ms = New-Object System.IO.MemoryStream
    $ms.Write($bytes, 0, $bytes.Length)
    $ms.Position = 0
    $ds = New-Object System.IO.Compression.DeflateStream($ms, [System.IO.Compression.CompressionMode]::Decompress)
    $out = New-Object System.IO.MemoryStream
    $buffer = New-Object byte[] 4096
    while (($read = $ds.Read($buffer,0,$buffer.Length)) -gt 0) { $out.Write($buffer,0,$read) }
    return $out.ToArray()
}

$path = Join-Path $PWD 'FinalProject_DennisStewart.pdf'
if (-Not (Test-Path $path)) { Write-Error "File not found: $path"; exit 1 }
$bytes = [System.IO.File]::ReadAllBytes($path)
$text = [System.Text.Encoding]::ASCII.GetString($bytes)
$pattern = '/Filter\s*\[\s*/ASCII85Decode\s*/FlateDecode\s*\].*?/Length\s+([0-9]+).*?stream\s*'
$regex = [regex]::new($pattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)
$matches = $regex.Matches($text)
Write-Output "Found $($matches.Count) stream matches"
$count = 0
foreach ($match in $matches) {
    $count++
    $start = $match.Index + $match.Length
    $end = $text.IndexOf('endstream', $start)
    if ($end -lt 0) { continue }
    $streamText = $text.Substring($start, $end - $start)
    $streamText = $streamText.TrimStart("\r", "\n")
    Write-Output "--- STREAM $count TEXT LENGTH: $($streamText.Length) ---"
    try {
        $decodedBytes = Decode-Ascii85 -bytes ([System.Text.Encoding]::ASCII.GetBytes($streamText))
        $inflated = Decode-Flate -bytes $decodedBytes
        $s = [System.Text.Encoding]::ASCII.GetString($inflated)
        Write-Output $s
        Write-Output "--- END STREAM $count ---"
    } catch {
        Write-Error "Failed decode stream $count: $_"
    }
}
