$root = Get-Location
$html = Get-ChildItem -Recurse -Filter '*.html'
$issues = @()
$canon = @()
$meta = @()
foreach ($file in $html) {
    $text = Get-Content -LiteralPath $file.FullName -Raw
    foreach ($m in [regex]::Matches($text, '(?:href|src)\s*=\s*"([^"]*)"', 'IgnoreCase')) {
        $url = $m.Groups[1].Value
        if ($url -match '^(https?:|mailto:|tel:|javascript:|#)') { continue }
        if ($url.Trim() -eq '') { continue }
        if ($url.StartsWith('/')) {
            $resolved = $url.TrimStart('/')
        } else {
            $path = [io.path]::GetFullPath((Join-Path $file.DirectoryName $url))
            $resolved = $path.Substring($root.Path.Length + 1) -replace '\\','/'
        }
        if ($resolved -match '/$') { $resolved += 'index.html' }
        $candidate = $resolved
        if (-not (Test-Path -LiteralPath (Join-Path $root $candidate))) {
            if ([io.path]::GetExtension($candidate) -eq '') { $candidate = $candidate + '.html' }
        }
        if (-not (Test-Path -LiteralPath (Join-Path $root $candidate))) {
            $issues += [pscustomobject]@{File=$file.FullName; Url=$url; Resolved=$resolved; Candidate=$candidate}
        }
    }
    foreach ($m in [regex]::Matches($text, '<link[^>]*rel\s*=\s*"canonical"[^>]*href\s*=\s*"([^"]*)"[^>]*>', 'IgnoreCase')) {
        $canon += [pscustomobject]@{File=$file.FullName; Canonical=$m.Groups[1].Value}
    }
    foreach ($property in @('og:url','twitter:url')) {
        if ($text -match "<meta[^>]*property\s*=\s*\"$property\"[^>]*content\s*=\s*\"([^\"]*)\"[^>]*>") {
            $meta += [pscustomobject]@{File=$file.FullName; Property=$property; Value=$Matches[1].Value}
        }
    }
}
if ($issues.Count -gt 0) {
    Write-Output 'BROKEN LINKS:'
    $issues | Sort-Object File | Format-Table -AutoSize
} else {
    Write-Output 'No broken internal href/src links found.'
}
Write-Output ''
Write-Output 'CANONICALS:'
$canon | Sort-Object Canonical,File | Format-Table -AutoSize
Write-Output ''
Write-Output 'META URLS:'
$meta | Sort-Object Value,File | Format-Table -AutoSize
Write-Output ''
$dup = $canon | Group-Object Canonical | Where-Object { $_.Count -gt 1 }
if ($dup) {
    Write-Output 'DUPLICATE CANONICAL TARGETS:'
    foreach ($g in $dup) {
        Write-Output $g.Name
        $g.Group | ForEach-Object { Write-Output " - $($_.File)" }
    }
} else {
    Write-Output 'No duplicate canonicals found.'
}
