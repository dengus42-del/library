$path = Join-Path $PWD 'stream_text_ops.txt'
if (-not (Test-Path $path)) { Write-Error "Missing file: $path"; exit 1 }
$text = Get-Content $path -Encoding Unicode -Raw
$patterns = @('Project','project','Requirement','Requirements','library','Library','book','Book','database','Web','UI','application','app','student','Course','System','Program','Assignment')
foreach ($pat in $patterns) {
    $idx = $text.IndexOf($pat, [StringComparison]::OrdinalIgnoreCase)
    if ($idx -ge 0) {
        Write-Output "=== $pat ==="
        $start = [Math]::Max(0, $idx - 200)
        $len = [Math]::Min(800, $text.Length - $start)
        Write-Output $text.Substring($start, $len)
        Write-Output ''
    }
}
