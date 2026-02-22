$VaultPath = "d:\Physical BackUp ONEDRIVE\OneDrive\1_Obsidian Vaults\quran-obsidian-template-main"
$SurahsDir = Join-Path $VaultPath "Surahs"

if (-not (Test-Path $SurahsDir)) {
    Write-Error "Surahs directory not found."
    exit
}

$surahFolders = Get-ChildItem -Path $SurahsDir -Directory

foreach ($folder in $surahFolders) {
    $folderName = $folder.Name
    # Expected format: "1 Al-Fatihah (The Opener)"
    # We want a hub file: "Surahs/1 Al-Fatihah (The Opener)/1 Al-Fatihah (The Opener).md"
    $hubFileName = "$folderName.md"
    $hubFilePath = Join-Path $folder.FullName $hubFileName
    
    $ayats = Get-ChildItem -Path $folder.FullName -File -Filter "*.md" | Where-Object { $_.Name -notmatch "^\d+\s" } | Sort-Object { [int]($_.BaseName -split "-")[1] }
    
    $hubContent = "# $folderName`n`n## Ayats`n"
    foreach ($ayat in $ayats) {
        $hubContent += "- [[$($ayat.BaseName)]]`n"
    }
    
    Set-Content -Path $hubFilePath -Value $hubContent -Encoding UTF8
    Write-Host "Created hub: $hubFileName"
    
    # Now link ayats back to the hub
    foreach ($ayat in $ayats) {
        $content = Get-Content $ayat.FullName -Raw -Encoding UTF8
        $backlink = "[[ $folderName | Surah $folderName ]]"
        
        $startMarker = "<!-- SURAH-BACKLINK:START -->"
        $endMarker = "<!-- SURAH-BACKLINK:END -->"
        $linkBlock = "`n`n" + $startMarker + "`n" + $backlink + "`n" + $endMarker
        
        $pattern = "(?s)" + [regex]::Escape($startMarker) + ".*?" + [regex]::Escape($endMarker)
        
        if ($content -match $pattern) {
            $newContent = [regex]::Replace($content, $pattern, $linkBlock)
        }
        else {
            $newContent = $content.TrimEnd() + $linkBlock
        }
        
        if ($newContent -ne $content) {
            Set-Content -Path $ayat.FullName -Value $newContent -Encoding UTF8
        }
    }
}
