$path = Join-Path $PWD 'FinalProject_DennisStewart.pdf'
if (-Not (Test-Path $path)) { Write-Error "File not found: $path"; exit 1 }
$bytes = [System.IO.File]::ReadAllBytes($path)
$sb = New-Object System.Text.StringBuilder
$count = 0
foreach ($bt in $bytes) {
    if ($bt -ge 32 -and $bt -le 126) {
        [void]$sb.Append([char]$bt)
        $count++
    } else {
        if ($count -ge 4) {
            $text = $sb.ToString()
            if ($text -match '\S') { Write-Output $text }
        }
        $sb.Clear() | Out-Null
        $count = 0
    }
}
if ($count -ge 4) {
    $text = $sb.ToString()
    if ($text -match '\S') { Write-Output $text }
}
