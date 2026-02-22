$VaultPath = "d:\Physical BackUp ONEDRIVE\OneDrive\1_Obsidian Vaults\quran-obsidian-template-main"
$ConceptsJsonPath = Join-Path $VaultPath "data\ontology-concepts.json"
$NamesJsonPath = Join-Path $VaultPath "data\asma-ul-husna.json"
$QuranJsonUrl = "https://cdn.jsdelivr.net/npm/quran-json@3.1.2/dist/quran_en.json"

Write-Host "Fetching Quran data..."
$quranData = Invoke-RestMethod -Uri $QuranJsonUrl

$concepts = Get-Content $ConceptsJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
$names = Get-Content $NamesJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json

$ayatToEntities = @{}

Write-Host "Mapping entities to ayats..."

# Map Concepts to Ayats
foreach ($c in $concepts) {
    $searchText = $c.concept_en
    $escaped = [regex]::Escape($searchText)
    $pattern = "\b$escaped\b"
    
    foreach ($surah in $quranData) {
        foreach ($verse in $surah.verses) {
            if ($verse.translation -match $pattern) {
                $ref = "$($surah.id)-$($verse.id)"
                if (-not $ayatToEntities.ContainsKey($ref)) { $ayatToEntities[$ref] = New-Object System.Collections.Generic.List[string] }
                
                # Format link to the concept file
                # The concept filename is "$conceptEn ($conceptAr).md"
                $linkText = "$($c.concept_en) ($($c.concept_ar))"
                if ($ayatToEntities[$ref] -notcontains $linkText) { $ayatToEntities[$ref].Add($linkText) }
            }
        }
    }
}

# Map Names of Allah to Ayats
foreach ($n in $names) {
    # Names are already linked in the reference field
    foreach ($refLink in $n.reference) {
        if ($refLink -match "\[\[(\d+-\d+)\]\]") {
            $ref = $matches[1]
            if (-not $ayatToEntities.ContainsKey($ref)) { $ayatToEntities[$ref] = New-Object System.Collections.Generic.List[string] }
            
            $linkText = "$($n.english_roman) ($($n.arabic_msa))"
            if ($ayatToEntities[$ref] -notcontains $linkText) { $ayatToEntities[$ref].Add($linkText) }
        }
    }
}

Write-Host "Updating Ayat files..."

$surahsDir = Join-Path $VaultPath "Surahs"
$ayatFiles = Get-ChildItem -Path $surahsDir -Recurse -File -Filter "*.md" | Where-Object { $_.Name -match "^\d+-\d+\.md$" }

foreach ($f in $ayatFiles) {
    $ref = $f.BaseName
    if ($ayatToEntities.ContainsKey($ref)) {
        $entities = $ayatToEntities[$ref] | Sort-Object
        
        $content = Get-Content $f.FullName -Raw -Encoding UTF8
        
        $startMarker = "<!-- ENTITY-LINKS:START -->"
        $endMarker = "<!-- ENTITY-LINKS:END -->"
        
        $linkList = @()
        foreach ($e in $entities) { $linkList += "[[$e]]" }
        
        $linkBlock = "`n`n## Concepts & Noms liés`n" + $startMarker + "`n" + ($linkList -join " ") + "`n" + $endMarker
        
        $pattern = "(?s)" + [regex]::Escape($startMarker) + ".*?" + [regex]::Escape($endMarker)
        
        if ($content -match $pattern) {
            $newContent = [regex]::Replace($content, $pattern, $linkBlock)
        }
        else {
            $newContent = $content.TrimEnd() + $linkBlock
        }
        
        if ($newContent -ne $content) {
            Set-Content -Path $f.FullName -Value $newContent -Encoding UTF8
        }
    }
}

Write-Host "Done!"
