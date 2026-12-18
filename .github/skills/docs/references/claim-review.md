# Review documentation claims

Use these rules when you write, change or review text in `docs\xml`.
They apply to imported text and to text that you write.

The rules come from changes that `dalexsoto` requested on documentation
campaign PRs. Those PRs passed the rubber-duck review and the Copilot review
before the human review. Each example links to the human review.

[r2151a]: https://github.com/dotnet/android-api-docs/pull/2151#pullrequestreview-6368266060
[r2151b]: https://github.com/dotnet/android-api-docs/pull/2151#pullrequestreview-6378144091
[r2151c]: https://github.com/dotnet/android-api-docs/pull/2151#pullrequestreview-6387348254
[r2152a]: https://github.com/dotnet/android-api-docs/pull/2152#pullrequestreview-6381190128
[r2152b]: https://github.com/dotnet/android-api-docs/pull/2152#pullrequestreview-6397800927
[r2153a]: https://github.com/dotnet/android-api-docs/pull/2153#pullrequestreview-6381548822
[r2153b]: https://github.com/dotnet/android-api-docs/pull/2153#pullrequestreview-6397676197
[r2156a]: https://github.com/dotnet/android-api-docs/pull/2156#pullrequestreview-6392341508
[r2156b]: https://github.com/dotnet/android-api-docs/pull/2156#pullrequestreview-6397704909
[r2156c]: https://github.com/dotnet/android-api-docs/pull/2156#pullrequestreview-6398973680
[r2157a]: https://github.com/dotnet/android-api-docs/pull/2157#pullrequestreview-6386228167
[r2157b]: https://github.com/dotnet/android-api-docs/pull/2157#pullrequestreview-6397675245
[r2164a]: https://github.com/dotnet/android-api-docs/pull/2164#pullrequestreview-6399907741

## Rule 1: Keep the Android version scope

A claim about behavior must be true on each Android version where the member
exists. Many members show their first API level in a `SupportedOSPlatform`
attribute. The Android reference also shows it.

1. Find the API level where the member was added.
2. Find the API level where the behavior starts. Use pinned AOSP source for
   the oldest and the newest releases that you document.
3. If the two API levels are different, write the version scope in the
   sentence. For example: "On Android 12 (API level 31) and later, ...".
4. Do not remove a version scope from the current text. Remove it only when
   pinned source shows the same behavior on all supported versions. If pinned
   source shows a different range, replace the range with the correct range.
   Keep each part of the scope that is still correct.
5. Apply the same rule to permissions. Permission rules often change with the
   Android version and with the target SDK of the app.
6. Apply the same rule to examples. An example must not call an API that is
   newer than the member that it shows, unless the text gives the API level.

Examples:

