$allMd = Get-ChildItem -Path '.' -Recurse -Filter "*.md"
$outgoing = @{}
$incoming = @{}

Write-Host "Analyzing $($allMd.Count) files..."

foreach ($f in $allMd) {
    $name = [System.IO.Path]::GetFileNameWithoutExtension($f.Name)
    try {
        $content = Get-Content $f.FullName -Raw -Encoding UTF8
    }
    catch {
        continue
    }
    
    # Extract wiki-links: [[Link]] or [[Link|Alias]]
    $matches = [regex]::Matches($content, '\[\[([^\]|]+)(?:\||\]\])')
    if ($matches.Count -gt 0) {
        $outgoing[$f.FullName] = $matches.Count
        foreach ($m in $matches) {
            $link = $m.Groups[1].Value.Trim()
            $incoming[$link] = $true
        }
    }
}

$orphanList = New-Object System.Collections.Generic.List[string]

foreach ($f in $allMd) {
    # Check by filename (without ext) for incoming links
    $name = [System.IO.Path]::GetFileNameWithoutExtension($f.Name)
    # Also check if it's referenced by its full basename in case of duplicates
    
    $hasOutgoing = $outgoing.ContainsKey($f.FullName)
    $hasIncoming = $incoming.ContainsKey($name)
    
    if (-not $hasOutgoing -and -not $hasIncoming) {
        $orphanList.Add($f.FullName)
    }
}

Write-Host "Total MD Files: $($allMd.Count)"
Write-Host "Orphan Files (no connections): $($orphanList.Count)"
Write-Host "`nFirst 20 Orphans:"
$orphanList | Select-Object -First 20

$orphanList | Out-File "orphans.txt" -Encoding UTF8
