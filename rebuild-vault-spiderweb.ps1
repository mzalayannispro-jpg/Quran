$VaultPath = "d:\Physical BackUp ONEDRIVE\OneDrive\1_Obsidian Vaults\quran-obsidian-template-main"
$ConceptsJsonPath = Join-Path $VaultPath "data\ontology-concepts.json"
$NamesJsonPath = Join-Path $VaultPath "data\asma-ul-husna.json"
$QuranJsonUrl = "https://cdn.jsdelivr.net/npm/quran-json@3.1.2/dist/quran_en.json"

function Set-Content-UTF8-Simple($Path, $Text) {
    [System.IO.File]::WriteAllText($Path, $Text, (New-Object System.Text.UTF8Encoding($false)))
}

Write-Host "Fetching Quran data..."
try {
    $quranData = Invoke-RestMethod -Uri $QuranJsonUrl
    $concepts = Get-Content $ConceptsJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
    $names = Get-Content $NamesJsonPath -Raw -Encoding UTF8 | ConvertFrom-Json
} catch {
    Write-Error "Failed to load data: $_"
    exit
}

$ayatToEntities = @{}
Write-Host "Mapping Concepts..."
foreach ($c in $concepts) {
    $searchText = $c.concept_en
    $pattern = "\b" + [regex]::Escape($searchText) + "\b"
    $linkTarget = "$($c.concept_en) ($($c.concept_ar))"
    foreach ($surah in $quranData) {
        foreach ($v in $surah.verses) {
            if ($v.translation -match $pattern) {
                $ref = "$($surah.id)-$($v.id)"
                if (-not $ayatToEntities.ContainsKey($ref)) { $ayatToEntities[$ref] = New-Object System.Collections.Generic.List[string] }
                if ($ayatToEntities[$ref] -notcontains $linkTarget) { $ayatToEntities[$ref].Add($linkTarget) }
            }
        }
    }
}

Write-Host "Mapping Names..."
foreach ($n in $names) {
    $linkTarget = "$($n.english_roman) ($($n.arabic_msa))"
    foreach ($refLink in $n.reference) {
        if ($refLink -match "\[\[(\d+-\d+)\]\]") {
            $ref = $matches[1]
            if (-not $ayatToEntities.ContainsKey($ref)) { $ayatToEntities[$ref] = New-Object System.Collections.Generic.List[string] }
            if ($ayatToEntities[$ref] -notcontains $linkTarget) { $ayatToEntities[$ref].Add($linkTarget) }
        }
    }
}

Write-Host "Processing Surahs..."
$surahsDir = Join-Path $VaultPath "Surahs"
$surahFolders = Get-ChildItem -Path $surahsDir -Directory | Sort-Object { [int]($_.Name -split " ")[0] }

$indexContent = "# Coran Index`n`n"

foreach ($folder in $surahFolders) {
    $folderName = $folder.Name
    $indexContent += "- [[Surahs/$folderName/$folderName|$folderName]]`n"
    
    $hubFileName = "$folderName.md"
    $hubFilePath = Join-Path $folder.FullName $hubFileName
    $ayats = Get-ChildItem -Path $folder.FullName -File -Filter "*.md" | Where-Object { $_.Name -match "^\d+-\d+\.md$" } | Sort-Object { [int]($_.BaseName -split "-")[1] }
    
    # Rebuild Hub
    $hubBody = "# $folderName`n`n## Ayats`n"
    foreach ($a in $ayats) { $hubBody += "- [[$($a.BaseName)]]`n" }
    Set-Content-UTF8-Simple $hubFilePath $hubBody
    
    foreach ($a in $ayats) {
        try {
            $ref = $a.BaseName
            $content = Get-Content $a.FullName -Raw -Encoding UTF8
            
            # Clean old mess
            $clean = $content -replace "(?s)<!-- .*? -->", ""
            $clean = $clean -replace "(?m)^## Concepts & Noms.*", ""
            $clean = $clean -replace "(?m)^#### Surah:.*", ""
            $clean = $clean -replace "(?m)^#### Concepts:.*", ""
            
            $footer = "`n`n---`n"
            $footer += "#### Surah: [[$folderName|Sourate $folderName]]`n"
            if ($ayatToEntities.ContainsKey($ref)) {
                $eLinks = @()
                foreach ($e in ($ayatToEntities[$ref] | Sort-Object)) { $eLinks += "[[$e]]" }
                $footer += "#### Concepts: " + ($eLinks -join " ") + "`n"
            }
            Set-Content-UTF8-Simple $a.FullName ($clean.TrimEnd() + $footer)
        } catch {
            Write-Warning "Skip $ref : $_"
        }
    }
    Write-Host "Surah $($folder.Name) done."
}

Set-Content-UTF8-Simple (Join-Path $VaultPath "Coran.md") $indexContent

Write-Host "Updating Concept Files..."
foreach ($c in $concepts) {
    $target = "$($c.concept_en) ($($c.concept_ar))"
    $destFile = Get-ChildItem -Path (Join-Path $VaultPath $c.path) -Filter "$($c.concept_en) (*).md" | Select-Object -First 1
    if ($null -eq $destFile) { continue }
    
    $links = New-Object System.Collections.Generic.List[string]
    foreach ($r in $ayatToEntities.Keys) {
        if ($ayatToEntities[$r] -contains $target) { $links.Add("[[$r]]") }
    }
    
    if ($links.Count -gt 0) {
        $cContent = Get-Content $destFile.FullName -Raw -Encoding UTF8
        $cClean = $cContent -replace "(?s)## Mentions Coran.*", ""
        $formatted = @()
        for($i=0; $i -lt $links.Count; $i+=10) { 
            $end = [Math]::Min($i+9, $links.Count-1)
            $formatted += ($links[$i..$end] -join " ") 
        }
        $newC = $cClean.TrimEnd() + "`n`n## Mentions Coran`n" + ($formatted -join "`n")
        Set-Content-UTF8-Simple $destFile.FullName $newC
    }
}

Write-Host "ALL DONE. Everything is connected."
