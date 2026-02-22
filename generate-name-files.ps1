$VaultPath = "d:\Physical BackUp ONEDRIVE\OneDrive\1_Obsidian Vaults\quran-obsidian-template-main"
$JsonPath = Join-Path $VaultPath "data\asma-ul-husna.json"
$NamesDir = Join-Path $VaultPath "Concepts\Names of Allah"

if (-not (Test-Path $JsonPath)) {
    Write-Error "JSON file not found at $JsonPath"
    exit
}

if (-not (Test-Path $NamesDir)) {
    New-Item -ItemType Directory -Path $NamesDir -Force
}

$namesJson = Get-Content $JsonPath -Raw -Encoding UTF8 | ConvertFrom-Json

$createdCount = 0

foreach ($nameObj in $namesJson) {
    $englishName = $nameObj.english_roman
    $arabic = $nameObj.arabic
    $meanings = $nameObj.english -join ", "
    $info = $nameObj.english_info
    
    $links = @()
    foreach ($ref in $nameObj.reference) {
        if ($ref -match "\[\[\d+-\d+\]\]") {
            $matches = [regex]::Matches($ref, "\[\[\d+-\d+\]\]")
            foreach ($m in $matches) {
                $links += $m.Value
            }
        }
    }

    $linksContent = ""
    if ($links.Count -gt 0) {
        $uniqueLinks = $links | Sort-Object -Unique
        $linksContent = "`n`n## Mentions dans le Coran`n" + ($uniqueLinks -join " ")
    }

    $mdContent = @"
# $englishName ($arabic)

**Meanings:** $meanings

> $info

$linksContent
"@

    $fileName = "$englishName ($($nameObj.arabic_msa)).md"
    # Basic filename sanitization
    $fileName = $fileName -replace '[\\/:*?"<>|]', '_'
    $filePath = Join-Path $NamesDir $fileName
    
    Set-Content -Path $filePath -Value $mdContent -Encoding UTF8
    $createdCount++
}

Write-Host "Done! Created $createdCount Name of Allah files in $NamesDir"
