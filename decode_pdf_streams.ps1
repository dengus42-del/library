function Decode-Ascii85 {
    param([byte[]]$bytes)
    $chars = [System.Text.Encoding]::ASCII.GetString($bytes)
    $chars = $chars.Trim()
    $output = New-Object System.Collections.Generic.List[byte]
    $group = ''
    foreach ($ch in $chars.ToCharArray()) {
        if ($ch -eq '~') { break }
        if ($ch -match '\s') { continue }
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
            $output.AddRange([byte[]]([System.BitConverter]::GetBytes([uint32]$value)) | Select-Object -First 4)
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

function Decode-Ascii85String {
    param([string]$text)
    $text = $text -replace '\s+', ''
    $text = $text -replace '^<~', ''
    $text = $text -replace '~>$', ''
    $bytes = [System.Text.Encoding]::ASCII.GetBytes($text)
    return Decode-Ascii85 -bytes $bytes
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
$text = Get-Content $path -Raw
$streamPattern = '(?s)/Filter\s*\[\s*/ASCII85Decode\s*/FlateDecode\s*\].*?/Length\s+(\d+).*?stream\s*(.*?)\s*endstream'
$matches = [regex]::Matches($text, $streamPattern)
if ($matches.Count -eq 0) { Write-Error 'No matching streams found' ; exit 1 }
foreach ($match in $matches) {
    $enc = $match.Groups[2].Value
    try {
        $decoded = Decode-Ascii85String -text $enc
        $inflated = Decode-Flate -bytes $decoded
        $s = [System.Text.Encoding]::ASCII.GetString($inflated)
        Write-Output "--- STREAM ---"
        Write-Output $s
    } catch {
        Write-Error "Decode failed: $_"
    }
}
