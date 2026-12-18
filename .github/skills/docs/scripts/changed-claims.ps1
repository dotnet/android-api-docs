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
that the changed lines of the same member in the new file contain without change, for
example a sentence that only has new line breaks. A sentence that repeats in one file
shows one time, with a count such as (x3). Read ../references/claim-review.md before
you use the output.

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
    api        = '<see\s|<seealso\s|<c>|<paramref\s|<typeparamref\s|langword=|\b\w+\([^()]*\)|(?-i)\b[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)+\b'
    version    = '\bAndroid\s+\d|\bAPI\s*(level\s*)?\d|\bAPI\s+levels?\b|\btarget(s|ing|ed)?\s+(SDK|API)|\btargetSdk|\bminSdk|BuildVersionCodes|VERSION_CODES|\b(?:Cupcake|Donut|Eclair|Froyo|Gingerbread|Honeycomb|Ice Cream Sandwich|Jelly Bean|KitKat|Lollipop|Marshmallow|Nougat|Oreo|Pie)\b|(?-i)\bAndroid [A-Z]\b|\b[A-Z]\+(?!\w)'
    only       = '\bonly\b'
    may        = '\bmay\b'
    permission = '\bpermissions?\b|Manifest\.Permission|\brequires?\b'
    exception  = 'Exceptions?\b|\bthrows?\b|\bthrown\b|<exception\s'
    qualifier  = '\b(?:unless|except|at least|at most|never|always|zero|negative|positive|non-?negative|null|must|cannot|not|complete|empty|including|without)\b'
}

$splitTag = '</?(?:para|summary|remarks|returns|value|example|list|item|term|description|listheader|code)\b[^>]*>|</(?:param|typeparam|exception)>'
# Start a new sentence before these tags. Keep them, because they identify the parameter or the exception type.
$keepTag = '<(?:param|typeparam|exception)\b[^>]*>'
# A cut also removes the white space around it, so a sentence does not start or end with white space.
# A period after "e.g." or "i.e." does not end a sentence.
$boundary = [regex]::new("\s*(?:(?:$splitTag)\s*)+|\s*(?=$keepTag)|(?<=[.!?])(?<!\b(?i:e\.g|i\.e)\.)\s+(?=[A-Z<])|\z")
$docsBlock = [regex]::new('(?s)<Docs\b[^>]*>(.*?)</Docs>')
$docIdMark = 'Language="DocId" Value="'
# The documentation field of a sentence. A <param> or an <exception> tag also gives the name or the type.
$fieldTag = [regex]::new('<(?:summary|remarks|returns|value|param|typeparam|exception)\b[^>]*>')
$comment = [regex]::new('(?s)<!\[CDATA\[.*?\]\]>|<!--.*?-->')

