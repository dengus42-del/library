function Decode-Ascii85 {
    param([string]$text)
    $text = $text.Trim()
    $out = New-Object System.Collections.Generic.List[byte]
    $group = New-Object System.Collections.Generic.List[int]
    foreach ($ch in $text.ToCharArray()) {
        if ($ch -eq '~') { break }
        if ([char]::IsWhiteSpace($ch)) { continue }
        if ($ch -eq 'z') {
            $out.AddRange([byte[]]@(0,0,0,0))
            continue
        }
        if ($ch -lt '!' -or $ch -gt 'u') { continue }
        $group.Add([int][char]$ch - 33)
        if ($group.Count -eq 5) {
            [uint64]$value = 0
            foreach ($g in $group) { $value = $value * 85 + [uint64]$g }
            $bytes = [System.BitConverter]::GetBytes([uint32]($value -band 0xFFFFFFFF))
            $out.AddRange([byte[]]@($bytes[0], $bytes[1], $bytes[2], $bytes[3]))
            $group.Clear()
        }
    }
    if ($group.Count -gt 0) {
        [uint64]$value = 0
        foreach ($g in $group) { $value = $value * 85 + [uint64]$g }
        for ($i = 0; $i -lt $group.Count - 1; $i++) {
            $shift = 24 - 8 * $i
            $out.Add([byte](($value -shr $shift) -band 0xFF))
        }
    }
    return $out.ToArray()
}
function Decompress-Deflate {
    param([byte[]]$bytes)
    try {
        $ms = [System.IO.MemoryStream]::new($bytes)
        $ds = [System.IO.Compression.DeflateStream]::new($ms, [System.IO.Compression.CompressionMode]::Decompress)
        $out = [System.IO.MemoryStream]::new()
        $buffer = New-Object byte[] 4096
        while (($read = $ds.Read($buffer, 0, $buffer.Length)) -gt 0) { $out.Write($buffer, 0, $read) }
        return $out.ToArray()
    } catch {
        return $null
    }
}
$path = Join-Path $PWD 'FinalProject_DennisStewart.pdf'
if (-not (Test-Path $path)) { Write-Error "Missing file: $path"; exit 1 }
$text = [System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes($path))
$regex = [regex]::new('/Filter\s*\[\s*/ASCII85Decode\s*/FlateDecode\s*\]\s*/Length\s*\d+\s*>>\s*stream\s*(.*?)\s*endstream', [System.Text.RegularExpressions.RegexOptions]::Singleline)
$count = 0
foreach ($m in $regex.Matches($text)) {
    $count++
    Write-Output "--- STREAM $count ---"
    $data = $m.Groups[1].Value.Trim("`r", "`n")
    $decoded = Decode-Ascii85 -text $data
    $inflated = Decompress-Deflate -bytes $decoded
    if (-not $inflated -or $inflated.Length -eq 0) {
        if ($decoded.Length -gt 2) {
            $try = $decoded[2..($decoded.Length-1)]
            $inflated = Decompress-Deflate -bytes $try
        }
    }
    if (-not $inflated -or $inflated.Length -eq 0) {
        Write-Output "Failed to decompress stream $count"
        continue
    }
    $output = [System.Text.Encoding]::ASCII.GetString($inflated)
    Write-Output $output
    Write-Output "--- END STREAM $count ---"
}
Write-Output "decoded streams: $count"