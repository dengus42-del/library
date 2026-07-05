$code = @'
using System;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using System.Collections.Generic;
public static class PdfExtractor {
    public static byte[] DecodeAscii85(string input) {
        var output = new List<byte>();
        var group = new List<int>();
        foreach (char c in input) {
            if (char.IsWhiteSpace(c)) continue;
            if (c == '~') break;
            if (c == 'z') {
                output.AddRange(new byte[] { 0, 0, 0, 0 });
                continue;
            }
            if (c < '!' || c > 'u') continue;
            group.Add(c - '!');
            if (group.Count == 5) {
                uint value = 0;
                foreach (int d in group) value = value * 85u + (uint)d;
                output.Add((byte)((value >> 24) & 0xFF));
                output.Add((byte)((value >> 16) & 0xFF));
                output.Add((byte)((value >> 8) & 0xFF));
                output.Add((byte)(value & 0xFF));
                group.Clear();
            }
        }
        if (group.Count > 0) {
            uint value = 0;
            foreach (int d in group) value = value * 85u + (uint)d;
            for (int i = 0; i < group.Count - 1; i++) {
                int shift = 24 - 8 * i;
                output.Add((byte)((value >> shift) & 0xFF));
            }
        }
        return output.ToArray();
    }
    public static byte[] TryInflate(byte[] bytes) {
        try {
            using (var ms = new MemoryStream(bytes)) {
                using (var ds = new System.IO.Compression.DeflateStream(ms, System.IO.Compression.CompressionMode.Decompress)) {
                    using (var outMs = new MemoryStream()) {
                        ds.CopyTo(outMs);
                        return outMs.ToArray();
                    }
                }
            }
        } catch {
            return null;
        }
    }
}
'@
Add-Type -TypeDefinition $code -Language CSharp
$path = Join-Path $PWD 'FinalProject_DennisStewart.pdf'
if (-not (Test-Path $path)) { Write-Error "Missing file: $path"; exit 1 }
$raw = [System.IO.File]::ReadAllBytes($path)
$text = [System.Text.Encoding]::ASCII.GetString($raw)
$pattern = '/Filter\s*\[\s*/ASCII85Decode\s*/FlateDecode\s*\]\s*/Length\s*\d+\s*>>\s*stream\s*(.*?)\s*endstream'
$regex = [System.Text.RegularExpressions.Regex]::new($pattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)
$count = 0
foreach ($m in $regex.Matches($text)) {
    $count++;
    Write-Output "--- STREAM $count ---"
    $data = $m.Groups[1].Value.Trim("`r", "`n")
    $decoded = [PdfExtractor]::DecodeAscii85($data)
    $inflated = [PdfExtractor]::TryInflate($decoded)
    if ($inflated -eq $null -or $inflated.Length -eq 0) {
        if ($decoded.Length > 2) {
            $inflated = [PdfExtractor]::TryInflate($decoded[2..($decoded.Length-1)])
        }
    }
    if ($inflated -eq $null -or $inflated.Length -eq 0) {
        Write-Output "Failed to decompress stream $count"
        continue
    }
    $textOut = [System.Text.Encoding]::ASCII.GetString($inflated)
    Write-Output $textOut
    Write-Output "--- END STREAM $count ---"
}
Write-Output "decoded streams: $count"