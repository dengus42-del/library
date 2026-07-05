$path = Join-Path $PWD 'FinalProject_DennisStewart.pdf'
if (-not (Test-Path $path)) { Write-Error "Missing file: $path"; exit 1 }
$bytes = [System.IO.File]::ReadAllBytes($path)
function Get-Strings([byte[]]$data, [int]$minLen=4) {
    $strings = New-Object System.Collections.Generic.List[string]
    $sb = New-Object System.Text.StringBuilder
    foreach ($b in $data) {
        if ($b -ge 32 -and $b -le 126) {
            $sb.Append([char]$b) | Out-Null
        } else {
            if ($sb.Length -ge $minLen) { $strings.Add($sb.ToString()) }
            $sb.Clear() | Out-Null
        }
    }
    if ($sb.Length -ge $minLen) { $strings.Add($sb.ToString()) }
    return $strings
}
function Get-UTF16Strings([byte[]]$data, [int]$minLen=4) {
    $strings = New-Object System.Collections.Generic.List[string]
    $sb = New-Object System.Text.StringBuilder
    for ($i=0; $i -lt $data.Length-1; $i += 2) {
        $ch = [BitConverter]::ToChar($data, $i)
        if ($ch -ge ' ' -and $ch -le '~') {
            $sb.Append($ch) | Out-Null
        } else {
            if ($sb.Length -ge $minLen) { $strings.Add($sb.ToString()) }
            $sb.Clear() | Out-Null
        }
    }
    if ($sb.Length -ge $minLen) { $strings.Add($sb.ToString()) }
    return $strings
}
$asciiStrings = Get-Strings $bytes 6
$utf16Strings = Get-UTF16Strings $bytes 6
Write-Output "ASCII strings count: $($asciiStrings.Count)"
Write-Output "UTF16 strings count: $($utf16Strings.Count)"
Write-Output '--- ASCII snippets ---'
$asciiStrings | Select-Object -First 200 | ForEach-Object { Write-Output $_ }
Write-Output '--- UTF16 snippets ---'
$utf16Strings | Select-Object -First 200 | ForEach-Object { Write-Output $_ }
