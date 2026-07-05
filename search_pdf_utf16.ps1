function FindBytes {
    param([byte[]]$bytes, [byte[]]$pattern)
    $results = New-Object System.Collections.Generic.List[int]
    for ($i = 0; $i -le $bytes.Length - $pattern.Length; $i++) {
        $match = $true
        for ($j = 0; $j -lt $pattern.Length; $j++) {
            if ($bytes[$i+$j] -ne $pattern[$j]) { $match = $false; break }
        }
        if ($match) { $results.Add($i) }
    }
    return $results
}
function Utf16Bytes([string]$text) {
    return [System.Text.Encoding]::Unicode.GetBytes($text)
}
$path = Join-Path $PWD 'FinalProject_DennisStewart.pdf'
$bytes = [System.IO.File]::ReadAllBytes($path)
$words = @('Project','project','Requirement','Requirements','library','Library','book','Book','database','Web','UI','application','app','student','Course','Author','Author','ISBN','Title','summary','Summary')
foreach ($word in $words) {
    $pattern = Utf16Bytes($word)
    $positions = FindBytes -bytes $bytes -pattern $pattern
    if ($positions.Count -gt 0) {
        Write-Output "=== $word: $($positions.Count) matches ==="
        foreach ($pos in $positions) {
            $start = [Math]::Max(0, $pos - 120)
            $len = [Math]::Min(240, $bytes.Length - $start)
            $snippet = [System.Text.Encoding]::Unicode.GetString($bytes[$start..($start+$len-1)])
            Write-Output $snippet
            Write-Output '---'
        }
    }
}