- [#2151][r2151c]: The PR removed "On Android 12 through Android 17" from the
  explicit `Close` claim. The claim is false on Android 8 to 11. On those
  versions, an app that waits for `OnSessionTerminated` does not continue.
- [#2151][r2151a]: The PR made the `LOCAL_MAC_ADDRESS` requirement of
  `RequestDirInfo` unconditional. Android 16 does not check it. Android 17
  adds the check. The PR also removed the `ACCESS_FINE_LOCATION` rule for apps
  that target API 32 or lower.
- [#2157][r2157b]: The `ConnectGatt` overloads document a
  `NullPointerException` for a null callback. This applies only on API 26 and
  later. `BluetoothSocketException` from `Connect` applies only on API 34 and
  later. On API 33 and lower, a connection failure is an `IOException`.
- [#2157][r2157a]: For `BluetoothGattServer.NotifyCharacteristicChanged`, the
  `NullPointerException` for a null value applies only from API 35. API 33 and
  34 throw `IllegalArgumentException`.
- [#2157][r2157b]: The `StartScan` text gave one permission rule for all
  versions. Android 11 uses `BLUETOOTH_ADMIN`. Android 12 and later use
  `BLUETOOTH_SCAN`, but the Android 12 split-permission rules keep the old
  grants for apps that target an older SDK. The location rule depends on the
  target SDK. On Android 12 and later, an app that declares
  `neverForLocation` does not need the location permission, but the system
  can filter some scan results for that app.
- [#2153][r2153b]: A new example for `FileSystems.NewFileSystem` called
  `Map.of`. `Map.of` needs API 30, but the method exists from API 26.
- [#2156][r2156c]: The `Instant.Until` text gave a zero result without a
  scope. The legacy Android `MILLIS` calculation can return -1 for a
  difference of 1 ns.

## Rule 2: Describe Android behavior, not Java SE or upstream text

Java SE documentation and upstream Javadoc are not proof of Android behavior.
When the Android implementation is different, the Android implementation is
correct.

1. Read the Android implementation at a pinned AOSP revision. Use `libcore`
   for `java.*` and `javax.*`. Use `external/icu` for `android.icu`. Use
   `external/bouncycastle` for the Bouncy Castle providers.
2. Do not copy a `@throws` line, a constraint or an example that the
   implementation contradicts.
3. If a type, a package or a feature exists only in Java SE, say so in the
   text. Do not show it as an Android feature.
4. Do not document a `SecurityManager` check, a jurisdiction policy or a
   different Java SE control that Android removes.
5. Do not copy a summary from a base type if it contradicts an Android note on
   the same member.

Examples:

- [#2156][r2156a]: The `RuleBasedCollator` examples used Java SE rule syntax.
  Android uses ICU syntax. Some of the examples throw `ParseException` on
  Android.
- [#2156][r2156a]: The `HALF_DAYS` rule in `LocalDateTime.Plus` and related
  overloads. Android adds `amount / 256` days and then `(amount % 256) * 12`
  hours. The general day-overflow rule does not apply.
- [#2156][r2156b]: `ISQLXML` has examples that show StAX types as
  supported. The StAX packages exist only in Java SE. They are not in the
  Android public API. These examples were already on `main`, so the review
  did not count them against the PR. Do not copy text of this type to other
  members.
- [#2164][r2164a]: The `Cipher.Init` text added jurisdiction-policy limits.
  Android removes that enforcement. The `DoFinal` text said that `NoPadding`
  rejects a partial block only for encryption. The Android Bouncy Castle
  provider rejects it in both directions.
- [#2152][r2152b]: The PR added `SecurityManager` exceptions. On Android,
  `System.getSecurityManager()` always returns null.
  `SecureClassLoader.DefineClass` throws `UnsupportedOperationException` on
  Android, but the PR documented Java class-file validation.
- [#2152][r2152a]: The `Permissions` summaries came from
  `PermissionCollection`. They contradicted the Android notes on the same
  members. For example, `Elements` returns null on Android.
- [#2153][r2153b]: A `SetAttribute` example used `dos:hidden`. The default
  Android file system provider has no DOS view.
- [#2157][r2157a]: The deprecated `WriteCharacteristic` and `WriteDescriptor`
  overloads got an `IllegalArgumentException` from Javadoc. On API 33 and
  later, the Android code catches the failure and returns `false`. On API 32
  and earlier, a null value returns `false`. A null characteristic or
  descriptor throws `NullPointerException`, unless an earlier check of the
  service or the client returns `false` first. No Android version gives the
  caller an `IllegalArgumentException`.

## Rule 3: Keep correct caveats from the current text

The current text on `main` often has caveats that a reviewer added after a
source check. Imported text often does not have them.

1. For each sentence that your change removes or changes, find the reason.
2. If the old sentence is correct, keep it or keep its meaning.
3. Remove or change a caveat only when pinned source shows that it is false
   or incomplete. When you correct a caveat, keep each part that is still
   correct.
4. Keep qualifiers such as "only", "may", "unless", "at least", "complete
   unit", "null" and "not". A small word can change the contract.
5. Keep receiver labels and parameter names that make two links different.

Examples:

- [#2151][r2151c]: The PR removed the `CreateTxtRecordMap` caveat: the result
  may omit an entry or change its value when a key or a value contains `=`.
  The code still does this.
- [#2151][r2151b] and [#2151][r2151a]: The PR removed the `ttlSec` caveat
  that Android sends only the low 16 bits. It also removed the note that
  `Initialize()` can return null.
- [#2156][r2156b]: The PR removed the complete-unit and sign qualification
  from `ChronoUnit.Between`. `Hours.Between` for 11:30 and 11:29 returns
  zero, not a negative number. New text also said that
  `OffsetDateTime.Until` and `ZonedDateTime.Until` always normalize the end.
  The current text limited this to `ChronoUnit`.
- [#2156][r2156a]: The PR removed exception types and the `GetLong` guidance
  from `IChronoZonedDateTime`. It also removed the caveat about aligned
  fields in the Japanese chronology.
- [#2153][r2153a]: The current text said "when creating the file" for
  `CreateTempFile`. The PR copied "directory" from an upstream copy error.
  The PR also removed the `in.` and `out.` labels from two `Remaining()`
  links, so the two links looked the same.
- [#2152][r2152a]: The current text for `Permissions.Add`, `Elements` and
  `Implies` was correct. The PR replaced it with base-type text that is false
  on Android.

## Check removed and changed sentences

Run this script from the repository root before each review request:

```powershell
pwsh .github\skills\docs\scripts\changed-claims.ps1
```

The script compares the working tree with the merge base of `origin/main`.
Use `-Base` for a different base. Use `-Head` to examine a commit. Use
`-Path` to limit the files.

The script examines the text in `<Docs>` elements. For each type or member
whose `<Docs>` element changes, it compares all the old sentences with the new
sentences of the same field, for example the same `<param>`. It writes each old
sentence that the new field does not contain without change, and that mentions
one of these items:

- An API: a `<see>`, `<c>` or `<paramref>` element, a call such as `Foo()`,
  or a constant such as `BLUETOOTH_SCAN`
- An Android version, an API level, a release name or a target SDK
- "only" or "may"
- A permission, or the word "requires"
- An exception
- A qualifier such as "unless", "at least", "null", "not" or "complete"

The script does not examine added sentences. Use Rules 1 and 2 for added text.
Text in XML comments does not count, because readers do not see it.

Each line of output starts with `file:line`. The line is the line where the
sentence starts in the merge-base version of the file. Use
`git show <merge base>:<file>` to see it. A sentence that only has new line
breaks is not written.

For each line of output, do one of these steps:

- Keep the sentence, or keep its meaning in the new text.
- Record a source-backed reason for the change. Give a pinned source link and
  one short sentence that tells why the old text is false or incomplete.

A sentence that repeats in one file, for example in overloads, shows one time
with a count such as `(x3)`. One reason can cover all of its copies.

Put the reasons in the PR description, in a section named "Removed or changed
claims". If the list is too long for the PR description, give one reason for
each group of equivalent changes. Keep the full list in session storage.

## Review checklist

The rubber-duck review, the Copilot review and the human review use the same
checklist:

1. Does pinned Android source support each changed claim on each Android
   version where the member exists?
2. Did the change remove a version scope, a target-SDK rule or a permission
   branch?
3. Does new text describe Java SE or upstream Javadoc behavior that the
   Android implementation contradicts?
4. Does each removed or changed sentence from the script have a source-backed
   reason?
