$VaultPath = "d:\Physical BackUp ONEDRIVE\OneDrive\1_Obsidian Vaults\quran-obsidian-template-main"
$TableFile = Join-Path $VaultPath "Names of Allah.md"
$NamesDir = Join-Path $VaultPath "Concepts\Names of Allah"

if (-not (Test-Path $TableFile)) {
    Write-Error "Table file not found at $TableFile"
    exit
}

$content = Get-Content $TableFile -Raw -Encoding UTF8
$lines = $content -split "`r?`n"

$newLines = New-Object System.Collections.Generic.List[string]

foreach ($line in $lines) {
    if ($line -match "^\| ([A-Za-z'-]+) \|") {
        $name = $matches[1]
        
        # Find the MD file for this name
        $mdFile = Get-ChildItem -Path $NamesDir -Filter "$name *.md" | Select-Object -First 1
        
        if ($null -ne $mdFile) {
            $linkName = [System.IO.Path]::GetFileNameWithoutExtension($mdFile.Name)
            $newLine = $line -replace "^\| $name \|", "| [[$linkName|$name]] |"
            $newLines.Add($newLine)
        }
        else {
            $newLines.Add($line)
        }
    }
    else {
        $newLines.Add($line)
    }
}

$newContent = $newLines -join "`r`n"

if ($newContent -ne $content) {
    Set-Content -Path $TableFile -Value $newContent -Encoding UTF8
    Write-Host "Updated Names of Allah.md table."
}
else {
    Write-Host "No changes made to Names of Allah.md."
}
