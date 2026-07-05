function Decode-Ascii85 {
    param([byte[]]$bytes)
    $chars = [System.Text.Encoding]::ASCII.GetString($bytes)
    $chars = $chars.Trim()
    $out = New-Object System.Collections.Generic.List[byte]
    $group = ''
    foreach ($ch in $chars.ToCharArray()) {
        if ($ch -eq '~') { break }
        if ([char]::IsWhiteSpace($ch)) { continue }
        if ($ch -eq 'z') {
            $out.AddRange(@(0,0,0,0))
            continue
        }
        $group += $ch
        if ($group.Length -eq 5) {
            $v = [uint64]0
            foreach ($c in $group.ToCharArray()) {
                $v = $v * 85 + ([uint64][int][char]$c - 33)
            }
            $bytes4 = [System.BitConverter]::GetBytes([uint32]($v -band 0xFFFFFFFF))
            $out.AddRange(@($bytes4[0], $bytes4[1], $bytes4[2], $bytes4[3]))
            $group = ''
        }
    }
    if ($group.Length -gt 0) {
        $v = [uint64]0
        foreach ($c in $group.ToCharArray()) {
            $v = $v * 85 + ([uint64][int][char]$c - 33)
        }
        for ($i = 0; $i -lt $group.Length - 1; $i++) {
            $shift = 24 - 8 * $i
            $out.Add([byte](($v -shr $shift) -band 0xFF))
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
        while (($count = $ds.Read($buffer, 0, $buffer.Length)) -gt 0) {
            $out.Write($buffer, 0, $count)
        }
        return $out.ToArray()
    } catch {
        return $null
    }
}
$path = Join-Path $PWD 'FinalProject_DennisStewart.pdf'
if (-not (Test-Path $path)) { Write-Error "Missing file: $path"; exit 1 }
$text = [System.Text.Encoding]::ASCII.GetString([System.IO.File]::ReadAllBytes($path))
$regex = [regex]::new('/Filter\s*\[\s*/ASCII85Decode\s*/FlateDecode\s*\]\s*/Length\s*(\d+)\s*>>\s*stream\s*(.*?)\s*endstream', [System.Text.RegularExpressions.RegexOptions]::Singleline)
$count = 0
foreach ($m in $regex.Matches($text)) {
    $count++;
    Write-Output "--- STREAM $count ---"
    $enc = $m.Groups[2].Value.Trim("`r", "`n")
    $encBytes = [System.Text.Encoding]::ASCII.GetBytes($enc)
    $decoded = Decode-Ascii85 -bytes $encBytes
    $inflated = Decompress-Deflate -bytes $decoded
    if (-not $inflated) {
        Write-Output "Initial deflate failed, trying zlib header removal"
        if ($decoded.Length -ge 2) {
            $inflated = Decompress-Deflate -bytes $decoded[2..($decoded.Length-1)]
        }
    }
    if (-not $inflated) {
        Write-Output "Failed to decompress stream $count"
        continue
    }
    $str = [System.Text.Encoding]::ASCII.GetString($inflated)
    Write-Output $str
    Write-Output "--- END STREAM $count ---"
}
Write-Output "decoded streams: $count"