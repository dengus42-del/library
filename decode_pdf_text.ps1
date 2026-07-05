Add-Type -TypeDefinition @'
using System;
using System.IO;
using System.Text;
using System.Collections.Generic;
using System.IO.Compression;
public static class PdfTextExtractor {
    public static byte[] DecodeAscii85(byte[] input) {
        var output = new List<byte>();
        var group = new List<int>();
        foreach (var b in input) {
            char c = (char)b;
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
                foreach (var v in group) value = value * 85u + (uint)v;
                output.Add((byte)((value >> 24) & 0xFF));
                output.Add((byte)((value >> 16) & 0xFF));
                output.Add((byte)((value >> 8) & 0xFF));
                output.Add((byte)(value & 0xFF));
                group.Clear();
            }
        }
        if (group.Count > 0) {
            while (group.Count < 5) group.Add(84);
            uint value = 0;
            foreach (var v in group) value = value * 85u + (uint)v;
            for (int i = 0; i < group.Count - 1; i++) {
                output.Add((byte)((value >> (24 - 8 * i)) & 0xFF));
            }
        }
        return output.ToArray();
    }
    public static byte[] TryInflate(byte[] input) {
        byte[] output;
        if (TryDecompress(input, out output)) return output;
        if (input.Length > 6) {
            var trimmed = new byte[input.Length - 6];
            Array.Copy(input, 2, trimmed, 0, trimmed.Length);
            if (TryDecompress(trimmed, out output)) return output;
        }
        return null;
    }
    private static bool TryDecompress(byte[] data, out byte[] output) {
        try {
            using var ms = new MemoryStream(data);
            using var ds = new DeflateStream(ms, CompressionMode.Decompress);
            using var outMs = new MemoryStream();
            ds.CopyTo(outMs);
            output = outMs.ToArray();
            return output.Length > 0;
        } catch {
            output = null;
            return false;
        }
    }
    public static string ExtractParenthesizedText(string content) {
        var builder = new StringBuilder();
        int depth = 0;
        bool escaping = false;
        for (int i = 0; i < content.Length; i++) {
            char c = content[i];
            if (escaping) {
                switch (c) {
                    case 'n': builder.Append('\n'); break;
                    case 'r': builder.Append('\r'); break;
                    case 't': builder.Append('\t'); break;
                    case 'b': builder.Append('\b'); break;
                    case 'f': builder.Append('\f'); break;
                    case '(':
                    case ')':
                    case '\\': builder.Append(c); break;
                    default:
                        if (c >= '0' && c <= '7') {
                            int octal = c - '0';
                            int count = 1;
                            while (count < 3 && i + 1 < content.Length && content[i + 1] >= '0' && content[i + 1] <= '7') {
                                octal = octal * 8 + (content[++i] - '0');
                                count++;
                            }
                            builder.Append((char)octal);
                        } else {
                            builder.Append(c);
                        }
                        break;
                }
                escaping = false;
                continue;
            }
            if (c == '\\') {
                escaping = true;
                continue;
            }
            if (c == '(') {
                depth++;
                if (depth == 1) continue;
            }
            if (c == ')') {
                if (depth == 1) {
                    builder.AppendLine();
                    depth = 0;
                    continue;
                }
                if (depth > 1) {
                    depth--;
                }
            }
            if (depth > 0) {
                builder.Append(c);
            }
        }
        return builder.ToString();
    }
}
'@

$path = Join-Path $PWD 'FinalProject_DennisStewart.pdf'
if (-not (Test-Path $path)) { Write-Error "Missing file: $path"; exit 1 }
$bytes = [System.IO.File]::ReadAllBytes($path)
$text = [System.Text.Encoding]::ASCII.GetString($bytes)
$pattern = '/Filter\s*\[\s*/ASCII85Decode\s*/FlateDecode\s*\].*?/Length\s+([0-9]+).*?stream\s*'
$regex = [regex]::new($pattern, [System.Text.RegularExpressions.RegexOptions]::Singleline)
$matches = $regex.Matches($text)
Write-Output "Found $($matches.Count) matching compressed stream objects"
$idx = 0
foreach ($m in $matches) {
    $idx++
    $start = $m.Index + $m.Length
    $end = $text.IndexOf('endstream', $start)
    if ($end -lt 0) { Write-Output "Missing endstream for object $idx"; continue }
    $rawStream = $text.Substring($start, $end - $start)
    $rawStream = $rawStream.TrimStart("`r", "`n")
    Write-Output "--- STREAM $idx RAW LENGTH $($rawStream.Length) ---"
    $decoded = [PdfTextExtractor]::DecodeAscii85([System.Text.Encoding]::ASCII.GetBytes($rawStream))
    Write-Output "Decoded bytes: $($decoded.Length)"
    $inflated = [PdfTextExtractor]::TryInflate($decoded)
    if ($inflated -eq $null) {
        Write-Output "Failed to inflate stream $idx"
        continue
    }
    $content = [System.Text.Encoding]::ASCII.GetString($inflated)
    Write-Output "Inflated length: $($content.Length)"
    Write-Output "--- STREAM $idx CONTENT ---"
    Write-Output $content
    Write-Output "--- STREAM $idx TEXT ---"
    $textExtracted = [PdfTextExtractor]::ExtractParenthesizedText($content)
    Write-Output $textExtracted
    Write-Output "--- END STREAM $idx ---"
}
Write-Output "Finished processing $idx streams"
