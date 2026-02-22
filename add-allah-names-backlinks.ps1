$VaultPath = "d:\Physical BackUp ONEDRIVE\OneDrive\1_Obsidian Vaults\quran-obsidian-template-main"
$JsonPath = Join-Path $VaultPath "data\asma-ul-husna.json"
$ConceptsPath = Join-Path $VaultPath "Concepts"

if (-not (Test-Path $JsonPath)) {
    Write-Error "JSON file not found at $JsonPath"
    exit
}

$namesJson = Get-Content $JsonPath -Raw -Encoding UTF8 | ConvertFrom-Json

$startMarker = "<!-- ALLAH-NAMES-LINKS:START -->"
$endMarker = "<!-- ALLAH-NAMES-LINKS:END -->"

$updatedCount = 0

foreach ($nameObj in $namesJson) {
    $englishName = $nameObj.english_roman
    # Find the corresponding MD file in Concepts or directly in root
    # Based on observation, some are in root, some are in subfolders
    $mdFile = Get-ChildItem -Path $VaultPath -Filter "$englishName *.md" -Recurse | Select-Object -First 1
    
    if ($null -eq $mdFile) {
        Write-Warning "Could not find MD file for $englishName"
        continue
    }

    $links = @()
    foreach ($ref in $nameObj.reference) {
        if ($ref -match "\[\[\d+-\d+\]\]") {
            $matches = [regex]::Matches($ref, "\[\[\d+-\d+\]\]")
            foreach ($m in $matches) {
                $links += $m.Value
            }
        }
    }

    if ($links.Count -eq 0) { continue }

    $uniqueLinks = $links | Sort-Object -Unique
    $linksContent = "## Mentions dans le Coran`n" + $startMarker + "`n" + ($uniqueLinks -join " ") + "`n" + $endMarker

    $content = Get-Content $mdFile.FullName -Raw -Encoding UTF8
    
    $pattern = "(?s)" + [regex]::Escape($startMarker) + ".*?" + [regex]::Escape($endMarker)
    
    if ($content -match $pattern) {
        $newContent = [regex]::Replace($content, $pattern, $linksContent)
    } else {
        $newContent = $content.TrimEnd() + "`n`n" + $linksContent + "`n"
    }

    if ($newContent -ne $content) {
        Set-Content -Path $mdFile.FullName -Value $newContent -Encoding UTF8
        $updatedCount++
    }
}

Write-Host "Done! Updated $updatedCount files."