# $text is one side of the diff. Each line starts with a diff mark: ' ', '-', '+' or '~'.
# '~' is an unchanged line next to added lines. Returns each complete sentence in a <Docs>
# element that includes a line with a mark in $marks. Index is the position of the sentence in $text.
function Get-ChangedSentences([string] $text, [string] $marks) {
    # The character ranges of the changed lines, in order.
    $starts = [Collections.Generic.List[int]]::new()
    $ends = [Collections.Generic.List[int]]::new()
    foreach ($line in [regex]::Matches($text, "(?m)^[$marks].*")) {
        $starts.Add($line.Index)
        $ends.Add($line.Index + $line.Length)
    }
    if ($starts.Count -eq 0) { return }

    # Replace each diff mark with a space, and each XML comment with spaces. This keeps the positions.
    $clean = $text -replace '(?m)^.', ' '
    if ($clean.Contains('<!--')) {
        $clean = $comment.Replace($clean, { param($m) if ($m.Value.StartsWith('<!--')) { $m.Value -replace '[^\n]', ' ' } else { $m.Value } })
    }
    foreach ($docs in $docsBlock.Matches($clean)) {
        $body = $docs.Groups[1]
        $k = $ends.BinarySearch($body.Index)
        if ($k -lt 0) { $k = -bnot $k }
        if ($k -ge $ends.Count -or $starts[$k] -ge $body.Index + $body.Length) { continue }

        # The DocId of the type or the member that owns this <Docs> element. If the owner
        # has no DocId, use the position, so that a moved sentence does not hide a removal.
        $member = "#$($docs.Index)"
        $owner = $clean.LastIndexOf('<Member ', $docs.Index, [StringComparison]::Ordinal)
        $at = $clean.LastIndexOf($docIdMark, $docs.Index, [StringComparison]::Ordinal)
        if ($at -ge 0 -and $at -gt $owner) {
            $at += $docIdMark.Length
            $member = $clean.Substring($at, $clean.IndexOf('"', $at) - $at)
        }
        $value = $body.Value
        $fields = $fieldTag.Matches($value)
        $f = -1
        $from = 0
        # The last cut (\z) ends the last sentence.
        foreach ($cut in $boundary.Matches($value)) {
            $to = $cut.Index
            if ($to -gt $from) {
                while ($f + 1 -lt $fields.Count -and $fields[$f + 1].Index -le $from) { $f++ }
                # Find the first changed line that does not end before the sentence.
                $start = $body.Index + $from
                $k = $ends.BinarySearch($start)
                if ($k -lt 0) { $k = -bnot $k }
                if ($k -lt $ends.Count -and $starts[$k] -lt $body.Index + $to) {
                    $field = if ($f -ge 0) { $fields[$f].Value } else { '' }
                    [pscustomobject]@{ Index = $start; Member = "$member`n$field"; Sentence = $value.Substring($from, $to - $from) -replace '\s+', ' ' }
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
$diffArgs = @('-c', 'core.quotepath=off', 'diff', '--no-color', '--no-ext-diff', '--no-renames', '--src-prefix=a/', '--dst-prefix=b/', '--unified=1000000', $mergeBase)
if ($Head) { $diffArgs += $Head }
$diffArgs += @('--') + $Path

$oldEncoding = [Console]::OutputEncoding
[Console]::OutputEncoding = [Text.Encoding]::UTF8
try {
    $diff = ((& git @diffArgs) -join "`n") + "`n"
    if ($LASTEXITCODE -ne 0) { throw 'git diff failed.' }
} finally {
    [Console]::OutputEncoding = $oldEncoding
}

$hunkHeader = [regex]::new('(?m)^@@ -(\d+)(?:,\d+)? \+(\d+).*\n')
$skipped = 0
$results = [Collections.Specialized.OrderedDictionary]::new([StringComparer]::Ordinal)
foreach ($chunk in $diff -split '(?m)^diff --git ') {
    $hunks = $hunkHeader.Matches($chunk)
    if ($hunks.Count -eq 0) { continue }
    $file = [regex]::Match($chunk, '(?m)^\+\+\+ (?:b/)?(.*)').Groups[1].Value
    if ($file -eq '/dev/null') { $file = [regex]::Match($chunk, '(?m)^--- (?:a/)?(.*)').Groups[1].Value }

    # The context is very large, so the diff of a file is one hunk that starts at line 1.
    # A file with more than 1,000,000 lines does not agree with this. Examine it manually.
    if ($hunks.Count -gt 1 -or [int] $hunks[0].Groups[1].Value -gt 1) {
        Write-Warning "$file is too large for this script. Examine its removed lines manually."
        $skipped++
        continue
    }

    # Remove the added lines to get the old file. Remove the removed lines to get the new file.
    # Mark the unchanged lines before and after added lines with '~' on both sides. Then text
    # that is added inside an old sentence also makes the old sentence a changed sentence.
    $body = $chunk.Substring($hunks[0].Index + $hunks[0].Length)
    $body = [regex]::Replace($body, '(?m)^ (?=.*\n\+)', '~')
    $body = [regex]::Replace($body, '(?m)^(\+.*\n) ', '$1~')
    $old = $body -replace '(?m)^[+\\].*\n?', ''
    if ($old -notmatch '(?m)^[-~]') { continue }
    $new = $body -replace '(?m)^[-\\].*\n?', ''

    # A sentence is kept when a changed part of the same member field in the new file contains
    # it without change. Count the copies, so that each kept copy matches one removed copy.
    $kept = [Collections.Generic.Dictionary[string, int]]::new([StringComparer]::Ordinal)
    foreach ($sentence in Get-ChangedSentences $new '+~') {
        $key = "$($sentence.Member)`n$($sentence.Sentence)"
        $kept[$key] = 1 + $(if ($kept.ContainsKey($key)) { $kept[$key] } else { 0 })
    }
    foreach ($sentence in Get-ChangedSentences $old '\-~') {
        $key = "$($sentence.Member)`n$($sentence.Sentence)"
        if ($kept.ContainsKey($key) -and $kept[$key] -gt 0) { $kept[$key]--; continue }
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
if ($skipped) { Write-Warning "$skipped files were not examined. See the warnings above." }
