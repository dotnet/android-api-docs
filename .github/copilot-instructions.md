# Android API documentation updates

Use `tools/importer.cs` when replacing `To be added` placeholders with
documentation from the official Android developer reference or official Java
API documentation. Do not invent documentation or perform repository-wide
manual replacements.

Read `tools/importer.md` before running the importer. From the repository root:

```powershell
dotnet run tools\importer.cs -- --self-test
dotnet run tools\importer.cs -- --path docs\xml\<Namespace> --namespace <Namespace> --max-changes 10 --report artifacts\import-report
```

Dry-run is the default. Review both generated reports before adding `--apply`,
and keep every apply operation scoped with `--path` or `--namespace` plus a
conservative `--max-changes`. `--member` may narrow that write scope but is not
sufficient by itself. Use `--cache` and `--offline` for reproducible follow-up
runs.

The importer must preserve existing non-placeholder documentation, apply only
exact structural matches, and report ambiguous or missing source documentation
instead of guessing. Never update generated `docs\xml\index.xml`. After an
apply run, parse every changed XML file and run `git diff --check`. The importer
also excludes non-API `docs\xml\_filter.xml` and generated
`docs\xml\FrameworksIndex` files.

## Review documentation claims

When you write, change or review text in `docs\xml`, follow
[claim-review.md](skills/docs/references/claim-review.md). In a PR review,
report each change that breaks one of these rules:

1. Keep the Android version scope. A claim must be true on each Android
   version where the member exists. Do not remove "On Android 12 and later",
   an API level, a target-SDK rule or a permission branch unless pinned AOSP
   source shows the same behavior on all those versions. A source-backed
   correction to a different range is correct.
2. Describe Android behavior, not Java SE or upstream Javadoc behavior. When
   the Android implementation is different, the Android implementation is
   correct. Examples: ICU collation rules, StAX types that exist only in
   Java SE, and `SecurityManager` or jurisdiction-policy checks that Android
   removes.
3. Keep correct caveats from the current text. Each removed or changed
   sentence that mentions an API, an Android version, "only", "may", a
   permission, an exception or a qualifier needs a source-backed reason. The
   PR description gives these reasons in a "Removed or changed claims"
   section. Report a removed caveat that has no reason.

The PR author lists those sentences with
`pwsh .github\skills\docs\scripts\changed-claims.ps1` from the repository
root. A reviewer that cannot run the script examines the removed lines and
the added lines in the diff and compares them with the reasons in the PR
description.
