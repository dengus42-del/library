$code = @'
using System;
using System.IO;
using System.Text;
using System.Text.RegularExpressions;
using System.Collections.Generic;
public static class PdfUtils {
    public static byte[] DecodeAscii85(string text) {
        var cleaned = new StringBuilder();
        foreach (char c in text) {
            if (char.IsWhiteSpace(c)) continue;
            if (c == '~') break;
            cleaned.Append(c);
        }
        var result = new List<byte>();
        var group = new List<int>();
        foreach (char c in cleaned.ToString()) {
            if (c == 'z') {
                result.AddRange(new byte[] {0,0,0,0});
                continue;
            }
            if (c < '!' || c > 'u') continue;
            group.Add(c - '!');
            if (group.Count == 5) {
                uint value = 0;
                foreach (var v in group) value = value * 85u + (uint)v;
                var bytes = BitConverter.GetBytes(value);
                result.Add(bytes[0]); result.Add(bytes[1]); result.Add(bytes[2]); result.Add(bytes[3]);
                group.Clear();
            }
        }
        if (group.Count > 0) {
            uint value = 0;
            foreach (var v in group) value = value * 85u + (uint)v;
            for (int i = 0; i < group.Count - 1; i++) {
                int shift = 24 - 8 * i;
                result.Add((byte)((value >> shift) & 0xFF));
            }
        }
        return result.ToArray();
    }
    public static byte[] Inflate(byte[] bytes) {
        using (var inStream = new MemoryStream(bytes)) {
            using (var def = new System.IO.Compression.DeflateStream(inStream, System.IO.Compression.CompressionMode.Decompress)) {
                using (var outStream = new MemoryStream()) {
                    def.CopyTo(outStream);
                    return outStream.ToArray();
                }
            }
        }
    }
}
'@
Add-Type -TypeDefinition $code -Language CSharp
$path = Join-Path $PWD 'FinalProject_DennisStewart.pdf'
if (-not (Test-Path $path)) { Write-Error "File not found: $path"; exit 1 }
$bytes = [System.IO.File]::ReadAllBytes($path)
$text = [System.Text.Encoding]::ASCII.GetString($bytes)
$regex = [regex]::new('/Filter\s*\[\s*/ASCII85Decode\s*/FlateDecode\s*\]\s*/Length\s*\d+\s*>>\s*stream\s*(.*?)\s*endstream', [System.Text.RegularExpressions.RegexOptions]::Singleline)
$count = 0
foreach ($m in $regex.Matches($text)) {
    $count++;
    $data = $m.Groups[1].Value.Trim("`r", "`n")
    $decoded = [PdfUtils]::DecodeAscii85($data)
    $inflated = $null
    try { $inflated = [PdfUtils]::Inflate($decoded) } catch {}
    if (-not $inflated -or $inflated.Length -eq 0) {
        if ($decoded.Length -gt 2) {
            $try = $decoded[2..($decoded.Length-1)]
            try { $inflated = [PdfUtils]::Inflate($try) } catch {}
        }
    }
    if (-not $inflated -or $inflated.Length -eq 0) { Write-Output "Stream $count failed to decompress"; continue }
    $textOut = [System.Text.Encoding]::ASCII.GetString($inflated)
    Write-Output "--- STREAM $count ---"
    Write-Output $textOut
    Write-Output "--- END STREAM $count ---"
}
Write-Output "decoded streams: $count"