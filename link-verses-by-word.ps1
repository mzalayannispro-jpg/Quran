param(
    [string]$VaultPath = (Split-Path -Parent $MyInvocation.MyCommand.Path),
    [ValidateSet('Arabic','English','Both')]
    [string]$Language = 'Arabic',
    [int]$MinSharedWords = 1,
    [int]$MaxLinksPerVerse = 12,
    [int]$SkipVeryCommonTokenOver = 180
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

function New-StringHashSet {
    $set = New-Object 'System.Collections.Generic.HashSet[string]'
    return ,$set
}

function Add-RangeToSet([System.Collections.Generic.HashSet[string]]$Set, [string[]]$Values) {
    foreach ($v in $Values) {
        if (-not [string]::IsNullOrWhiteSpace($v)) {
            [void]$Set.Add($v)
        }
    }
}

$arabicStop = New-StringHashSet
Add-RangeToSet $arabicStop @(
    'و','ف','ثم','او','أو','في','من','الى','إلى','على','عن','ما','لا','لم','لن','قد','بل','ان','إن',
    'هو','هي','هم','هن','هذا','هذه','ذلك','تلك','كل','كان','كانت','الله','الذي','الذين','التي'
)

$englishStop = New-StringHashSet
Add-RangeToSet $englishStop @(
    'the','and','or','of','to','in','for','on','with','by','from','at','is','are','was','were','be',
    'been','being','that','this','these','those','it','its','as','an','a','not','but','if','then',
    'you','your','they','their','them','we','our','he','she','his','her','allah'
)

function Normalize-Arabic([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return '' }
    $t = $Text
    $t = $t -replace '[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED]', ''
    $t = $t -replace '[\u0640]', ''
    $t = $t -replace '[أإآٱ]', 'ا'
    $t = $t -replace 'ى', 'ي'
    $t = $t -replace 'ؤ', 'و'
    $t = $t -replace 'ئ', 'ي'
    $t = $t -replace '[^\p{IsArabic}\s]', ' '
    $t = $t -replace '\s+', ' '
    return $t.Trim()
}

function Get-ArabicTokens([string]$Text) {
    $normalized = Normalize-Arabic $Text
    $set = New-StringHashSet
    if ($normalized.Length -eq 0) { return @() }
    foreach ($tok in ($normalized -split ' ')) {
        if ($tok.Length -lt 2) { continue }
        if ($arabicStop.Contains($tok)) { continue }
        [void]$set.Add($tok)
    }
    return @($set)
}

function Get-EnglishTokens([string]$Text) {
    if ([string]::IsNullOrWhiteSpace($Text)) { return @() }
    $t = $Text.ToLowerInvariant()
    $t = $t -replace "[^a-z0-9\s'-]", ' '
    $t = $t -replace '\s+', ' '
    $set = New-StringHashSet
    foreach ($raw in ($t.Trim() -split ' ')) {
        $tok = $raw.Trim("'", '-')
        if ($tok.Length -lt 3) { continue }
        if ($englishStop.Contains($tok)) { continue }
        [void]$set.Add($tok)
    }
    return @($set)
}

function Get-FirstMatchValue([string]$Text, [string]$Pattern, [string]$GroupName) {
    $m = [regex]::Match($Text, $Pattern, [System.Text.RegularExpressions.RegexOptions]::Multiline -bor [System.Text.RegularExpressions.RegexOptions]::Singleline)
    if ($m.Success) { return $m.Groups[$GroupName].Value.Trim() }
    return ''
}

function Parse-VerseFile([string]$Path) {
    $content = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
    $baseName = [System.IO.Path]::GetFileNameWithoutExtension($Path)
    if ($baseName -notmatch '^(\d+)-(\d+)$') { return $null }

    $surahId = [int]$matches[1]
    $ayahId = [int]$matches[2]
    $arabic = Get-FirstMatchValue $content '^#\s+(?<arabic>.+)$' 'arabic'
    $translation = Get-FirstMatchValue $content '^#\s+.+?\r?\n\r?\n(?<translation>.+?)(?:\r?\n|$)' 'translation'

    $tokenSet = New-StringHashSet
    if ($Language -eq 'Arabic' -or $Language -eq 'Both') {
        Add-RangeToSet $tokenSet (Get-ArabicTokens $arabic)
    }
    if ($Language -eq 'English' -or $Language -eq 'Both') {
        Add-RangeToSet $tokenSet (Get-EnglishTokens $translation)
    }

    [pscustomobject]@{
        Path        = $Path
        BaseName    = $baseName
        Ref         = ('{0}:{1}' -f $surahId, $ayahId)
        Arabic      = $arabic
        Translation = $translation
        Tokens      = @($tokenSet)
        Content     = $content
    }
}

$surahsPath = Join-Path $VaultPath 'Surahs'
if (-not (Test-Path -LiteralPath $surahsPath)) {
    throw "Dossier 'Surahs' introuvable dans: $VaultPath"
}

$verseFiles = Get-ChildItem -LiteralPath $surahsPath -Recurse -File -Filter *.md
$verses = New-Object 'System.Collections.Generic.List[object]'
foreach ($f in $verseFiles) {
    $v = Parse-VerseFile -Path $f.FullName
    if ($null -ne $v) { [void]$verses.Add($v) }
}

if ($verses.Count -eq 0) {
    throw 'Aucun fichier de verset trouve dans Surahs/.'
}

$index = @{}
foreach ($v in $verses) {
    foreach ($tok in $v.Tokens) {
        if (-not $index.ContainsKey($tok)) {
            $index[$tok] = New-Object 'System.Collections.Generic.List[object]'
        }
        [void]$index[$tok].Add($v)
    }
}

$related = @{}
foreach ($tok in $index.Keys) {
    $bucket = $index[$tok]
    if ($bucket.Count -gt $SkipVeryCommonTokenOver) { continue }
    for ($i = 0; $i -lt $bucket.Count; $i++) {
        for ($j = $i + 1; $j -lt $bucket.Count; $j++) {
            $a = $bucket[$i]
            $b = $bucket[$j]

            if (-not $related.ContainsKey($a.BaseName)) { $related[$a.BaseName] = @{} }
            if (-not $related[$a.BaseName].ContainsKey($b.BaseName)) {
                $related[$a.BaseName][$b.BaseName] = [pscustomobject]@{ Count = 0; Tokens = (New-Object 'System.Collections.Generic.List[string]'); Target = $b }
            }
            $entryAB = $related[$a.BaseName][$b.BaseName]
            $entryAB.Count++
            [void]$entryAB.Tokens.Add($tok)

            if (-not $related.ContainsKey($b.BaseName)) { $related[$b.BaseName] = @{} }
            if (-not $related[$b.BaseName].ContainsKey($a.BaseName)) {
                $related[$b.BaseName][$a.BaseName] = [pscustomobject]@{ Count = 0; Tokens = (New-Object 'System.Collections.Generic.List[string]'); Target = $a }
            }
            $entryBA = $related[$b.BaseName][$a.BaseName]
            $entryBA.Count++
            [void]$entryBA.Tokens.Add($tok)
        }
    }
}

$startMarker = '<!-- AUTO-VERSE-LINKS:START -->'
$endMarker   = '<!-- AUTO-VERSE-LINKS:END -->'
$utf8NoBom = New-Object System.Text.UTF8Encoding($false)
$updated = 0

foreach ($v in $verses) {
    $rels = @()
    if ($related.ContainsKey($v.BaseName)) {
        $rels = $related[$v.BaseName].Values |
            Where-Object { $_.Count -ge $MinSharedWords } |
            Sort-Object @{Expression='Count';Descending=$true}, @{Expression={ $_.Target.Ref };Descending=$false} |
            Select-Object -First $MaxLinksPerVerse
    }

    $nl = if ($v.Content.Contains("`r`n")) { "`r`n" } else { "`n" }
    $lines = New-Object 'System.Collections.Generic.List[string]'
    [void]$lines.Add($startMarker)
    [void]$lines.Add('## Versets lies (auto)')
    if ($rels.Count -eq 0) {
        [void]$lines.Add('_Aucune correspondance selon les reglages actuels._')
    }
    else {
        foreach ($r in $rels) {
            $uniqTokens = @($r.Tokens | Sort-Object -Unique)
            $preview = ($uniqTokens | Select-Object -First 6) -join ', '
            if ($uniqTokens.Count -gt 6) { $preview += ', ...' }
            [void]$lines.Add(('- [[{0}]] ({1} mot(s) commun(s): {2})' -f $r.Target.BaseName, $r.Count, $preview))
        }
    }
    [void]$lines.Add($endMarker)
    $block = $lines -join $nl

    $newContent = $v.Content
    $markerPattern = '(?s)<!-- AUTO-VERSE-LINKS:START -->.*?<!-- AUTO-VERSE-LINKS:END -->'
    if ([regex]::IsMatch($newContent, $markerPattern)) {
        $newContent = [regex]::Replace($newContent, $markerPattern, [System.Text.RegularExpressions.MatchEvaluator]{ param($m) $block })
    }
    else {
        $trimmed = $newContent.TrimEnd("`r", "`n")
        $newContent = $trimmed + $nl + $nl + $block + $nl
    }

    if ($newContent -ne $v.Content) {
        [System.IO.File]::WriteAllText($v.Path, $newContent, $utf8NoBom)
        $updated++
    }
}

Write-Host ("Versets analyses: {0}" -f $verses.Count)
Write-Host ("Fichiers mis a jour: {0}" -f $updated)
Write-Host ("Mode: {0} | MinSharedWords={1} | MaxLinksPerVerse={2}" -f $Language, $MinSharedWords, $MaxLinksPerVerse)


