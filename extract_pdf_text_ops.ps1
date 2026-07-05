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
            $out.AddRange(@(0,0,0,0)); continue
        }
        $group += $ch
        if ($group.Length -eq 5) {
            $v = 0
            foreach ($c in $group.ToCharArray()) { $v = $v * 85 + ([int][char]$c - 33) }
            $bytes4 = [System.BitConverter]::GetBytes([uint32]$v)
            $out.AddRange($bytes4[0..3])
            $group = ''
        }
    }
    if ($group.Length -gt 0) {
        $v = 0
        foreach ($c in $group.ToCharArray()) { $v = $v * 85 + ([int][char]$c - 33) }
        for ($i = 0; $i -lt $group.Length - 1; $i++) {
            $shift = 24 - 8 * $i
            $out.Add([byte](($v -shr $shift) -band 0xFF))
        }
    }
    return $out.ToArray()
}
function Try-DeflateDecompress {
    param([byte[]]$bytes)
    $attempt = [System.IO.MemoryStream]::new($bytes)
    try {
        $d = [System.IO.Compression.DeflateStream]::new($attempt, [System.IO.Compression.CompressionMode]::Decompress)
        $out = [System.IO.MemoryStream]::new()
        $buf = New-Object byte[] 4096
        while (($read = $d.Read($buf,0,$buf.Length)) -gt 0) { $out.Write($buf,0,$read) }
        return $out.ToArray()
    } catch {
        return $null
    }
}
$path = Join-Path $PWD 'FinalProject_DennisStewart.pdf'
if (-not (Test-Path $path)) { Write-Error "Missing file: $path"; exit 1 }
$bytes = [System.IO.File]::ReadAllBytes($path)
$text = [System.Text.Encoding]::ASCII.GetString($bytes)
$regex = [regex]::new('/Filter\s*\[\s*/ASCII85Decode\s*/FlateDecode\s*\]\s*/Length\s*(\d+)\s*>>\s*stream\s*(.*?)\s*endstream', [System.Text.RegularExpressions.RegexOptions]::Singleline)
$ms = New-Object System.IO.MemoryStream
$count=0
foreach ($m in $regex.Matches($text)) {
    $count++;
    $enc = $m.Groups[2].Value.Trim("`r", "`n")
    $encBytes = [System.Text.Encoding]::ASCII.GetBytes($enc)
    $decoded = Decode-Ascii85 -bytes $encBytes
    $inflated = Try-DeflateDecompress -bytes $decoded
    if (-not $inflated) {
        $inflated = Try-DeflateDecompress -bytes $decoded[2..($decoded.Length-1)]
    }
    if (-not $inflated) { Write-Output "stream $count decompression failed"; continue }
    $str = [System.Text.Encoding]::ASCII.GetString($inflated)
    Write-Output "--- STREAM $count ---"
    Write-Output $str
    Write-Output "--- END STREAM $count ---"
    $matches = [regex]::Matches($str, '\(([^\\)]*(?:\\.[^\\)]*)*)\)')
    if ($matches.Count -gt 0) {
        Write-Output "Strings:"
        foreach ($s in $matches) { Write-Output $s.Groups[1].Value }
    }
}
Write-Output "decoded streams: $count"