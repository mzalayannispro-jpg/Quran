$VaultPath = "d:\Physical BackUp ONEDRIVE\OneDrive\1_Obsidian Vaults\quran-obsidian-template-main"
$JsonPath = Join-Path $VaultPath "data\ontology-concepts.json"

if (-not (Test-Path $JsonPath)) {
    Write-Error "JSON not found."
    exit
}

$concepts = Get-Content $JsonPath -Raw -Encoding UTF8 | ConvertFrom-Json

$fixedCount = 0

foreach ($c in $concepts) {
    # Expected filename: "ConceptEn (ConceptAr).md"
    $cleanName = "$($c.concept_en) ($($c.concept_ar)).md"
    $parentPath = Join-Path $VaultPath $c.path
    
    if (-not (Test-Path $parentPath)) { continue }
    
    # Search for any file starting with "ConceptEn (" in that directory
    $searchPart = "$($c.concept_en) (*.md"
    $files = Get-ChildItem -Path $parentPath -Filter $searchPart
    
    foreach ($f in $files) {
        if ($f.Name -ne $cleanName) {
            $dest = Join-Path $parentPath $cleanName
            # If destination already exists with correct name, just delete the mangled one
            if (Test-Path $dest) {
                Remove-Item $f.FullName -Force
                Write-Host "Removed duplicate mangled file: $($f.Name)"
            }
            else {
                Rename-Item -Path $f.FullName -NewName $cleanName -Force
                Write-Host "Renamed $($f.Name) -> $cleanName"
                $fixedCount++
            }
        }
    }
}

Write-Host "Done! Fixed $fixedCount filenames."
