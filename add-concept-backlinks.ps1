$VaultPath = "d:\Physical BackUp ONEDRIVE\OneDrive\1_Obsidian Vaults\quran-obsidian-template-main"
$ConceptsJsonPath = Join-Path $VaultPath "data\ontology-concepts.json"
$QuranJsonUrl = "https://cdn.jsdelivr.net/npm/quran-json@3.1.2/dist/quran_en.json"

if (-not (Test-Path $ConceptsJsonPath)) {
    Write-Error "Concepts JSON file not found at $ConceptsJsonPath"
    exit
}

Write-Host "Fetching Quran data..."
$quranData = Invoke-RestMethod -Uri $QuranJsonUrl
Write-Host "Done fetching."

$concepts = Get-Content $ConceptsJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json

$startMarker = "<!-- CONCEPT-LINKS:START -->"
$endMarker = "<!-- CONCEPT-LINKS:END -->"

$updatedCount = 0

foreach ($concept in $concepts) {
    $conceptEn = $concept.concept_en
    $conceptPath = Join-Path $VaultPath $concept.path
    $mdFileName = "$conceptEn ($($concept.concept_ar)).md"
    $mdFilePath = Join-Path $conceptPath $mdFileName
    
    # Check if file exists (some names might vary slightly due to special chars)
    if (-not (Test-Path $mdFilePath)) {
        # Fallback search
        $mdFile = Get-ChildItem -Path $conceptPath -Filter "$conceptEn *.md" | Select-Object -First 1
        if ($null -eq $mdFile) {
            Write-Warning "Could not find MD file for concept: $conceptEn"
            continue
        }
        $mdFilePath = $mdFile.FullName
    }

    Write-Host "Processing concept: $conceptEn"
    
    $links = New-Object System.Collections.Generic.List[string]
    
    foreach ($surah in $quranData) {
        foreach ($verse in $surah.verses) {
            # Use regex for exact word match, case-insensitive
            # Escaping the concept just in case
            $escapedConcept = [regex]::Escape($conceptEn)
            $pattern = "\b$escapedConcept\b"
            
            if ($verse.translation -match $pattern) {
                $links.Add("[[$($surah.id)-$($verse.id)]]")
            }
        }
    }

    if ($links.Count -eq 0) { continue }

    # Limit links to avoid cluttering if it's too common
    $maxLinks = 50
    $linksToShow = $links | Select-Object -First $maxLinks
    
    # Format links in lines of 10 for readability
    $formattedLinks = @()
    for ($i = 0; $i -lt $linksToShow.Count; $i += 10) {
        $end = [Math]::Min($i + 9, $linksToShow.Count - 1)
        $formattedLinks += ($linksToShow[$i..$end] -join " ")
    }
    
    $linksContent = "## Mentions dans le Coran`n" + $startMarker + "`n" + ($formattedLinks -join "`n") + "`n" + $endMarker

    $content = Get-Content $mdFilePath -Raw -Encoding UTF8
    $pattern = "(?s)" + [regex]::Escape($startMarker) + ".*?" + [regex]::Escape($endMarker)
    
    if ($content -match $pattern) {
        $newContent = [regex]::Replace($content, $pattern, $linksContent)
    } else {
        $newContent = $content.TrimEnd() + "`n`n" + $linksContent + "`n"
    }

    if ($newContent -ne $content) {
        Set-Content -Path $mdFilePath -Value $newContent -Encoding UTF8
        $updatedCount++
    }
}

Write-Host "Done! Updated $updatedCount concepts."
