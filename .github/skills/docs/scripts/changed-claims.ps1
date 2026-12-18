<#
.SYNOPSIS
Lists removed or changed documentation sentences that need a source-backed reason.

.DESCRIPTION
Compares the merge base of -Base and HEAD with the working tree. If you give -Head,
compares the merge base of -Base and -Head with -Head. Writes each removed or changed
sentence that mentions an API, an Android version, "only", "may", a permission, an
exception or a qualifier such as "unless", "at least", "null" or "not". The script
does not write a sentence that the diff adds again, without change, in the same file.
A sentence that repeats in one file shows one time, with a count such as (x3).
Read ../references/claim-review.md before you use the output.

.EXAMPLE
pwsh .github/skills/docs/scripts/changed-claims.ps1

.EXAMPLE
pwsh .github/skills/docs/scripts/changed-claims.ps1 -Head HEAD -Path docs/xml/Java.Time
#>
param(
    [string] $Base = 'origin/main',
    [string] $Head = '',
    [string[]] $Path = @('docs/xml')
)

$ErrorActionPreference = 'Stop'

$rules = [ordered]@{
    api        = '<see\s|<seealso\s|<c>|<paramref\s|<typeparamref\s|langword=|\b\w+\(\)'
    version    = '\bAndroid\s+\d|\bAPI\s*(level\s*)?\d|\bAPI\s+levels?\b|\btarget(s|ing|ed)?\s+(SDK|API)|\btargetSdk|\bminSdk|BuildVersionCodes|VERSION_CODES'
    only       = '\bonly\b'
    may        = '\bmay\b'
    permission = '\bpermissions?\b|Manifest\.Permission'
    exception  = 'Exception\b|\bthrows?\b|\bthrown\b|<exception\s'
    qualifier  = '\b(?:unless|except|at least|at most|never|always|zero|negative|positive|non-?negative|null|must|cannot|not)\b'
}

$splitTag = '</?(?:para|summary|remarks|returns|value|example|list|item|term|description|listheader|code)\b[^>]*>|</(?:param|typeparam|exception)>'
# Keep these opening tags. They identify the parameter or the exception type.
$keepTag = '<(?:param|typeparam|exception)\b[^>]*>'

function Get-Flat([string] $text) {
    return ($text -replace '\s+', ' ' -replace $splitTag, "`n" -replace $keepTag, "`n`$0" -replace ' ?\n ?', "`n").Trim()
}

function Get-Sentences([string] $text) {
    return [regex]::Split((Get-Flat $text), '\n+|(?<=[.!?])\s+(?=[A-Z<])') | Where-Object { $_.Trim().Length -gt 0 }
}

$tip = if ($Head) { $Head } else { 'HEAD' }
$mergeBase = git merge-base $Base $tip
if ($LASTEXITCODE -ne 0 -or -not $mergeBase) { throw "Cannot find the merge base of '$Base' and '$tip'." }
$mergeBase = $mergeBase.Trim()

$diffArgs = @('-c', 'core.quotepath=off', 'diff', '--no-color', '--no-ext-diff', '--unified=0', $mergeBase)
if ($Head) { $diffArgs += $Head }
$diffArgs += @('--') + $Path

$oldEncoding = [Console]::OutputEncoding
[Console]::OutputEncoding = [Text.Encoding]::UTF8
try {
    $lines = & git @diffArgs
    if ($LASTEXITCODE -ne 0) { throw 'git diff failed.' }
} finally {
    [Console]::OutputEncoding = $oldEncoding
}

# A block is a run of removed lines. It keeps the old line number of its first line.
$files = [ordered]@{}
$current = $null
$block = $null
$oldLine = 0

function Close-Block {
    if ($script:block) { $script:current.Removed.Add($script:block) }
    $script:block = $null
}

foreach ($line in $lines) {
    if ($line.StartsWith('diff --git ')) {
        Close-Block
        $current = $null
    } elseif ($line.StartsWith('+++ ')) {
        $name = $line.Substring(4)
        if ($name.StartsWith('b/')) { $name = $name.Substring(2) }
        $current = [pscustomobject]@{ Removed = [Collections.Generic.List[object]]::new(); Added = [Text.StringBuilder]::new() }
        $files[$name] = $current
    } elseif ($null -eq $current) {
        continue
    } elseif ($line -match '^@@ -(\d+)') {
        Close-Block
        $oldLine = [int] $Matches[1]
    } elseif ($line.StartsWith('-')) {
        if (-not $block) { $block = [pscustomobject]@{ Line = $oldLine; Lines = [Collections.Generic.List[string]]::new() } }
        $block.Lines.Add($line.Substring(1))
        $oldLine++
    } elseif ($line.StartsWith('+')) {
        [void] $current.Added.Append(' ').Append($line.Substring(1))
    }
}
Close-Block

$results = [ordered]@{}
foreach ($file in $files.Keys) {
    $entry = $files[$file]
    if ($entry.Removed.Count -eq 0) { continue }
    $added = Get-Flat $entry.Added.ToString()
    foreach ($removed in $entry.Removed) {
        $raw = $removed.Lines -join "`n"
        $searchFrom = 0
        foreach ($sentence in Get-Sentences $raw) {
            # Find the old line where the sentence starts. The sentence can wrap.
            $start = [regex]::Escape($sentence.Substring(0, [Math]::Min(40, $sentence.Length))) -replace '\\ ', '\s+'
            $match = [regex]::new($start).Match($raw, $searchFrom)
            $offset = 0
            if ($match.Success) {
                $searchFrom = $match.Index + 1
                $offset = ([regex]::Matches($raw.Substring(0, $match.Index), "`n")).Count
            }
            if ($added.Contains($sentence)) { continue }
            $hits = @($rules.Keys | Where-Object { $sentence -match $rules[$_] })
            if ($hits.Count -eq 0) { continue }
            # Overloads often repeat a sentence. Write it one time for each file.
            $key = "$file`n$sentence"
            if ($results.Contains($key)) { $results[$key].Count++; continue }
            $results[$key] = [pscustomobject]@{ File = $file; Line = $removed.Line + $offset; Count = 1; Hits = $hits -join ','; Sentence = $sentence }
        }
    }
}

foreach ($result in $results.Values) {
    $more = if ($result.Count -gt 1) { " (x$($result.Count))" } else { '' }
    '{0}:{1} [{2}]{3} {4}' -f $result.File, $result.Line, $result.Hits, $more, $result.Sentence
}

Write-Host "$($results.Count) removed or changed sentences need a source-backed reason (merge base $($mergeBase.Substring(0, 12)))."
