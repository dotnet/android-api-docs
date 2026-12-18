<#
.SYNOPSIS
Lists removed or changed documentation sentences that need a source-backed reason.

.DESCRIPTION
Compares the merge base of -Base and HEAD with the working tree. If you give -Head,
compares the merge base of -Base and -Head with -Head. Examines the text in <Docs>
elements. Writes each complete sentence that has a removed or changed line and that
mentions an API, an Android version, "only", "may", a permission, an exception or a
qualifier such as "unless", "at least", "null" or "not". The line number is the line
where the sentence starts in the merge-base file. The script does not write a sentence
that the changed lines of the new file contain without change, for example a sentence
that only has new line breaks. A sentence that repeats in one file shows one time,
with a count such as (x3). Read ../references/claim-review.md before you use the output.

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
# Start a new sentence before these tags. Keep them, because they identify the parameter or the exception type.
$keepTag = '<(?:param|typeparam|exception)\b[^>]*>'
# A cut also removes the white space around it, so a sentence does not start or end with white space.
$boundary = [regex]::new("\s*(?:(?:$splitTag)\s*)+|\s*(?=$keepTag)|(?<=[.!?])\s+(?=[A-Z<])|\z")
$docsBlock = [regex]::new('(?s)<Docs>(.*?)</Docs>')

# $text is one side of the diff. Each line starts with a diff mark: ' ', '-' or '+'.
# Returns each complete sentence in a <Docs> element that includes a line with $mark.
# Index is the position of the sentence in $text.
function Get-ChangedSentences([string] $text, [string] $mark) {
    # The character ranges of the changed lines, in order.
    $starts = [Collections.Generic.List[int]]::new()
    $ends = [Collections.Generic.List[int]]::new()
    foreach ($line in [regex]::Matches($text, "(?m)^[$mark].*")) {
        $starts.Add($line.Index)
        $ends.Add($line.Index + $line.Length)
    }
    if ($starts.Count -eq 0) { return }

    # Replace each diff mark with a space. This keeps the positions.
    $clean = $text -replace '(?m)^.', ' '
    foreach ($docs in $docsBlock.Matches($clean)) {
        $body = $docs.Groups[1]
        $k = $ends.BinarySearch($body.Index)
        if ($k -lt 0) { $k = -bnot $k }
        if ($k -ge $ends.Count -or $starts[$k] -ge $body.Index + $body.Length) { continue }

        $value = $body.Value
        $from = 0
        # The last cut (\z) ends the last sentence.
        foreach ($cut in $boundary.Matches($value)) {
            $to = $cut.Index
            if ($to -gt $from) {
                # Find the first changed line that does not end before the sentence.
                $start = $body.Index + $from
                $k = $ends.BinarySearch($start)
                if ($k -lt 0) { $k = -bnot $k }
                if ($k -lt $ends.Count -and $starts[$k] -lt $body.Index + $to) {
                    [pscustomobject]@{ Index = $start; Sentence = $value.Substring($from, $to - $from) -replace '\s+', ' ' }
                }
            }
            $from = $to + $cut.Length
        }
    }
}

$tip = if ($Head) { $Head } else { 'HEAD' }
$mergeBase = git merge-base $Base $tip
if ($LASTEXITCODE -ne 0 -or -not $mergeBase) { throw "Cannot find the merge base of '$Base' and '$tip'." }
$mergeBase = $mergeBase.Trim()

# Use a very large context, so that the diff contains the full old file and the full new file.
$diffArgs = @('-c', 'core.quotepath=off', 'diff', '--no-color', '--no-ext-diff', '--no-renames', '--unified=1000000', $mergeBase)
if ($Head) { $diffArgs += $Head }
$diffArgs += @('--') + $Path

$oldEncoding = [Console]::OutputEncoding
[Console]::OutputEncoding = [Text.Encoding]::UTF8
try {
    $diff = (& git @diffArgs) -join "`n"
    if ($LASTEXITCODE -ne 0) { throw 'git diff failed.' }
} finally {
    [Console]::OutputEncoding = $oldEncoding
}

$results = [ordered]@{}
foreach ($chunk in $diff -split '(?m)^diff --git ') {
    $hunk = [regex]::Match($chunk, '(?m)^@@ .*\n')
    if (-not $hunk.Success) { continue }
    $file = [regex]::Match($chunk, '(?m)^\+\+\+ (?:b/)?(.*)').Groups[1].Value
    if ($file -eq '/dev/null') { $file = [regex]::Match($chunk, '(?m)^--- (?:a/)?(.*)').Groups[1].Value }
    $body = $chunk.Substring($hunk.Index + $hunk.Length)
    if ($body -match '(?m)^@@ ') { throw "$file has more than one diff hunk." }

    # Remove the added lines to get the old file. Remove the removed lines to get the new file.
    $old = $body -replace '(?m)^[+\\].*\n?', ''
    if ($old -notmatch '(?m)^-') { continue }
    $new = $body -replace '(?m)^[-\\].*\n?', ''

    # A sentence is kept when a changed part of the new file contains it without change.
    $kept = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($sentence in Get-ChangedSentences $new '+') { [void] $kept.Add($sentence.Sentence) }
    foreach ($sentence in Get-ChangedSentences $old '-') {
        if ($kept.Contains($sentence.Sentence)) { continue }
        $hits = @(foreach ($rule in $rules.Keys) { if ($sentence.Sentence -match $rules[$rule]) { $rule } })
        if ($hits.Count -eq 0) { continue }
        # Overloads often repeat a sentence. Write it one time for each file.
        $key = "$file`n$($sentence.Sentence)"
        if ($results.Contains($key)) { $results[$key].Count++; continue }
        # The line number is 1 more than the number of line breaks before the sentence.
        $line = 1 + $sentence.Index - $old.Substring(0, $sentence.Index).Replace("`n", '').Length
        $results[$key] = [pscustomobject]@{ File = $file; Line = $line; Count = 1; Hits = $hits -join ','; Sentence = $sentence.Sentence }
    }
}

foreach ($result in $results.Values) {
    $more = if ($result.Count -gt 1) { " (x$($result.Count))" } else { '' }
    '{0}:{1} [{2}]{3} {4}' -f $result.File, $result.Line, $result.Hits, $more, $result.Sentence
}

Write-Host "$($results.Count) removed or changed sentences need a source-backed reason (merge base $($mergeBase.Substring(0, 12)))."
