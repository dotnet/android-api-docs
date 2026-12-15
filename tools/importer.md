# XML documentation importer

`importer.cs` is a conservative file-based C# app that fills exact `To be added`
placeholders inside `<Docs>` from declared members on official Android developer
reference pages and official Java 21 API pages.

Run it with the .NET 10 SDK or newer:

```powershell
dotnet run tools\importer.cs -- --self-test
dotnet run tools\importer.cs -- --self-test-preservation
dotnet run tools\importer.cs -- --self-test-telecom
dotnet run tools\importer.cs -- --self-test-provider
dotnet run tools\importer.cs -- --path docs\xml\Android.Animation\ArgbEvaluator.xml --member Evaluate --report artifacts\argb-import
dotnet run tools\importer.cs -- --path docs\xml\Android.Animation --namespace Android.Animation --max-changes 10 --cache C:\temp\android-doc-cache
dotnet run tools\importer.cs -- --path docs\xml --api-since 37 --max-changes 10 --report artifacts\api-37-import
dotnet run tools\importer.cs -- --path docs\xml\Android.Animation\ArgbEvaluator.xml --member Evaluate --apply --max-changes 4
dotnet run tools\importer.cs -- --path docs\xml\Android.Animation --namespace Android.Animation --offline --cache C:\temp\android-doc-cache
```

Dry-run is the default. An unscoped scan is rejected, and `--apply` requires a
path or namespace write scope. Generated `docs/xml/index.xml` and non-API
`docs/xml/_filter.xml` and `docs/xml/FrameworksIndex` files are always excluded.
The default limit is 25 placeholder elements. Use `--api-since` to restrict
owners to declarations introduced in an exact Android API level. Selection
recognizes both `ApiSince` and `SupportedOSPlatform` metadata. Members without
their own availability metadata inherit the containing type's API level.

## Shared .NET binding members

Use `--managed-only` for repeated .NET binding members that have no Android or
Java reference declaration. This is a separate, explicit mode. It does not
download pages or change the normal Android/Java import rules.

```powershell
dotnet run tools\importer.cs -- --managed-only --self-test
dotnet run tools\importer.cs -- --managed-only --path docs\xml\Javax.Crypto.Spec --namespace Javax.Crypto.Spec --max-changes 10 --report artifacts\managed-preview
```

Review both reports before repeating a scoped command with `--apply`. Keep
each batch bounded. Parse changed XML and run `git diff --check` after applying.

The shared text describes the generated `JniPeerMembers`, `ThresholdClass`,
`ThresholdType`, explicit `IJavaPeerable.UnregisterFromRuntime`, and protected
`IntPtr`/`JniHandleOwnership` constructor members. Its sources are the official
[generated binding](https://github.com/dotnet/java-interop/blob/92b5d471f1e0f6164fc332b1f661b472f5cf3aad/tests/generator-Tests/expected.xaji/Constructors/Xamarin.Test.SomeObject.cs),
[interface contract](https://github.com/dotnet/java-interop/blob/92b5d471f1e0f6164fc332b1f661b472f5cf3aad/src/Java.Interop/Documentation/Java.Interop/IJavaPeerable.xml),
and [runtime implementation](https://github.com/dotnet/android/blob/3c25fed857508e40c364dfa1427c98fef4a0e5c0/src/Mono.Android/Java.Lang/Object.cs).
Reports record the pinned source for each replacement. The text is written for
these .NET members; it is not presented as Android or Java reference text.

Each rule checks the registered containing type, assembly, exact C# signature,
DocId, parameter and return types, and applicable hidden-member or interface
metadata. A JNI-registered member is not eligible. Only unique direct
plain-text placeholders are replaced. Existing prose, empty channels, nested
placeholders, markup, comments, CDATA, processing instructions, duplicate
channels, and channel attributes are preserved. Unsupported declarations and
channels are reported, not guessed. The managed self-tests exercise actual
dry runs, bounded applies, encoding and newline preservation, changed metadata,
protected content, and byte-identical repeat runs without network access.

## Recurring documentation repairs

Use `--repair-docs` to fix recurring errors in existing documentation. This
mode does not use the network or fill placeholders. It changes text from any
era, including text that was written before AI-assisted authoring.

```powershell
dotnet run tools\importer.cs -- --repair-docs --self-test
dotnet run tools\importer.cs -- --repair-docs --path docs\xml --max-changes 10000 --report artifacts\repair-preview
dotnet run tools\importer.cs -- --repair-docs --pattern nested-type-crefs --path docs\xml --max-changes 11 --protect-lines artifacts\open-pr-lines.txt --apply --report artifacts\repair-crefs
```

Select one or more patterns with `--pattern`. The default is all patterns except
those marked opt-in:

| Pattern | Repair | Not changed (reported) |
| --- | --- | --- |
| `managed-attribution` | Removes an exact AOSP/CC-BY or Apache attribution paragraph from `remarks` on structurally identified managed-only owners: the three binding metadata properties with their exact signatures and types, `(IntPtr, JniHandleOwnership)` constructors, explicit `IConvertible` implementations, unregistered owners in `Java.Interop`, `Android.Runtime` and `System.Drawing`, and the managed `Android.Graphics.Color` struct. Keeps the remarks element even when it becomes empty. | Java registration or JNI field/signature metadata (`java_api`), `InterfaceConsts`, EventArgs and projected constants (`java_projection`), other owners whose managed identity is not proven (`unproven_managed_owner`, including async wrappers and enum projections), source-reference text or official/source-file links in **any** channel (`source_evidence`), comments/CDATA/processing instructions, duplicate channels, non-exact notices and unsupported layouts. Missing registration alone is not proof of managed ownership. Source-derived blocks with no identifiable provenance must be reviewed separately; uncertain cases stay unchanged. |
| `enum-value-lists` | In a `param`, `returns` or `value` channel whose managed type is an enum, replaces each Java constant in `Value is one of the following: ...` or `Value is either 0 or a combination of the following: ...` with a `<see cref="F:..." />` to the enum field. Lists may use `; ` or single spaces between constants; the separator is kept. A constant maps to a field only through that enum's `IntDefinition` `JniField`; the class qualification in the text must match the end of the JNI field name. | Integer-typed channels (correct as written), other types, other channels, lists followed by another constant-like token, and lists with an unmapped or ambiguous constant. |
| `truncated-summaries` | Restores a plain-text summary that an earlier first-sentence extraction cut at an abbreviation or a dotted token (`(e.`, `i.`, `TS.`, `802.`), when the first remarks paragraph starts with the summary text. The new summary is the first sentence of that paragraph, with whitespace collapsed. `e.g.`, `i.e.`, `vs.` and similar abbreviations do not end a sentence. A summary that contains only inline `<c>`, `<see/>` or `<paramref/>` markup is restored only when it ends at an abbreviation (`e.`, `E.`, `i.`, `e.g.`, `i.e.`). | Other summaries with markup, a restored sentence that still ends at an abbreviation, no matching remarks, an ambiguous sentence end (`etc.`, a capitalized word directly after a period), escaped HTML, inline markup before the sentence ends, or a sentence longer than 400 characters. |
| `duplicate-reference-links` | When remarks have one `Java documentation for` link and one single-line `Android reference for` paragraph, compares both targets with the owner's `Register` name and JNI signature. If the Java link matches, the added Android paragraph is removed. If only the Android link matches, the Java link paragraph, which names another overload, is removed. | Owners without a registration, other layouts, and pairs where neither link matches. |
| `nested-type-crefs` | Replaces `+` with `.` in a `cref` when only the dotted form is a DocId in `docs/xml`. | Crefs whose dotted form does not exist. |
| `javadoc-stars` | Removes a stray Javadoc ` *` directly before the closing tag of a channel or paragraph. | |
| `ai-source-links` | Removes a whole-line paragraph that only cites an implementation source file (`android.googlesource.com`, `cs.android.com`, `github.com/aosp-mirror`, `github.com/apache`, `github.com/dotnet/java-interop/blob`, `github.com/dotnet/android/blob`, or a marker such as `Implementation source:` or `Verified against`). The other text of the paragraph may only be words such as "See the Android 16 implementation". Requires `--baseline`. | Citations that the baseline file also has, citations inside other text (`inline_citation`, which needs a manual rewrite), a paragraph that shares a line with other content, and a paragraph that is the only content of its channel. Official `Java documentation for` and developer.android.com links are not citations. |
| `regex-links` | Removes a leftover regular expression `.*` from a `Java documentation for` link, for example `#indexOf(.*int)` becomes `#indexOf(int)` in the href and in the code text. | Links whose code text does not match the href, and links whose member name or JNI parameter types do not match the owner's `Register` attribute. |
| `escaped-html` | Changes an escaped inline tag pair that renders as literal text to ECMA XML: `&lt;strong&gt;` and `&lt;b&gt;` become `<b>`, `&lt;em&gt;`, `&lt;i&gt;`, `&lt;var&gt;` and `&lt;cite&gt;` become `<i>`, `&lt;code&gt;` becomes `<c>`, and `&lt;sup&gt;` and `&lt;sub&gt;` become `<sup>` and `<sub>`. A superscript or subscript can touch the word before or after it, as in `10&lt;sup&gt;3&lt;/sup&gt;`. Changes a double-escaped entity such as `&amp;lt;`, `&amp;quot;` or `&amp;#92;` to `&lt;`, `&quot;` or `&#92;`, and another double-escaped HTML named entity to its numeric character reference, for example `&amp;nbsp;` to `&#160;` and `&amp;mdash;` to `&#8212;`, because XML has no such named entities. When a converted element directly touches another inline element and both sides are words (for example `<c>Executor</c>&lt;i&gt;happen-before&lt;/i&gt;`), it adds one space so the words do not join. | Text inside `c`, `code`, `pre` or `format` (for tag pairs) and inside `format` (for entities), tags not separated from the words around them, channels that talk about escaping, entities with more than two escape levels, names that are not HTML entities (`unsupported_entity`), and `&lt;sup&gt;`, `&lt;sub&gt;` or `&lt;cite&gt;` inside an escaped table, list or other block that is still open (`inside_escaped_block`), escaped markup in attribute values, and channels with an XML comment, CDATA section or processing instruction (`comment_or_cdata`). |
| `empty-see-also` | Removes a whole-line `<para>See also:</para>` heading that has no items after it. The targets are not restored here because the tool does not use the network; `restore-altmember` restores the `<altmember>` elements that the baseline had for the same members. | A summary that is only `See also:` (it must not become empty), and a heading followed by a list or by `see` elements. |
| `getter-setter-hrefs` | For a property, restores the baseline `Java documentation for` href when the current href names another member than the code text, for example a setter anchor for `getFoo()`. Requires `--baseline`. | Methods and constructors, and links without exactly one matching baseline href. |
| `restore-altmember` | Appends the baseline `<altmember>` elements after the last channel when the member has none now. Requires `--baseline`. | Members that keep some `<altmember>` elements, and crefs that are not a DocId in `docs/xml`. |
| `threshold-dispatch-text` | On a `ThresholdClass` or `ThresholdType` property, replaces 14 exact earlier texts that say the Java class is used for virtual method dispatch, or that give a vague ThresholdType description. ThresholdType selects a virtual or a non-virtual JNI call; ThresholdClass is read only for a non-virtual call ([XAPeerMembers.cs](https://github.com/dotnet/android/blob/9bc18c75acd8945015e14e460f067a75f32ec20f/src/Mono.Android/Android.Runtime/XAPeerMembers.cs#L22-L47)). A summary, value or plain remarks text must be the whole channel content; a remarks `<para>` must match exactly. | Other members and channels, ThresholdType text that says the type is used for virtual method dispatch (true), and any text that is not an exact match. |
| `overload-links` | For a method or constructor with one `Register` JNI signature, changes the parameter list of a `Java documentation for` link to the owner's type when it names another overload, in the href and in the code text. The new parameters are the full Java types from the JNI signature, for example `getColor(int)` becomes `getColor(int, android.content.res.Resources.Theme)`. Varargs `...` becomes `[]`, as the developer.android.com anchors use. An `Outer$Inner(...)` constructor anchor is accepted as the constructor name. | Links to another type (`other_type`), channels with more than one link, generic anchors and type variables, owners or parameter types with Java type parameters, parameter types not in `docs/xml`, inner class constructors whose first JNI parameter can be the outer instance, channels with an XML comment, CDATA section or processing instruction, channels with an `<example>` (`example_channel`), registrations in `OverloadLinkExclusions` (`known_binding_mismatch`), and links whose code text does not match the href. Review the result against the Java sources: the binding can change a JNI parameter type, for example `int` for a Java `long`. |
| `jni-transfer-wording` | Replaces the exact earlier `transfer` text `Specifies whether ownership of the JNI reference transfers to this instance.` on `(IntPtr, JniHandleOwnership transfer)` constructors. The new text comes from the first `Java.Lang.Object` or `Java.Lang.Throwable` in the `<Base>` chain: `Object` uses `transfer` for reference release and peer registration, and `Throwable` always copies the reference and uses `transfer` only to release it (dotnet/android@9bc18c75 `Object.cs:110-118`, `Throwable.cs:99-110`, `JNIEnv.cs:360-393`). | Other `transfer` texts, members that are not that constructor, and types whose base chain does not reach `Java.Lang.Object` or `Java.Lang.Throwable`. |
| `missing-reference-pages` | Removes a whole-line, top-level `Java documentation for` link paragraph in `remarks` when its page is in a fixed list of reference pages that return HTTP 404 (now only `java/lang/AbstractStringBuilder`, a package-private class). | Remarks where the link is the only content, and link paragraphs that share a line with other content, and text in comments, CDATA, or nested elements such as code examples. |
| `bindservice-links` | Repairs one broken DocId, `M:Android.Content.Context.BindService(Android.Content.Intent,Android.Content.IServiceConnection,Android.Content.IServiceConnection)`, that an old conversion made from the unqualified Javadoc `{@link Context#bindService}`. The exact `docs.microsoft.com` search link becomes `<see cref="M:Android.Content.Context.BindService(Android.Content.Intent,Android.Content.IServiceConnection,Android.Content.Bind)" />`, and the exact `cref` with spaces after the commas gets that DocId. The target is the primary `bindService(Intent, ServiceConnection, int)` overload (API level 1), which the other overloads refer to. | Links or crefs that differ in any character, and all repairs when the target DocId is not in `docs/xml` (`unresolved_target`). |
| `escaped-html-blocks` | Changes escaped HTML block markup that renders as literal text in a run of top-level remarks `<para>` elements to ECMA XML. `&lt;ul&gt;` and `&lt;ol&gt;` with `&lt;li&gt;` items become `<list type="bullet">` and `<list type="number">` with `<item><description>`; a bare `&lt;li&gt;` run that ends with its paragraph becomes a bullet list. `&lt;p&gt;`, `&lt;/p&gt;` and `&lt;br&gt;` split the text into `<para>` elements, and `&lt;hN&gt;Title&lt;/hN&gt;` becomes `<para><b>Title</b></para>`. A list can continue over the next paragraphs until it closes. Text and inline elements are kept byte for byte. | Other channels such as `param` and `returns` (`unsupported_channel`), escaped tags in text outside a paragraph or in another element (`unsupported_layout`, `tag_inside_element`), nested, unbalanced or unclosed lists, items that span paragraphs, breaks inside lists, text between items, regions that also have escaped tables, definition lists, quotes or other block tags (`unsupported_escaped_tag`) or that are inside one or inside an escaped list that is still open (`inside_escaped_block`), escaped comments, cut tag parts such as `"id"&gt;` and other escaped tags (`tag_residue`), headings that already hold bold text (`heading_markup`), breaks that are the only remarks content (`empty_remarks`), and text that talks about HTML, tags or escaping (`discusses_markup`). An unclosed list is reported on its first paragraph, and the next paragraphs are checked again. |
| `constructor-crefs` | Repairs `cref="C:..."` values, which are not DocIds, that an old conversion made from Javadoc constructor references such as `@see #QName(String, String)`. Each exact value in a fixed table gets the DocId of the constructor that the value names, checked against the Javadoc `@see` tags in `source-37.2_r01.zip`, for example `C:Javax.Xml.Namespace.QName(System.String, System.String)` becomes `M:Javax.Xml.Namespace.QName.#ctor(System.String,System.String)`. When the Javadoc names an overload that is obsolete in the binding and a non-obsolete binding exists, the target is that binding: `ToneGenerator(int, int)` becomes `(Stream, Int32)`, not the obsolete `(Stream, Volume)`, and `Scene(ViewGroup, View)` is used instead of the obsolete `(ViewGroup, ViewGroup)`. `Handler#Handler()` is obsolete since API level 30, so `C:Android.OS.Handler` becomes `T:Android.OS.Handler`. A third `IAttributeSet` parameter in the old `View` and `Preference` values is the Javadoc `int defStyleAttr` parameter, so it becomes `System.Int32`. | `C:` values that are not in the table (`unmapped_cref`), and values whose target DocId is not in `docs/xml` (`unresolved_target`). Only `cref` attributes in start tags are read, so text in comments, CDATA, processing instructions and element content does not change. |
| `java-member-crefs` | Opt-in: runs only with `--pattern java-member-crefs`. Converts supported Java member references in `summary`, `remarks`, `param`, `returns`, `value` and `exception` text to `<see cref="..." />`. Supports methods, constructors, getter properties, fields and enum fields. It matches the Java `Register` name and parameter types, and links only a unique, non-obsolete member. Callable references require an explicit class and parameter list, such as `Session#show(Bundle)` or `Session.show()`. A same-type `#show(Bundle)` reference may omit its class. Bare field references use the documented type; a reference in `<c>` or `<code>` must fill that element without surrounding whitespace. | Skips ambiguous, unknown or obsolete targets; references to the documented member itself (`self_reference`); plain calls with no proven receiver (`unqualified_member`); references assigned to another receiver by a possessive immediately before the reference or a receiver phrase after the reference in the same sentence (`other_receiver`; the after-scan is limited to 120 characters and stops at sentence punctuation or markup; line breaks are allowed; another Java reference, an existing `<see/>` or a reference-only `<c>` or `<code>` element counts as one neutral reference in this scan, so links inserted by an earlier run do not change the decision, and a cue before such a reference or a possessive on it also counts; checked cues are `on`, `from`, `in`, `of`, `for`, `at`, `by`, `within`, `across`, `into`, `onto`, `through`, `with`, `after`, `upon`, `via`, `against`, `inside` and `outside`, plus `to` before `the`, `a`, `an`, `another`, `other`, `that` or `this`; other cues and later sentences are not checked); method names without parameter lists and field/method name collisions (`missing_signature` or `ambiguous`); setter-to-property conversions that lose the set operation (`setter_reference`); references that span lines (`multiline_reference`); possible leftover link labels or adjacent flattened references (`possible_link_label`; adjacent references are guarded across text and reference-only inline code, and a class name that only qualifies a following Java reference, such as `Session` in `Session#close()`, is not a label word); code with surrounding whitespace (`code_text_padding`); generic or type-variable arguments; method chains; existing links; marked-up or multi-line code; comments, CDATA, Javadoc tags and attribution text. Simple argument types are checked against member types, supertypes, enclosing types and the same package first. If not found there, the final type-name component is matched. |
| `altmember-docids` | Opt-in: runs only with `--pattern altmember-docids`. Repairs an `<altmember cref="M:...">` that is not a DocId in `docs/xml`. When removing the spaces after the commas gives a DocId, that DocId is used (`comma_spaces`). Otherwise an old conversion wrote a truncated nested type such as `.ICallback`, or repeated the previous type for the later parameters (`Handler, Handler` for `Handler, boolean`). Then the target is the only overload with the same name and parameter count whose types are equal, end with the truncated type, or replace a repeated type; it must have a `Register` JNI signature with the same parameter count (`unique_overload`). Deprecated targets are kept because the Android `@see` links name them. | More than one matching overload (`ambiguous_overload`), no overload (`no_overload`) or no matching types (`parameter_mismatch`), a target without a matching `Register` signature (`jni_signature_mismatch`), an error-level `[Obsolete(..., true)]` target (`obsolete_target`), and crefs that are not a method DocId with a parameter list (`unsupported_cref`). |
| `orphan-event-params` | Opt-in: runs only with `--pattern orphan-event-params`. Removes a whole-line `<param name="event">` when the managed signature has no `event` parameter, has an `e` parameter, and the `<param name="e">` text is documented (not empty or `To be added.`) with the same text as the `event` entry (whitespace, case and a final period ignored). The binding renames the Java parameter `event` to `e`, so the `event` entry is a copy that no parameter uses. | Members without an `e` parameter (`no_e_parameter`), an undocumented `e` parameter (`e_not_documented`), more than one `event` param (`duplicate_event_param`), an `event` text that differs from the `e` text and must be merged by hand (`different_text`), and a param that shares a line with other content (`layout_unsupported`). |
| `nested-constructor-anchors` | Opt-in: runs only with `--pattern nested-constructor-anchors`. Rewrites a developer.android.com anchor such as `Outer.Builder#Outer$Builder(args)` to the page anchor `#Builder(args)`, and the one `Outer$Builder(` in the link text to `Builder(`. It reads the page only from the cache (`--cache`) and changes the link only when the page has the anchor; `%3C` in the href and `&lt;` in the page id are compared after decoding. | An anchor that names another type (`other_type`), a page that is not in the cache (`page_not_cached`), a page without the anchor (`anchor_missing`), and link text that names the constructor more than once (`repeated_label`). |
| `nested-parameter-anchors` | Opt-in: runs only with `--pattern nested-parameter-anchors`. Restores enclosing types in a member's `Java documentation for` or `Android reference for` href and matching `<code>` label. The unique `Register` JNI descriptor supplies the full parameter types (`Outer$Inner` becomes `Outer.Inner`, arrays remain `[]`). The original parameters must each equal the full type or the package-qualified innermost type, with at least one missing enclosing type. The corrected anchor must exist as an `id` in the official page cached with `--cache`. Fetch missing pages before running; the repair itself stays offline. | Missing or multiple registrations (`no_single_registration`), another declaring page (`other_type`) or member name (`name_mismatch`), any other parameter difference (`parameter_mismatch`), mismatched label (`code_text_mismatch`), multiple reference links (`multiple_links`), comments, CDATA, processing instructions or examples (`protected_content`), uncached pages (`page_not_cached`) and absent anchors (`anchor_missing`). |
| `java-constant-crefs` | Opt-in: runs only with `--pattern java-constant-crefs`. Replaces Java constant text with a C# member reference in `summary`, `remarks`, `param`, `returns`, `value`, `exception` and `typeparam`: `CONTENTS_FILE_DESCRIPTOR` becomes `F:Android.OS.IParcelable.ContentsFileDescriptor`; `PARCELABLE_WRITE_RETURN_VALUE` and the error-obsolete `F:Android.OS.Parcelable.ParcelableWriteReturnValue` cref become `F:Android.OS.ParcelableWriteFlags.ReturnValue`; `event.getKeyCode()` and `event.getRepeatCount()` become the `KeyEvent` properties when the member has exactly one `KeyEvent` parameter; a whole `<c>[Type]#NAME[ label]</c>` becomes the field or enum member bound to that Java field (`Register` field name with the type `Register`, or `IntDefinition` `JniField`). The Java field must be unique (filtered by `Type` when present, and, when not present, bound from the documented type's own Java class); of its managed members, the only non-obsolete field is used, else the only non-obsolete enum member. When that field's `[Obsolete]` or `[ObsoletedOSPlatform]` message says "Use `<Enum>` enum directly instead of this field." the only member of that enum that is bound to the same Java field is used instead; the obsolete field is never the target. `InterfaceConsts` copies are not targets. Text inside comments, `<a>`, `<format>`, `<code>`, `<pre>`, `<example>`, `<see>` and `<seealso>` is not changed. | A field name that is bound to more than one Java field (`ambiguous_constant`), no bound field (`no_member_name`), only obsolete members (`obsolete_target`), a field whose obsolete message names a replacement enum with no member or more than one member bound to the same Java field (`replacement_not_unique`), an untyped name in another namespace (`other_namespace`), an untyped name that is bound only from another Java class (`other_class`), a label that is not the field name (`custom_label`), a reference to the documented member (`self_reference`), a missing or error-obsolete target (`unresolved_target`), and a `KeyEvent` call without exactly one `KeyEvent` parameter (`unproven_receiver`). |
| `java-type-param-entries` | Opt-in: runs only with `--pattern java-type-param-entries`. Removes a whole-line `<param name="&lt;T&gt;&lt;T&gt;">` entry that the original import wrote for a Javadoc `@param <T>` type parameter tag, when `T` is declared by the owner's `[JavaTypeParameters]` attribute and the managed signature has no parameter `T` (`erased_type_parameter`; developer.android.com does not show type parameter text), or when a `<typeparam name="T">` has the same text (`duplicate_typeparam`). When the managed owner declares type parameter `T` and has no `<typeparam name="T">`, the entry becomes `<typeparam name="T">` with the same text, in one edit (`renamed_to_typeparam`). | A managed parameter with that name (`managed_parameter`), a name that neither the managed signature nor `[JavaTypeParameters]` declares (`no_java_type_parameter`), a `<typeparam>` with other text (`different_typeparam_text`), repeated entries (`duplicate_entry`), and entries that share a line with other content (`layout_unsupported`). |
| `javadoc-code-wrappers` | Opt-in: runs only with `--pattern javadoc-code-wrappers`. Removes a Javadoc `{@code ...}` wrapper that the original import left inside a `<code>` element, as in `<code lang="text/java">{@code` ... `}</code>`, and keeps the code text and the `lang` attribute. The closing brace is the one that balances the opening brace, as Javadoc reads it. The line break after `{@code`, blank lines before the first line of code, and the line of the closing brace (when it has no other text) are removed. | Code with child elements, comments or CDATA (`nested_markup`), a longer tag name such as `{@codes` (`not_inline_tag`), no balancing brace (`unclosed_tag`), text after the closing brace (`text_after_tag`), and no code text (`empty_code`). |
| `docroot-double-slash` | Opt-in: runs only with `--pattern docroot-double-slash`. Replaces an exact `href` that an unresolved Javadoc `{@docRoot}` wrote as `https://developer.android.com//...` with the official developer.android.com page from a fixed table. Each page and anchor was checked on 2026-12-10: `//develop/connectivity/nfc/hce#polling-loop-filters` becomes `/develop/connectivity/nfc/hce#polling-loop-filters`, `//java.base/java/util/package-summary.html#CollectionsFramework` becomes `/reference/java/util/package-summary#CollectionsFramework`, and `//java.base/java/lang/Character.html#unicode` becomes `/reference/java/lang/Character#unicode`. | Other `//` hrefs, which name OpenJDK pages such as `../technotes/...`, `../specs/...`, `serialized-form.html` and `java/lang/doc-files/ValueBased.html` that have no developer.android.com page (`no_official_page`), an href that is not on a real `<a>` or `<see>` element outside `c`, `code`, `pre` and `format`, such as escaped markup in a code example (`not_link`), and channels with comments, CDATA or processing instructions (`layout_unsupported`). |
| `unicode-escapes` | Opt-in: runs only with `--pattern unicode-escapes`. Changes the Java Unicode escape `\u005C` (or `\u005c`) in text to the backslash that it stands for, as the official pages show it: `'\u005Cu20AC'` becomes `'\u20AC'`, and `\u005C\u005C` becomes `\\` (adjacent escapes are one change). Java source uses this escape so that the compiler does not read `\uXXXX` in a comment. | An escape directly before `u005C`, which would make a new escape (`nested_escape`), escapes inside a tag, including a quoted attribute value, or inside a `<format>` element (`inside_tag`), a backslash after an odd number of backslashes, which Java reads as text (`escaped_backslash`), escapes followed by a literal backslash, because decoding them would change how that backslash is read (`next_to_backslash`), and channels with comments or CDATA (`layout_unsupported`). |
| `mono-reference-links` | Opt-in: runs only with `--pattern mono-reference-links`. Removes a whole-line, top-level remarks `<para>` that holds only an `Android platform documentation` link to `https://developer.android.com/reference/mono/...`. These pages were for generated Java callable wrappers and return HTTP 404; the managed types have no official Android page. | A link paragraph that is the only content of the remarks (`only_content`), and links in other layouts (`layout_unsupported`). |
| `api-versions-since` | Opt-in: requires `--pattern api-versions-since --api-versions <file>`. Corrects only the introduction number in an existing direct `<Docs><since version="..." /></Docs>` channel from the explicitly provided platform `api-versions.xml`. Uses exact `Android.Runtime.Register` JNI class names (including `$`), method names and full descriptors, constructor `<init>` descriptors, and field names. Properties use their registered getter/setter, or an exact field-backed Register. Uses the entry's own `since`, otherwise its containing class's `since`. | Missing or unsupported registration (`no_register`, `unsupported_register`), managed runtime members (`managed_only`), missing exact source entries (`no_match`), duplicate source classes/members/registrations/channels or differing getter/setter introduction levels (`ambiguous`), removed classes/members (`removed`), deprecation-only tags (`deprecated_only`), invalid/empty/non-positive versions (`invalid_since`, `invalid_source_since`), mixed or attributed channels (`unsupported_layout`), and nested since elements (`nested_since`, one report per tag). Numerically equal values remain byte-identical. No tags or availability attributes are added or changed. |

For version repairs, provide a retained official platform metadata file explicitly;
there is no SDK-path default or network fallback. Supplying `--api-versions`
without the explicit pattern is rejected rather than selecting general repairs
or reference import. Source path and SHA-256 are recorded in repair and skip
entries. Preview and review **both** reports before each bounded apply:

```powershell
dotnet run tools\importer.cs -- --repair-docs --pattern api-versions-since --api-versions artifacts\api-versions.xml --path docs\xml\Android.Views --max-changes 10 --report artifacts\since-preview
# After reviewing both reports, repeat the same source and scope with --apply and a new report path.
```

Only the numeric introduction span changes. The existing `Added in API level `
prefix, a concatenated `Deprecated since API level N` suffix, quoting, spacing,
BOM and newlines are retained. Numeric `version="N"` attributes are supported
as well. Both current and source versions must be finite positive decimal
numbers; equal versions such as `37` and `37.0` are not normalized. A source
entry with `deprecated` but no own `since` still inherits a valid class `since`:
deprecation is not introduction metadata. An entry/class with no usable `since`
is skipped rather than inferred from `deprecated`, extension SDKs, managed
availability attributes, names, or native implementation behavior.
No since element is inserted; nested tags are reported and preserved because
they are not direct owner metadata. The registered repair self-tests exercise
these lookups, source and binding negatives, one-change writes, raw-byte
preservation and persisted zero-write repeats through the production path.

After member lookup, the rule checks the final introduction against the exact
registered containing class's positive numeric `since`. If an otherwise valid
registered member has no own platform entry (`no_match`) and its existing
introduction is below that class floor, only its introduction number is raised
to the floor (`api-versions-since:type_floor`). Equal or higher values stay
unchanged; no inheritance hierarchy or member introduction is inferred.
Every member Register must validate and have zero exact own entries before a
floor repair is eligible. For a getter/setter property, one missing accessor
cannot bypass a matching, ambiguous, removed or unsupported other accessor.
An ambiguous, removed, unregistered, unsupported or otherwise protected lookup
cannot authorize a floor repair: a numerically readable final value below the
floor is reported as `api-versions-since:below_type` with both values and
preserved. Existing `reference_conflict` protection remains in force. A missing,
ambiguous or removed owner class, or an invalid class `since`, supplies no floor.

Eight exact covariant `clone()` descriptors have a retained `reference_conflict`
exception. API 37.2 metadata (SHA256
`3cd2413cc3d1b285b1dff6d568116f351ae80c6274f3496e830e5669a9dd0ed9`)
tracks their return-type introduction later than the official reference's method
introduction. The rule skips these exact JNI identities and observed platform
versions without needing an external protection file; it does not invent a
replacement value. Other members, return descriptors and platform versions
remain eligible. Production tests cover all eight exceptions, persisted repeats,
and changed-version/return controls.

| Official reference (`clone()`) | Reference API | Conflicting platform API |
|---|---:|---:|
| [Notification](https://developer.android.com/reference/android/app/Notification#clone()) | 1 | 9 |
| [AppWidgetProviderInfo](https://developer.android.com/reference/android/appwidget/AppWidgetProviderInfo#clone()) | 3 | 17 |
| [ComponentName](https://developer.android.com/reference/android/content/ComponentName#clone()) | 1 | 8 |
| [Shape](https://developer.android.com/reference/android/graphics/drawable/shapes/Shape#clone()) | 1 | 3 |
| [SparseArray](https://developer.android.com/reference/android/util/SparseArray#clone()) | 1 | 14 |
| [SparseBooleanArray](https://developer.android.com/reference/android/util/SparseBooleanArray#clone()) | 1 | 14 |
| [SparseIntArray](https://developer.android.com/reference/android/util/SparseIntArray#clone()) | 1 | 14 |
| [RemoteViews](https://developer.android.com/reference/android/widget/RemoteViews#clone()) | 1 | 9 |

`ai-source-links`, `getter-setter-hrefs` and `restore-altmember` compare each
file with the same file in `--baseline <directory>`, a copy of `docs\xml` from
before AI-assisted authoring (commit `86f7744a1`). The default pattern set
includes them only when `--baseline` is given. Create the copy outside the
repository:

```powershell
New-Item -ItemType Directory C:\temp\docs-baseline | Out-Null
git archive 86f7744a1 docs/xml | tar -x -C C:\temp\docs-baseline
dotnet run tools\importer.cs -- --repair-docs --baseline C:\temp\docs-baseline\docs\xml --pattern restore-altmember --path docs\xml --max-changes 10000 --report artifacts\repair-altmember
```

`--protect-lines <file>` skips repairs that touch listed line spans, for example
spans that an open pull request changes. Each line has the form
`docs/xml/<path>.xml:<first>-<last>`; lines that start with `#` are ignored.
Derive the spans from `git diff -U0` against the pull request's merge base and
add one line of padding on each side.

Each repair replaces an exact lexical span inside one `<Docs>` channel and
keeps BOM, newlines and all other bytes; `restore-altmember` only appends
`<altmember>` elements after the last channel. Before a file is written, the mode
parses the result, checks that XML outside `<Docs>`, the channel list and the
placeholder count are unchanged, checks that every new cref resolves, and runs
the detection again to prove the repair is idempotent. `--max-changes` counts
repairs; review both reports before each scoped `--apply`. The self-tests run
the production path for dry runs, bounded applies, BOM/CRLF variants, pattern
selection, protected spans, unresolved crefs and byte-identical repeats.

## Android and Java reference import

### Repeated Parcelable and Java enum members

Use `--repeated-only` for `Creator`, `WriteToParcel`, `DescribeContents`,
Java enum `Values`/`ValueOf`, and inherited Parcelable constants. It fills
placeholders without changing existing documentation. It cannot be combined
with `--managed-only` and excludes builders, constructors, collection
`Values` properties, and text `ValueOf` factories.

```powershell
dotnet run tools\importer.cs -- --repeated-only --self-test
dotnet run tools\importer.cs -- --repeated-only --path docs\xml\Android.Graphics\Bitmap+Config.xml --member Values --max-changes 10 --cache C:\temp\android-doc-cache --report C:\temp\enum-preview
```

Review both reports before each scoped `--apply` run. Keep each apply at ten
changes or fewer. Use the same cache with `--offline` for repeat runs.

Rules check the assembly, type and member DocIds, JNI registration, managed
signature, return type, and ordered parameters. Missing or ambiguous source
declarations are reported, not filled.

`Creator` requires a public static final `Parcelable.Creator<T>` or
`ClassLoaderCreator<T>` source field for the registered Parcelable class
and the official creator contract. Managed nullable annotations do not
establish native null behavior.

Enums require the managed `Java.Lang.Enum` base, an official enum declaration,
and matching static method signatures. Missing method documentation can use
[JLS 8.9.3](https://docs.oracle.com/javase/specs/jls/se21/html/jls-8.html#jls-8.9.3).
The `ValueOf` name-matching and unknown/null-name rules also require the
Java 21 `Enum.valueOf` contract.

Parcelable methods must implement the matching interface member. Their class
documentation supplies flags, serialization details, and return bits. Only a
missing destination description can use `Parcelable.writeToParcel`'s contract;
its nullability sentence and flags description are not copied.

`InterfaceConsts` requires the generated field and registered Parcelable
sibling to match. The sibling's source must identify the inherited field
without a class-declared shadow; Parcelable must declare the constant.
The projection follows the pinned
[InterfaceConsts generator](https://github.com/dotnet/java-interop/blob/92b5d471f1e0f6164fc332b1f661b472f5cf3aad/tools/generator/SourceWriters/InterfaceConstsClass.cs).

Only unique direct plain-text placeholders change. Source links and attribution
are added only inside newly filled remarks. Offline self-tests cover source
checks, protected text, change limits, BOM/newlines, and zero-write repeat runs.

### Exact reference matching

The three `AppFunctionMetadata` access-level fields with malformed `ERROR(...)`
links have a narrow reference repair. It requires the complete original lead
paragraph, exact Java field declaration and canonical page, and the page's
independent `PROPERTY_ACCESS_LEVEL` and `PROPERTY_VALUE_ACCESS_LEVEL_SELF`
contracts. These establish the XML property link; the system value's literal
permission identifies the malformed permission reference. The recovered text
is used only for the exact registered managed fields and the matching projected
`AppFunctionMetadataAccessLevel.System` enum value. Changed declarations, text,
binding metadata, code-only copies, and missing corroboration do not enable the
repair. Existing authored documentation is preserved. Registered tests exercise
bounded offline applies and byte-identical persisted repeats.

Seven exact `SdkSandboxManager` source declarations contain the broken
`ERROR(/SurfacePackage)` link label. The importer can recover only that label,
including its occurrence in the request's receiver parameter, when the complete
native HTML fragment matches its pinned SHA-256 and the managed/JNI binding
matches. The Android 16 implementation imports
`android.view.SurfaceControlViewHost.SurfacePackage`; no behavior is inferred
from the broken site-root link. The fixtures in
`tools/importer-fixtures/sdksandbox-source-fragments.txt` retain the complete
native fragments as base64 with their hashes, from page SHA-256
`d4773b93a9924e9a23be63232207d9345d123cbaed3240c395f037843d5910a5`.
Changed declarations or provenance do not enable recovery, and future corrected
reference text follows ordinary parsing. Registered offline tests cover bounded
imports, parameter/prose separation, authored content, and persisted repeats.

The exact `EmbeddedBiometricPrompt.AuthenticationCallback.onAuthenticationError`
and `onAuthenticationHelp` declarations contain broken links to Android's
`BiometricConstants.Errors`, `BiometricFaceConstants.FaceAcquired`, and
`BiometricFingerprintConstants.FingerprintAcquired` annotations. The importer
retains those source names as plain text only for the two complete native
fragments in `tools/importer-fixtures/biometric-callback-source-fragments.txt`
and their exact managed/JNI bindings. The annotation declarations are verified
against the pinned Android 17 implementation; no equivalence to the complete
managed enum is inferred. Changed source or binding metadata does not enable
the recovery. Existing authored channels remain protected.

Twenty-four exact `SecurityLog` `TAG_*` field sections leave bare `<li>` items
open inside one paragraph, so the last item absorbs the rest of the section and
the field has no usable prose. The importer closes only that last item, at the
paragraph end or before a nested paragraph, when the complete native HTML
fragment matches its pinned SHA-256 and the `SecurityLogTags` enum field
binding, JNI field, and constant value match. Other `SecurityLog` sections,
`SecurityLog` constants, and other pages follow ordinary parsing.
`TAG_APP_PROCESS_START` (no sentence boundary before a nested sentence),
`TAG_REMOTE_LOCK` (trailing comma before the list separator), and
`TAG_OS_STARTUP` (nested list) stay withheld. The fixtures in
`tools/importer-fixtures/securitylog-source-fragments.txt` retain recovered,
withheld, and already parsed fragments as base64 with their hashes, from page
SHA-256 `4d645108a71f16aa4bd9a646b1d66d9ec072ef52a8f679ca9cff85e1c0c807b8`.
Offline tests create their own placeholders, check bounded applies, preserve
authored text and all bytes outside replaced summaries, and require a
byte-identical zero-write repeat.

Two exact `Android.Views` declarations have source-bound markup recovery.
`SurfaceControl.JankData.getDesiredPresentTimeNanos()` has a broken
`Transaction.setDesiredPresentTime` link label. The correction names
`Transaction.setDesiredPresentTimeNanos(long)`, verified by the
[pinned Android 17 implementation](https://android.googlesource.com/platform/frameworks/base/+/94b4c163b7dfe5ce3607f7bb8456f9573f7de57d/core/java/android/view/SurfaceControl.java#5835)
and the independently registered managed target.
`WindowManager.LayoutParams.screenBrightnessUnit` uses an opening `<ul>`
where its list should close. Only that final tag is corrected, retaining the
unit description, default, and ordered public unit choices.
The complete native fragments and their page/fragment SHA-256 values are
retained in `views-source-fragments.txt`. Recovery requires those exact bytes,
canonical source provenance, and the complete managed/JNI property identity,
including unique signatures, registrations, assemblies, and return metadata.
Changed fragments or bindings do not enable recovery; corrected future source
uses ordinary parsing. Recovered sources fill only direct plain placeholders,
with reference and attribution added only inside a newly filled remarks channel.
Authored or mixed channels, nested placeholders, and existing metadata are
preserved. The registered production tests cover bounded dry runs and applies,
attached binding and source negatives, LF/CRLF and UTF-8 BOM states, protected
bytes, and byte-identical persisted repeats. No missing value prose is inferred.

The importer uses the managed type registration, exact JNI names and descriptors,
and `JniField` owner metadata for projected constants. It also recognizes scalar
`JniTypeSignature` type metadata and `JniConstructorSignature` descriptors.
Narrow source-verified mappings cover Java.Interop runtime members whose upstream
implementation embeds an exact JNI member identifier and whose identity is also
confirmed by sibling generated binding metadata.
The exact `SslCertificate.DName` constructor maps its JNI-only enclosing instance
separately from the explicit Java `String` parameter. This exception requires the
verified managed declaration, ordered parameters, JNI registration, and canonical
Android constructor declaration; it does not apply to other inner constructors or
infer text for the enclosing instance.
Eight TextClassifiers string properties map to their registered `Formatted`
getters, following the pinned
[string-property generator](https://github.com/dotnet/java-interop/blob/87c5d3ea09de94c40424c1d3eb2bc2bd9a1449ff/tools/generator/SourceWriters/BoundPropertyStringVariant.cs).
Twelve Biometrics string properties map in the same way. Twelve unregistered
Biometrics `System.String` method overloads map to the registered
`Java.Lang.ICharSequence` sibling that the pinned
[string-overload generator](https://github.com/dotnet/java-interop/blob/87c5d3ea09de94c40424c1d3eb2bc2bd9a1449ff/tools/generator/SourceWriters/BoundMethodStringOverload.cs)
calls. At runtime, the overload must have exactly one sibling with the same
name, return type and parameter names, where only each `System.String`
parameter changes to `Java.Lang.ICharSequence`, and that sibling must carry the
listed JNI registration.
Five legacy `TextClassifier` fields use the official `TextClassifier` interface
page rather than the managed compatibility class's internal Java registration.
Focused self-tests compare every mapping with its canonical sibling registration
and reject unlisted member identities. Runtime checks require the exact owner,
assembly, managed signature, return type, and field or sibling getter registration;
negative tests exercise changed metadata. These mappings do not supply missing prose
or infer return documentation from a signature.
Array-rank `JniTypeSignature` metadata is not mapped to its element type because
Java API pages do not declare array wrapper types. It skips members with missing
registrations, unknown type descriptors, overload mismatches, ambiguous matches,
inherited-only detail, missing documentation channels, or source text that contains
only a Java type, nullability marker, cross-reference heading, or standalone
deprecation boilerplate. Android page license/trademark footers and update timestamps
are filtered, and literal Unicode escapes are decoded before XML escaping.

The exact `DevicePresenceEvent` constructor maps the Java parameter `event` to
the managed parameter `e`. The mapping requires the matching managed owner and
assembly, constructor and JNI signatures, ordered parameters, and canonical
Android source. Duplicate or conflicting managed metadata prevents the mapping.
It reads only the Parameters table; duplicate, malformed, reordered or
conflicting parameter rows are reported as ambiguous rather than selected.
Missing parameter rows are reported as missing. Other members do not use this
mapping.

Source prose is not imported for the exact `SaProposal.PSEUDORANDOM_FUNCTION_SHA2_512` field
when its complete Android description incorrectly names HMAC-SHA2-384. That channel
is reported as ambiguous instead of inventing replacement prose; existing authored
or imported documentation is preserved.

The `InferenceInput.Params.Builder` type summary can use the official paragraph
after its deprecation notice only when the managed type, registration, Android
declaration, source identity, and both source paragraphs match exactly. Withheld
or ambiguous source channels do not enable this selection. The XML type fixture
comes from the original placeholder snapshot; the HTML fixture retains the
relevant Android reference fragment from page SHA-256
`5118f5c33eee5d78e0ffa5265b9b14e525fcd254d6a7f0aab3941071da40e5e4`.
Offline production-path tests cover altered identities and source, authored
content, bounded writes, and byte-identical repeat runs.

Three further exact IKE channels are withheld rather than importing contradicted
contracts: the IPv6 requested-prefix getter's `-1` sentinel, the IKE-SA DH list
advertising `DH_GROUP_NONE`, and the Child-SA encryption list advertising 3DES.
The exact MOBIKE paragraph that confuses target SDK with device OS is excluded
while retaining its other official paragraphs. These member/source/full-text
guards do not affect valid sibling SA choices or shared constant descriptions.
Prior importer-owned copies can be withdrawn only when the complete original
source-reference/attribution structure and plain original channel match;
authored or mixed content, comments, CDATA, processing instructions, duplicate
channels, mismatched binding metadata, and changed source text are preserved.
Future corrected official source remains eligible. HTML tags
are removed with quoted attributes intact, and empty table description cells remain
empty rather than shifting Java types into prose. Java `deprecation-block` containers
are excluded before selecting exact `block` documentation. Android return tables are
selected only by an exact `Returns` heading cell, not by prose containing that word.
Remarks placeholder replacements retain every usable official source fragment in
order, rendering prose as `<para>` and Java code examples as
`<code lang="text/java">`. Stale links for the same source member are replaced
and current links are placed before existing attribution. Enum field prose,
source links, and attribution are emitted in `<summary>` because their
`<remarks>` are not published by ECMA2Yaml. A deprecated enum summary retains
both its caution and subsequent semantic value prose. The importer never creates
generic prose or falls back to AOSP. Existing non-placeholder documentation is
retained, except that an exact prior importer-generated caution-only enum summary
can be completed from the same authoritative source. A four-member allow-list
can correct the historic `ConcurrentHashMap` and `ConcurrentSkipListMap`
conditional Boolean return error only when the exact Java source URL, the full
old importer markup, and a `System.Boolean` managed return all match. Repair
eligibility is evaluated against the untouched summary and requires exactly
three importer-owned
paragraphs: plain deprecation prose, the exact field source reference, and exact
Android attribution. Additional nodes or markup preserve the summary verbatim.
For a structurally verified Android list with omitted closing tags, the importer
retains its nonempty list's immediately preceding colon-ended introduction as a
separate paragraph, followed by ordered list-item and trailing prose paragraphs.
Ordinary colon-ended fragments, empty lists, nested lists, and malformed list
markup retain the usual conservative filtering. A parser-layout refresh is allowed
only when the complete existing remarks exactly match a prior importer rendering
of the same source, including its source reference and attribution; authored or
mixed remarks are preserved. Prior-ownership comparisons normalize prose but
compare Java code text ordinally after XML newline normalization, so authored
code whitespace and comment boundaries cannot authorize a refresh.
The exact Android `BiometricPrompt.Builder.setAllowedAuthenticators(int)` remarks
refresh is withheld when the canonical source contains both the
`BIOMETRIC_WEAK` non-crypto and `BIOMETRIC_STRONG` crypto defaults but the parsed
list loses the former. Detection uses the table- and signature-free non-code
source paragraphs (including the retained legacy list representation), so
unrelated summary or safety-condition wording cannot bypass it. A mismatched
managed/JNI binding or canonical source identity is rejected before any writer.
The existing importer-owned remarks remain untouched and the report records
`source_channel_ambiguous`; a future source paragraph that preserves both
defaults remains eligible for an existing remarks placeholder.
The exact `BiometricManager.Strings.getPromptMessage()` and `getSettingName()`
return descriptions repeat the button-label text despite describing different
getter purposes. The [pinned framework declarations](https://android.googlesource.com/platform/frameworks/base/+/94b4c163b7dfe5ce3607f7bb8456f9573f7de57d/core/java/android/hardware/biometrics/BiometricManager.java)
and [service implementation](https://android.googlesource.com/platform/frameworks/base/+/94b4c163b7dfe5ce3607f7bb8456f9573f7de57d/services/core/java/com/android/server/biometrics/AuthService.java)
confirm distinct getter paths. The importer withholds only the exact copied
`value` text for the verified string aliases and registered `Formatted`
properties, reports `source_channel_ambiguous`, and does not infer a replacement.
If the copied value has mismatched binding or source provenance, the entire
mapping is withheld rather than writing any channels.
Other channels, the button-label getter, existing documentation, and future
corrected source remain eligible or preserved.
Repair of the known `Control.StatefulBuilder.setControlTemplate` paragraph boundary
is restricted to its exact Android member URL and verified lead-in/description,
preserving the source's blank line as two paragraphs without inventing punctuation.
The corresponding summary and remarks are regenerated together only when the
managed member ID, full old plain-text summary/remarks, exact source reference,
and Android attribution all match the prior importer output. Authored additions,
mixed content, source changes, and unsafe XML locations are reported and preserved.
The two-channel repair requires at least two remaining changes in the batch.
The exact no-listener `ImageDecoder.decodeDrawable(Source)` member has a separate
source-bound recovery for the official malformed `</p>.<br>` boundary that leaves
its worker-thread requirement outside the parsed paragraph stack. Recovery requires
the complete ordered create/default-settings/worker-thread contract, exact managed
DocId, static signature, `Drawable` return, `Source` parameter, JNI descriptor,
and canonical Android URL and label before any writer runs. Table, signature, and
code-only lookalikes are not recovered; authored or mixed existing remarks are
preserved, and a future correctly wrapped source paragraph remains ordinarily
eligible. A malformed-boundary source that retains only the create/default-settings
fragments is reported as ambiguous rather than falling back to an incomplete
remarks import.
The final `ControlsProviderService.onBind` and `onUnbind` overrides expose inherited
`Service` Javadoc that contradicts their implementations. Exact member-ID/source-URL
guards remove only the verified nullable-binder and default-false remarks sentences,
retaining the other verbatim reference sentences. The inherited `onUnbind` caller-choice
return is reported as `source_channel_ambiguous`, not replaced with implementation-derived
prose. Known prior importer output can be regenerated only with its complete original
remarks, plain summary/return channels, canonical source reference, and attribution
intact; its unsafe return is restored to `To be added.`. Authored or mixed content,
duplicate channels, altered metadata, and changed sources are preserved and reported.
Repairs for one member are atomic and require room for every affected channel.
Implementation verification is not an AOSP prose fallback.
The two final `CallRedirectionService` lifecycle overrides have separate,
channel-specific guards. For the exact registered `OnBind` declaration and
canonical Android source, only the complete known nullable-binder paragraph
loses `May return null if clients can not bind to the service.`; its remaining
sentences and Binder-thread guidance remain in order. For `OnUnbind`, only the
exact inherited caller-choice return is withheld as `source_channel_ambiguous`.
Its existing default-does-nothing/returns-false remarks are not rewritten.
The API 37.2 implementation at
`src/android/telecom/CallRedirectionService.java:330-338` always returns a new
binder from `onBind` and false from `onUnbind`. Verification uses the official
`source-37.2_r01.zip` archive, SHA-256
`9d637c3af6654a2f1b696b3d19c54bb77e38df2b0106116934703f314b3d4e84`,
not implementation-derived replacement prose.
First-fill guards require the exact managed/JNI declaration, canonical source
URL/label, native final declaration, and complete affected non-code paragraph
or return. Unrelated safe source context does not re-enable the defect.
Prior-copy repair additionally requires the entire original source contract
and complete plain importer-owned Docs, including untouched parameter/return
placeholders, summary, ordered remarks, reference and attribution. It removes
only the exact original paragraph's nullable sentence or restores the unsafe
return to `To be added.`, consuming one change and retaining every other byte.
Authored or mixed content, duplicate channels, comments, CDATA, processing
instructions, altered binding/source metadata and changed source are preserved;
no generic refresh can bypass a rejected prior-copy repair.
Corrected official source remains eligible for first-fill imports.
`telecom-redirection-fresh-legacy-output.json` records fresh timestamped
compatibility samples from the unchanged importer at commit
`dfab3d3dce6f3c28f14b9f13af5a413e20b00e17`, not historical APPLY outputs.
Its portable-PDB source checksum was verified before generation. Both the
untouched baseline members and independently placeholder-seeded first-fill
inputs ran through that real producer, using bounded offline preview/apply
commands and zero-write persisted repeats. Raw input/output bytes and hashes,
source-page/fragment hashes, producer hashes and execution receipts are retained;
the strict repair helper does not manufacture these samples.
The focused `--self-test-telecom` suite is also included in `--self-test`.
It verifies both prior-copy sample forms, bounded first fills and repairs,
authored/mixed and changed-binding/source preservation, LF/CRLF and UTF-8 BOM
combinations, corrected/contextual source controls, and byte-identical persisted
repeats through the production pipeline. The native HTML fixture is base64
encoded to preserve the original declaration bytes.
The seven final `SliceProvider` data-operation overrides also expose copied
`ContentProvider` contracts despite ignoring their operation arguments:
`delete`, `getType`, `insert`, the three `query` overloads, and `update`.
Their exact source channels are reported as `source_channel_ambiguous`.
Immutable SHA-256 fingerprints cover the registered JNI owner/name/descriptor,
managed signature and parameter/return bindings, canonical source URL and label,
and complete ordered parsed source contract, including code and parameter text.
The raw declared-source fixture makes these fingerprints reproducible.
Fingerprint serialization uses explicit source-generated JSON contracts so the
same ordered, escaped UTF-8 hash inputs work when reflection serialization is
disabled. The registered suite checks literal JSON bytes and all seven pinned
binding/source hashes without enabling reflection.
No implementation-derived replacement prose is imported. Corrected or removed
official guidance remains eligible. A prior copy is withdrawn one channel at
a time only when the entire Docs block matches the original plain importer
output or its already-withdrawn placeholders. Source reference and attribution
bytes are retained when remarks are withdrawn. Authored or mixed XML, comments,
CDATA, processing instructions, duplicate channels, altered metadata, changed
source, references or attribution preserve the existing documentation.
Every Java code body must also match ordinally after XML newline normalization
before any channel can be withdrawn; prose whitespace normalization cannot prove
code ownership. Registered max-one production negatives load both independent
Query samples, alter a line-comment boundary, and require zero changed files,
zero applied changes, and byte-identical persisted repeats.
The registered prior-copy tests load `slices-provider-legacy-output.json`, produced
by a fresh offline run of the unchanged importer from commit
`f4ce3c93a25be92426e1caa8f65294508c78bd4a` against isolated original binding
inputs. It retains the exact emitted XML bytes as base64, including attribution
whitespace, and records the producer, cache, output hashes and bounded commands.
These are fresh legacy-producer compatibility samples, not historical
production copies. Each complete emitted Docs block is independently compared
with the repair expectation before exercising the existing withdrawal and
preservation controls; the expectation helper does not seed the samples.
The final `HostApduService.onBind` and `HostNfcFService.onBind` overrides have
the same inherited nullable-binder defect. NFC-specific guards require the
exact managed sealed signature, JNI descriptor, parameter/return metadata,
canonical Android URL/label, and the complete exact unsafe non-code paragraph.
First-fill recognition is independent of unrelated summaries, surrounding prose,
Binder-thread guidance, and source parameter, return, or exception channels.
Only that paragraph is replaced, removing only
`May return null if clients can not bind to the service.`; every other paragraph
and channel remains unchanged and in source order. Known prior-owned remarks
are repaired only with the full original plain-text paragraphs, exact summary
and return, canonical reference, and recognized unchanged attribution. Authored
parameters are not changed, including their existing links and markup.
The six `PollingLoopType` summaries are held back when their full official text
describes a `POLLING_LOOP_TYPE` key in a Bundle passed to
`HostApduService.processPollingFrames(List)`. That callback receives polling
frames, not the internal Bundle. The exclusion requires the exact managed enum
field/value, canonical source URL/label, and complete original prose. Only the
presence of that exact non-code paragraph enables first-fill exclusion, even
with safe introductory or concluding context; corrected, removed, changed,
code-only, or malformed source does not enable it. Only the
exact prior importer-generated summary with its canonical reference and
attribution can be withdrawn to `To be added.`; no substitute description is
invented. Changed source, metadata, authored or mixed XML, CDATA, comments,
processing instructions, attributes, duplicate channels, and altered references
or attribution are preserved and reported. Registered first-fill, prior-owned
repair, negative-case, and byte-identical repeat tests exercise the complete
importer pipeline for all eight NFC members.
The same unsafe-summary marker is honored by generic enum-summary refreshes,
including list-gap completion, source-text refresh, truncated-summary rebuilding,
and reference/attribution reconciliation. A safe prior importer-owned summary
is retained byte-for-byte when contextual source still contains the complete
unsafe polling paragraph; the excluded summary is reported as
`source_channel_ambiguous` without consuming the change budget. Registered
regressions first produce safe summaries through the actual importer, then
exercise all six contextual polling refreshes and persisted zero-write repeats.
This downstream gate does not broaden NFC first-fill recognition or the strict
original-output repair predicate. Corrected, removed, changed, or code-only source
remains eligible under those unchanged rules.
Copied-description label repairs likewise check the unsafe marker for each
candidate's own target before any summary replacement or remarks removal.
Excluded legacy summaries are reported as `source_channel_ambiguous` without
consuming the budget or changing their source references, attribution or bytes.
Registered regressions exercise all six polling fields with explicitly
synthesized legacy-label inputs, not claimed historical importer output.
The options-taking `MediaBrowser.subscribe` and callback-taking `unsubscribe`
overloads omit options matching and callback identity in two reference
paragraphs. Only those exact paragraphs are excluded, with an explicit
`source_channel_ambiguous` report; the remaining reference prose is retained.
First-fill filtering requires the exact registered managed/JNI owner, name and
full descriptor, canonical Android URL and source label, and the complete known
unsafe plain paragraph. It is independent of summary and surrounding safe
context changes, retaining every other source paragraph in order and every other
channel unchanged. Corrected, removed, and code-only versions remain eligible.
Strict prior-owned repair recognition still requires the complete unchanged
source summary and paragraph sequence. The full unfiltered paragraph sequence
is retained independently of the first-fill exclusion marker; reordered or
duplicated unsafe paragraphs cannot authorize withdrawal merely because they
filter to the expected safe sequence. A prior imported copy
can lose only its unsafe paragraph when its complete plain summary, ordered
remarks, source reference, and attribution match known importer output.
Authored or mixed nodes, duplicate channels, altered sources, and mismatched
metadata are preserved. Removal leaves every retained metadata byte unchanged;
corrected future source prose remains eligible.
The known Android `SetOperatorPlmnIds` PLMN ordering defect is corrected only
when the exact Android source URL, managed member ID, parameter name, and full
importer-owned original parameter text all match; all other parameter
documentation is preserved.
Android.App.Admin repairs normalize the exact two ResetPasswordFlags
`resetPasswordWithToken` field descriptions from the source's scalar `byte`
notation to the registered `byte[]` signature before field rendering. The
restriction repair requires the exact managed member, source URL, rendered
parameter channel, and prior importer-owned output before restoring an unsafe
application-restriction sentinel to its placeholder. Exact member/URL/source
typo repairs apply only to proven importer-owned markup; authored and mixed
documentation remains unchanged, while a corrected importer-owned block stays
eligible for future refreshes.
For `DeviceAdminService.onBind`, the exact canonical source/member/plain-paragraph
allow-list removes only the contradicted nullable-binder sentence from new remarks.
The same write-time correction covers attribution-only enrichment, overlapping
remarks placeholders, and incomplete importer-owned refreshes. Strict recognition
of prior importer-owned XML still uses the unmodified official source; API
metadata, other documentation channels, and Binder-thread guidance are preserved.
`Android.Media.TV.Ads.TvAdService.OnBind` has a separate complete-contract guard:
the [pinned Android 16 implementation](https://android.googlesource.com/platform/frameworks/base/+/refs/tags/android-16.0.0_r1/media/java/android/media/tv/ad/TvAdService.java)
always returns its newly created binder,
so only the exact contradicted nullable-binder sentence is removed. Nullable
managed annotations and the independent Binder-thread paragraph remain unchanged.
`TvAdServiceInfo.WriteToParcel` separately corrects the exact `in to` source typo
in summary and remarks. Both require the complete original official declaration,
canonical URL and label, declaring Java owner, JNI descriptor, managed signature,
return type, and ordered parameter names/types; neither infers replacement prose
from implementation code. Corrections cover first fills, attribution-only
enrichment, overlapping placeholders, legacy Java-signature repair, and incomplete
importer-owned refreshes.
Prior-owned repair additionally requires complete matching original Docs and
changes only the exact text spans, preserving reference/attribution and raw
encoding/newlines. The two-channel parcel repair is atomic within its budget.
The unfiltered suite uses exact official declaration fixtures and actual registered
production paths, including persisted zero-write repeats, authored/provenance
negatives, and future corrected or removed source controls. There is no broad
nullable-binder or grammar normalization.
The two TV AD HTML fixtures are base64-encoded to retain the original source
bytes, including trailing whitespace, without introducing whitespace-check
exceptions; the suite decodes them before parsing the unchanged declarations.
Historical pre-TV-guard production APPLY outputs were not retained. Separate
JSON fixtures therefore identify **fresh**, timestamped production outputs of
the unchanged importer at immutable commit
`855613e7c309d2a1f829f70f5a32e2bcd6da1d4b`, not reconstructed history.
Both registered members were isolated from retained original XML without
changing their Docs, type/member/JNI metadata or DocIds, then imported offline
from the original official cache with bounded path, namespace and exact-member
scopes. The old producer applied two OnBind channels and four parcel channels;
both actual persisted repeats applied zero changes. The fixtures retain complete
raw input/output XML and prior Docs as base64, SHA-256, BOM/newline state, source
cache bindings, immutable producer blob/hash and original native execution
receipts. Regression repair seeds load those independently emitted complete
Docs, check agreement with the strict predicate, then verify exact repaired
complete blocks and every unchanged output byte. They do not use the predicate's
expected-Docs helper to manufacture legacy samples.

Four exact Android.Media declarations use the same guarded channel path.
`MediaPlayer.ProvideKeyResponse` withholds only the sentence that promises a null
result for streaming or release requests. The pinned
[MediaDrm JNI implementation](https://android.googlesource.com/platform/frameworks/base/+/94b4c163b7dfe5ce3607f7bb8456f9573f7de57d/media/jni/android_media_MediaDrm.cpp)
creates a Java byte array even for an empty successful key-set result. The
importer keeps the safe preceding sentences and does not infer a replacement
return contract. `MediaSession2.Builder.SetExtras` withholds its exact
null-accepting remarks; the
[Android 37.2 SDK source archive](https://dl.google.com/android/repository/source-37.2_r01.zip)
rejects null in `src/android/media/MediaSession2.java:599-609` (file SHA-256
`e059911995bfd49e2c943abf481c7453dec3d256db995d54e2580fba5aba7af5`).
The archive SHA-256 is
`9d637c3af6654a2f1b696b3d19c54bb77e38df2b0106116934703f314b3d4e84`;
its `src/source.properties` declares `AndroidVersion.ApiLevel=37.2`.
This identifies the published SDK source package without inferring an AOSP
commit mapping. Safe summary, parameter and return channels remain independent.
Reports identify these withheld contracts as `source_channel_ambiguous`.
The two `MediaFormat.QpOffsetRect.FlattenToString` summaries correct only the
complete known `Returns a a string` text under exact source and binding identity
checks. They fill summary placeholders only; they do not refresh existing prose
or import the source's unresolved remarks.

These rules require attached managed owners, type/member assembly and DocId,
managed signature, ordered parameter types/names, JNI registration, native
declaration, canonical source URL/label/kind, and the specified source text.
All parsed summary, parameter, return and exception channels must match.
The exclusions may retain additional plain source paragraphs; typo correction
and prior-owned withdrawal require the complete original paragraph sequence.
Prior-owned withdrawal requires complete original source and complete prior
Docs ownership; it changes only the unsafe paragraph. Authored or mixed
siblings, references, attribution, comments, CDATA and processing instructions
are protected. SetExtras restores that one paragraph to a placeholder rather
than supplying inferred prose.
`tools/importer-fixtures/media-source-contracts.json` retains complete native
fragments, hashes, raw inputs/outputs and **fresh** independent legacy producer
receipts from unchanged importer commit
`91582c12b1439fec3b77a33e5829d078c204da41`; these are not historical outputs.
Offline production tests cover bounded first fills and prior-owned repairs,
BOM/newline combinations, exact outside-span bytes, source and attached-owner
negative controls, future corrected sources, and persisted zero-write repeats.
Whitespace or entity variations within legacy prose, reference or attribution
paragraphs do not establish ownership and cannot enable withdrawal.

The DreamService focus callback's stale `View.onWindowFocusChangedNotLocked(boolean)`
source label is corrected only on its exact official member URL when the source
hyperlink targets `View#onWindowFocusChanged(boolean)`. An existing imported
paragraph is repaired only for the exact managed callback, complete old plain-text
paragraph, matching source reference, and unchanged recognized attribution.
Other prose, mixed content, and metadata are preserved.
Four channel-specific corrections cover the known `Android.Ranging.Ble.CS`
source typos in the security-level-one enum summary, builder Bluetooth-address
parameter, and parcel-write summary and remarks. They require the exact managed
member, canonical source URL, full original plain text, and complete source-proven
importer paragraph/reference/attribution structure. Authored or mixed markup,
changed source text, and duplicate channels are preserved. The same narrow
allow-list corrects newly imported source channels so later refreshes cannot
reintroduce these defects; no general grammar or punctuation normalization occurs.
Two additional allow-list channels correct the same `in to` spelling in the
exact `Android.App.Blob.BlobHandle.WriteToParcel` summary and remarks. They use
the same full-text, member, source URL, and importer-ownership requirements;
other parcel implementations and authored documentation are unchanged.
Registered production-path tests cover bounded first-fill, strict prior-owned
repair, provenance and JNI mismatches, authored markup, future corrected source,
and persisted zero-write repeats.
The same exact-text allow-list corrects `Tile.writeToParcel`'s `in to` typo.
For `SystemDataSyncFlags.CallMetadata`, it also removes the stray `}` after the
method reference in the exact Android `FLAG_CALL_METADATA` paragraph. The
managed field, canonical source URL, and complete original paragraph must all
match; changed or corrected source remains eligible without a general punctuation
repair. Only an exact prior importer-owned paragraph can be repaired.
The exact `BluetoothLeDeviceFilter.Builder.SetRenameFromName` source mistakenly
describes byte data and an advertised name. The
[pinned implementation](https://android.googlesource.com/platform/frameworks/base/+/94b4c163b7dfe5ce3607f7bb8456f9573f7de57d/core/java/android/companion/BluetoothLeDeviceFilter.java#143)
instead selects characters from the device's display name. Exact source-text
corrections cover its prefix, suffix, summary and remarks; the byte-based
overload, changed source text, and authored content are not rewritten.
For QuickSettings, the exact inherited `TileService.onBind` intent parameter is
withheld because its claim that extras are invisible contradicts the framework
binder extras. The nullable-binder prose and return channel remain eligible:
the implementation can return null after a remote-service failure. Only the
exact `Tile.STATE_ACTIVE` paragraph's incorrect default-state sentence is
excluded, retaining its active-state description and all other source paragraphs.
New tiles actually initialize to `STATE_INACTIVE`. These guards require the
exact managed member, canonical Android source URL, and original channel or
paragraph; unrelated summary edits and additional safe paragraphs cannot disable
them. Corrected official source remains eligible, and existing authored content
is not withdrawn.
Exact EAP channel guards additionally require the complete official source
contract, canonical URL and reference label, registered JNI descriptor, managed
return and parameter types, and (for repairs) the complete original importer-owned
Docs. `EapAkaInfo.Builder.SetReauthId` skips the source parameter that wrongly
describes a re-authentication ID as the client's EAP identity; an exact prior
import is withdrawn to its placeholder rather than replaced with inferred prose.
`EapSessionConfig.Builder.SetEapMsChapV2Config` corrects only the full known
`faciliate` return text. Both guards operate on first-fill imports as well as
strict prior-owned repairs. Changed source contracts, authored or mixed markup,
CDATA, comments, processing instructions, attributes, references, attribution,
and managed metadata prevent repairs and are preserved with a reported skip.
The registered `EapSessionConfig.EapAkaConfig.EapAkaOption` getter's exact
non-null return guarantee is withheld only from its published value channel.
The supported two-argument builder passes null options through the constructor
to the getter; pinned implementation excerpts verify this path without serving
as replacement prose or a Java runtime test. First-fill suppression depends on
the full defective return contract, registered getter descriptor, canonical
Android URL, and source kind, not unrelated summary or safe paragraph wording.
Withdrawal requires the complete original plain importer-owned Docs, reference,
and attribution and consumes one change. Future corrected source, including
removal of the false guarantee, remains eligible; no API metadata is changed.
The registered `ChangeLogTokenRequest.Builder.addDataOriginFilter(DataOrigin)`
parameter is withheld when its complete official contract describes a list of
package names for the single `DataOrigin` argument. The implementation adds that
one origin to a set; it is not used as replacement prose. This exclusion reuses
the exact registered-channel safeguards: managed identity/signature/types, JNI,
canonical source URL/label, and the complete original source must all match.
An exact prior importer-owned parameter can be withdrawn only with its complete
summary/return placeholders and metadata-only remarks, source reference, and
attribution intact. Authored or mixed content, including whitespace-only CDATA
at the Docs root, remarks container, or source-reference paragraph, and changed
source contracts are preserved. Corrected or removed source
prose remains eligible under the ordinary channel rules.

The parameterless `MediaRouteActionProvider.onCreateActionView()` return is
withheld when its complete official source contract promises a new non-null
view. The [pinned current platform implementation](https://android.googlesource.com/platform/frameworks/base/+/1cdfff555f4a21f71ccc978290e2e212e2f8b168/core/java/android/app/MediaRouteActionProvider.java#107)
always throws `UnsupportedOperationException`; it is evidence, not replacement
prose. The current API 37.2 implementation in the official
`source-37.2_r01.zip` archive has the same file SHA-256,
`09f116e12a5b2450538f36c531982b51ba25b87ae53937275a1ff21084699115`,
and the same throwing body at lines 107-111. The archive SHA-256 is
`9d637c3af6654a2f1b696b3d19c54bb77e38df2b0106116934703f314b3d4e84`.
The guard reuses the exact registered-channel rules and requires the
managed DocId, signature, return type, JNI descriptor, canonical source URL and
label, and full original source contract. The `MenuItem` overload is separate
and remains eligible. Authored content is preserved, and changed future source
remains eligible. The base64 native reference fixture has SHA-256
`6463d3a74b5b3e8e2695ece6dd1143a01d2e3ef52361adf3843572a7af80ea90`,
from page SHA-256
`02995ca27dcaa3906d9b31331306aac8b331f17e1945a0081a475294297ab792`.
Registered offline production tests cover the exclusion, changed binding and
source controls, authored content, a one-operation sibling fill, exact outside-span
byte preservation, and persisted zero-write repeats.

The same exact allow-list covers the RSSI builder's Bluetooth-address parameter
and RSSI parcel-write summary and remarks. The RSSI update-rate setter's malformed
default paragraph (an unresolved `ERROR(...)` label linked to the site root) is
excluded only for its exact managed member, declaring type, full JNI registration,
canonical Android member URL, and complete original paragraph text.
Its safe lead, parameter, and return documentation remain eligible, and the
excluded paragraph is reported as `source_channel_ambiguous`. Changed or corrected
official source is preserved; no default-value prose is inferred from implementation.
Unrelated summary edits or added safe paragraphs do not re-enable the malformed
paragraph; all other source paragraphs retain their original order.
The site-root link describes the observed source, not a required exclusion
predicate: the exact unresolved label remains unsafe even if its hyperlink
changes. Canonical member-page/JNI provenance is checked independently of that
inner hyperlink; no source-label correction is inferred from either link.
Ten exact `Android.Ranging.Raw` channels are withheld: all three update-rate
enum summaries, the BLE RSSI setter parameter
description naming the different BLE CS class, and the summary/remarks of three
parcel writers containing `in to`. These exclusions require the exact managed
member, canonical Android URL, Android source kind, and complete original text.
Frequent and Normal advertise WiFi PD intervals contradicted by the pinned
Android 17 implementation and omit the NAN RTT periodic-ranging enable condition.
Infrequent has a missing WiFi RTT condition. Implementation is verification
evidence only, never replacement documentation.
The enum summary remains withheld while its exact original non-code paragraph
is present anywhere in the source body, independent of summary edits or added
safe paragraphs, because enum summaries publish that body. Parcel remarks are
likewise withheld while their exact bad non-code paragraph remains anywhere in
the body; only the exact bad parcel summary is also withheld. A safe corrected
parcel summary remains eligible even when the bad remarks paragraph persists.
Setter summary/returns and parcel flags remain eligible.
No replacement prose is invented, no generic grammar correction occurs, and
existing authored or imported channels remain unchanged, except for strict
withdrawal of the exact original importer-owned Frequent/Normal summaries.
Withdrawal requires the exact JNI field owner/name, enum type/value/signature,
complete original source paragraph, canonical reference label/URL, and entire
plain summary/reference/attribution structure; it restores the placeholder in
one operation. Authored or mixed content, CDATA, comments, processing
instructions, attributes, duplicate channels, and altered metadata or
provenance preserve the entire original Docs.
Logical exclusions apply before every supported Raw writer, including nested
paragraph placeholders, enum completion, augmented-placeholder cleanup,
metadata-only enrichment, Java-signature and copied-description repairs,
and importer-owned refreshes. Original source paragraphs remain available for
strict ownership checks but cannot be rendered into withheld channels.
Official source with
the bad paragraph corrected or removed becomes eligible without changing the exclusion.
Changed paragraph text, code-only copies, and different member/source provenance
are unaffected. The exclusions do not reorder source paragraphs.
Java-signature remarks repairs likewise require only an unmodified Java signature,
the exact canonical Android source reference, and the exact Android attribution;
authored nodes are preserved. Summary repair selection is XML-aware, including
CDATA containing literal closing-tag text.
The Java 21 `ZoneId.SHORT_IDS` remarks are withheld only for the exact
`Java.Time.ZoneId.ShortIds` field-backed property, registered JNI field,
managed declaration, canonical source URL/label, native generic field declaration,
and complete obsolete alias-list paragraph. That paragraph promises fixed
`EST`/`HST`/`MST` offsets; Android API 37.2 instead maps them to
`America/Panama`, `Pacific/Honolulu`, and `America/Phoenix`.
Verification uses `src/java/time/ZoneId.java:188-260` in the official
`source-37.2_r01.zip` archive, SHA-256
`9d637c3af6654a2f1b696b3d19c54bb77e38df2b0106116934703f314b3d4e84`.
The guard does not change summary/value channels, rewrite existing documentation,
or infer replacement prose. The logical remarks exclusion also covers nested
paragraph placeholders and augmented or metadata-only remarks enrichment.
Safe surrounding context cannot re-enable the obsolete paragraph; corrected,
removed, changed, or code-only source remains eligible.
`java-time-shortids-reference.html.b64` retains the exact native field section,
SHA-256 `dd70e6054a051fda2cd8853067bd93a9cae744fe966fa655ee809085afc7efa7`.
Registered offline production tests cover binding/source negatives, authored and
prior-owned preservation, bounded sibling fills, BOM/newlines, and persisted repeats.

The Java 21 `ZoneRules.getTransition(LocalDateTime)` example's `rule`/`rules`
receiver typo can be repaired only for the exact managed member, source URL,
original code block, and complete importer-owned source remarks. Authored
content, changed code or whitespace, and mismatched source structure are
preserved.
The Android `Dataset.Builder.setField(AutofillId, Field)` "new workflow" example
gets back the guard that skips `fieldBuilder.setPresentations(...)` when the
menu, inline and dialog presentations are all null, because
`Presentations.onConstructed()` throws `IllegalStateException` for that input.
The same exact-member, source-URL, code and importer-owned-remarks limits apply.
The guard also applies on the first import and on importer-owned remarks
refreshes; existing-example repairs retain the file's line endings.
The exact Java 21 `ZoneOffsetTransitionRule.of(...)` `time` parameter channel
is skipped when its complete source text unconditionally uses the before-offset
time base: `UTC` and `STANDARD` instead use the selected `TimeDefinition`.
An earlier importer-owned copy of that exact parameter can be withdrawn to its
placeholder only with the exact managed member, canonical URL, full source text,
plain original parameter markup, and complete importer-owned source remarks.
Authored or mixed content, CDATA, comments, processing instructions, mismatched
source/parameter metadata, and all other parameter channels are preserved.
Repair-only mapping or source failures are reported against the `summary` target.
Existing self-closing `<remarks />` elements are expanded in place rather than
duplicated. Importer-owned remarks refreshes and copied-description repairs use
parser-corresponding element spans and skip layouts that cannot be located
unambiguously. Copied-description repairs additionally require an actual,
importer-owned source-reference element and only replace direct-text summaries
or remarks paragraphs; mixed-content paragraphs are reported and preserved.
Java explanatory lead-ins immediately preceding a code block are retained with
their trailing colon only when they use a source-proven code-introduction form;
ordinary incomplete prose remains excluded.
The declared `Gesture`, `GesturePoint`, and `GestureStroke` `clone()` remarks
retain three exact official colon-ended introductions only before their exact,
adjacent nonempty clone expressions. This preserves the source's general-intent,
non-absolute-requirement, and typical-equality qualifications in source order.
Other URLs, changed introductions or expressions, empty code, and intervening
blocks cannot enable these introductions. An earlier importer-owned copy that
omitted them can be refreshed only with the exact managed/JNI identity, mapped
canonical member URL, complete original source paragraphs and code, and complete
original plain remarks/reference/attribution structure. Authored additions,
mixed markup, CDATA, comments, processing instructions, duplicate remarks, and
changed source or binding provenance are preserved. The repair retains the
original reference and attribution element bytes. The exact prior complete
clone remarks with normalized attribution can restore the known original
nonbreaking spaces only when the entire source, mapped identity, plain importer
reference/attribution, original mixed-code summary, and plain return also match;
only that attribution element changes. Registered first-fill and
prior-copy regression tests exercise one-operation limits and byte-identical
zero-write repeats.
Android CDDL introductions ending in `CBOR with the following CDDL:` are likewise
retained only immediately before a non-empty code block, preserving certificate
extension metadata that introduces the schema. This is checked in parsed block
order for both nested and sibling paragraph/code elements. Empty code or
intervening paragraphs cannot make a later code block eligible. A standalone
introduction or unrelated incomplete Android prose remains excluded.
Source-proven Java remarks with an
exact Android attribution can receive missing ordered source fragments without
altering that attribution. A plain source paragraph may own one exact
whitespace-normalized source fragment or one exact consecutive sequence of
such fragments; the established `Added in <version>.` annotation is retained
only as non-source metadata after all source prose. Source and retained
paragraphs must contain only text and whitespace: comments, CDATA, processing
instructions, and child markup cause a reported no-edit skip. Legacy Android
attribution paragraphs are treated as
importer metadata only when their complete parsed markup and normalized text
match a known generated form; lookalikes with authored content are preserved
and reported.
Source-reference reconciliation likewise uses parsed importer-owned paragraphs
and element spans: stale references are replaced and duplicates removed only
when their XML elements are safely located. Literal markup in comments, CDATA,
or processing instructions, and authored references or attribution, are never
modified; unsafe source-reference locations are reported as skips.

The `KeyStoreException.RetryPolicy` value channel is skipped when its exact
managed member ID, official `getRetryPolicy()` URL, and complete source return
text match the known incorrect flag-combination wording. Retry policies are
mutually exclusive codes, not flags. The guard does not affect other channels,
members, URLs, corrected source text, or existing authored documentation.

Eight exact Provider column-interface pairs have a separate declared-source
mapping: `MediaStore.Audio.IAudioColumns` / `AudioColumns`,
`MediaStore.Audio.IAlbumColumns` / `AlbumColumns`,
`MediaStore.Images.IImageColumns` / `ImageColumns`,
`MediaStore.Video.IVideoColumns` / `VideoColumns`,
`MediaStore.Audio.IArtistColumns` / `ArtistColumns`,
`MediaStore.Audio.IGenresColumns` / `GenresColumns`,
`MediaStore.DeletedFiles.IDeletedFilesColumns` / `DeletedFilesColumns`, and
`MediaStore.Files.IFileColumns` / `FileColumns`. The pinned
[interface generator](https://github.com/dotnet/java-interop/blob/87c5d3ea09de94c40424c1d3eb2bc2bd9a1449ff/tools/generator/SourceWriters/BoundInterface.cs)
omits registration on constant-only interfaces; the
[compatibility-class generator](https://github.com/dotnet/java-interop/blob/87c5d3ea09de94c40424c1d3eb2bc2bd9a1449ff/tools/generator/SourceWriters/InterfaceMemberAlternativeClass.cs)
places its obsolete projection in `mono/internal/`.
Both managed siblings must match their exact namespace, assembly, type and
member signatures, DocIds, string return types and JNI field identities.
An explicit field allow-list also requires the canonical declared Android
interface and the exact native String constant value. Values are verified
against the official API 37.2 implementation archive, SHA-256
`9d637c3af6654a2f1b696b3d19c54bb77e38df2b0106116934703f314b3d4e84`.
Inherited-only or removed fields, missing siblings, changed source declarations
or values, and unlisted projections are not mapped.
Playlists projections remain unsupported because their interface type metadata
does not match the unchanged guard.
Invalid metadata on an allow-listed projection cannot fall through
to ordinary JNI-field routing. Only direct placeholders
can change; authored or mixed channels, nested placeholders and existing
reference/attribution bytes are preserved. No prose is inferred from the
implementation. Native declaration fragments with page and fragment hashes
are retained in `provider-columns-source-fragments.txt`. Production tests
exercise all allowed fields in both siblings, attached-owner metadata and
source mutations, bounded writes, encoding/newline preservation, and persisted
zero-write repeats. The focused `--self-test-provider` suite also runs as part
of `--self-test`.

The exact `ArtistColumns.NUMBER_OF_TRACKS` summary and remarks describe an
album count. They are withheld for both allowed managed siblings when their
full known text, canonical declared source, JNI field and String value match.
The [pinned media database implementation](https://android.googlesource.com/platform/packages/providers/MediaProvider/+/a183e2b92c71d86ec7b104c116ef3f4dbcbb523f/src/com/android/providers/media/DatabaseHelper.java#1604)
counts distinct audio row IDs for tracks and distinct album IDs for albums.
Its file SHA-256 is
`30a8dbee47a14b170aa892ecd2fc6cecc084fa78ba666b26d1ac1af96df513dd`.
This is evidence for exclusion, not replacement prose. A safe new summary
does not enable the incorrect remarks paragraph. Corrected source and the
separate album-count field remain eligible. Authored content and prior copies
are preserved; there is no general prior-copy withdrawal.
`provider-artist-tracks-prior-docs.txt` retains actual bounded first-fill output,
its producer checksum and the output commit/blob identity. Registered tests
verify that copy's hash and preserve it in both attached managed siblings.

`Android.Media.Quality` has source-bound first-fill exclusions for eight
`WriteToParcel(Parcel, int)` summary/remarks pairs containing the exact
`Flatten this object in to a Parcel.` typo, the two `GetAvailable*Profiles`
returns describing a single nullable profile despite a collection declaration,
and `ParameterCapability.ParameterType` value prose advertising combinations
of mutually exclusive type codes. Each exclusion requires the original full
official declaration (including return type), canonical URL/source label,
managed DocId/C# signature/return/ordered parameters, JNI registration, and
complete affected source channel. Safe direct placeholder channels remain
eligible. These guarded owners take a first-fill-only path: nested placeholders,
existing documentation, metadata-only enrichment, repairs and refreshes are
preserved, not normalized. Corrected official channels remain eligible.
Source reference and attribution are attached only inside newly filled direct
remarks, atomically with that fill. Existing references in authored summaries
and excluded returns are not reconciled or removed. Mixed-authored regressions
exercise a one-operation remarks fill, accurate skipped-return reporting, and
literal protected-channel and outside-remarks byte preservation across LF/CRLF
and UTF-8 BOM states, including dry runs and persisted zero-write repeats.
The registered ordinary suite uses complete native contiguous source fragments
with byte lengths/SHA-256 and original managed-owner fixtures, exercises real
bounded offline production applies and zero-write repeats, and checks changed
provenance/declarations/signatures and authored/nested preservation. These are
fresh fixtures, not historical producer-output claims.

The OOB `OobInitiatorRangingConfigSecurityLevel.Secure` enum source is withheld
when its complete official description calls the provisioned-STS/security-level-four
mode "Basic security level". The exclusion requires its canonical Android URL
and source label, the exact managed enum field/type/value, and registered
`SECURITY_LEVEL_SECURE` JNI field. Its summary and logical remarks remain
unchanged and are reported as ambiguous; no replacement security contract is
inferred. The sibling Basic field, future corrected or removed defective source
prose, and all existing authored documentation remain unaffected.

The `ProtoOutputStream.makeToken(int, boolean, int, int, int)` remarks channel
is skipped only for its exact managed identity, registered JNI owner/signature,
managed return type, canonical Android URL, and complete original source paragraph
anywhere in the source remarks. Unrelated summary edits or added safe paragraphs
before or after that paragraph cannot re-enable its import.
That paragraph mixes capacities of 512 and 524,288 with the maximum encoded
values of 9-bit and 19-bit fields. Wrapped depth checks and negative object IDs
do not make those stated maxima representable. The safe summary remains eligible;
correcting or removing the unsafe paragraph restores remarks eligibility.
Other source text and existing authored documentation are preserved. No
implementation-derived replacement prose is imported.
The logical remarks exclusion also covers nested paragraph placeholders (including
those in summaries), metadata-only enrichment, placeholder cleanup, Java-signature
repair, and importer-owned refresh. These layouts retain their complete original
bytes; excluded operations are reported against `remarks`, not `summary`.

The exact `ChooserSession.removeStateListener(StateListener)` detail is withheld
while its complete description names an `UpdateListener` callback. The guard
requires the canonical Android member URL and label, declaring type, full JNI
descriptor, managed signature and parameter types, and the original non-null
parameter contract. It rejects the entire ambiguous mapping before any first-fill,
enrichment, or repair can write, preserving existing authored and prior imported
Docs unchanged. No replacement listener prose is inferred. Corrected or removed
stale descriptions remain eligible, and unrelated Chooser members are unaffected.

The `FetchAndJoinCustomAudienceRequest.Builder.setFetchUri(Uri)` reference has
an extra `()}` after its correctly linked `getFetchUri()` label. Only the exact
official owner, member URL, hyperlink, label and complete paragraph permit
removal of that trailing token. Other malformed or changed references remain
withheld. This rendering fix does not infer missing parameter or return prose.

The `IkeProtocolErrorType.NoAdditionalSas` enum summary is skipped when its exact
managed field, canonical `IkeProtocolException.ERROR_TYPE_NO_ADDITIONAL_SAS`
Android URL, and complete source prose match `No additional SAa are acceptable`.
The undefined `SAa` term is not guessed or silently corrected. This exclusion
is checked in the production `JniField` mapping before its early return;
other constants, changed source prose, and authored documentation are preserved.

The projected `ConversationActivity.Anniversary` summary and augmented remarks
are withheld when its
complete official `ConversationStatus.ACTIVITY_ANNIVERSARY` sentence says
`and anniversary`. This first-fill-only guard requires the exact managed enum
field and return type, registered JNI field and `JniField` owner, canonical
Android URL, source kind, and complete original summary and paragraph.
No replacement wording is guessed and existing non-placeholder documentation,
including the legacy constant's prose, is preserved. Enum enrichment also
preserves the still-placeholder summary and its existing metadata rather than
wrapping it in a nested placeholder. Corrected official source remains eligible.
Registered production tests cover direct-text and empty-paragraph augmented
remarks with canonical reference and attribution, one-change safe sibling fills,
raw source and binding nonmatches, future corrected or removed source, authored
markup preservation, and byte-identical zero-write repeats.

The string overload of the Controls `RangeTemplate` constructor withholds the
exact official remarks containing strict endpoint inequalities rather than
guessing an inclusive-endpoint correction. This exclusion requires the exact
managed overload, registered JNI owner and descriptor, Android source kind,
canonical source-member URL, and the complete known-bad non-code paragraph.
Harmless summary changes, safe paragraphs before or after it, and independent
formatting guidance cannot bypass the exclusion while that paragraph persists.
Corrected or removed bad prose and code-only lookalikes do not trigger it.
Only the remarks channel is withheld; safe parameters and summaries remain
eligible, and existing authored or prior importer-owned documentation is preserved.
The whole-remarks exclusion also gates selection and execution of the earlier
signature-only and augmented-placeholder metadata repair writers. An empty
filtered paragraph list is not evidence of missing source for these writers:
deliberately withheld remarks retain their signature, reference and attribution
byte-for-byte, including on persisted one-operation repeats. Corrected official
source remains eligible for the existing independently validated repairs.

The exact `VibrationEffect.Builder.addEvents(long,List<Event>)` timeline
paragraph is withheld only when the registered JNI descriptor, managed member,
canonical Android source URL and label, full non-code remarks, and non-negative
shift parameter contract all match. Its claim that the non-negative shift can
move events backward is not rewritten. The safe lead, example, overlap
validation, and event-retrieval paragraphs remain eligible. An exact prior
importer-owned remarks block can lose only that paragraph when its complete
source-reference and attribution structure also matches; authored or mixed
documentation and changed future source are preserved.

Existing non-placeholder remarks are retained unless their full structure proves
they were generated by this importer: non-empty plain `<para>` or Java `<code>`
elements must be an ordered subset beginning with the exact first visible source
element, followed only by the exact mapped source-reference paragraph and Android
attribution (when applicable). Any extra nodes, markup, source mismatch, or
out-of-order content preserves the remarks verbatim. Eligible remarks are rebuilt
from the complete ordered visible source paragraphs and code blocks, rather than
having text appended. Nested Android code-container markup for one physical
sample is coalesced, while separate repeated visible blocks remain in order.

For `FormattedNumber.appendTo(A)` and `FormattedNumberRange.appendTo(A)`, the
Android anchor uses a type variable rather than its erased JNI type. A narrow
mapping requires the exact managed signature, JNI `Appendable` descriptor,
`A extends java.lang.Appendable` binding metadata, canonical source identity,
and `public A appendTo (A appendable)` source declaration. No general type-variable
guessing is added.

Three ICU Number channels are withheld for exact known source defects:
`getIdentityResult()` names the nonexistent `RangeIdentityType` in its value
description and mistakes endpoint equality for proof that a display fallback
was used; `UnitWidth.ISO_CODE` calls the alphabetic currency code three-digit;
and `RangeIdentityFallback.APPROXIMATELY` contradicts its approximation pattern
with an always-use-range instruction. Safe sibling channels remain eligible.
These guards preserve authored text and accept future corrected source; they
do not derive replacement prose from implementation code.
The registered self-tests use hashed native declaration fragments in
`tools/importer-fixtures/icu-number-source-fragments.txt`. They cover mapping
and provenance nonmatches, corrected source, contextual contradictions,
authored content, dry runs, bounded offline applies, byte preservation and
zero-write repeats.

Official pages are cached by URL hash. Network requests use a clear user agent,
bounded concurrency, a size limit, and deterministic retry/backoff. `--offline`
only reads the cache. `--report path` writes a deterministic JSON report and an
adjacent text report.

On apply, each changed file is reparsed before and after an atomic write while
retaining its original newline convention and UTF-8 BOM state. Report entries
remain `would_apply` until the corresponding atomic write succeeds; partial
failures retain the completed-file count and source counters. Run `git diff
--check` after a batch.

Remarks refreshes copy the original source-reference and attribution element
bytes, including nonbreaking spaces. Augmented remarks fills replace only the
placeholder span; they do not serialize retained metadata or change its newlines.
Empty paragraphs with attributes, comments, CDATA or processing instructions
are not replacement placeholders.

Exact source exclusions withhold the unfinished `AudioMetadata.Format.KEY_BIT_RATE`
summary and remarks, the malformed `BlendMode.COLOR_BURN` and `COLOR_DODGE`
equation remarks, and the `UnicodeBlock.PRIVATE_USE` / `PRIVATE_USE_AREA` prose
that calls object fields `int`. The exact `SoftApConfiguration.Builder.setBssid`
remarks are withheld because they refer to unlisted permissions after unresolved
source links. Safe separate channels remain eligible. No replacement prose or
equations are inferred, and existing documentation is not withdrawn.
Changed or removed defective source text does not enable these exclusions.

The exact `Dalvik.Bytecode.IOpcodes` constant-only interface and its obsolete
`Opcodes` compatibility class can use the native `dalvik.bytecode.Opcodes`
reference for their type descriptions, nineteen deprecated implementation
detail fields and thirty-nine never-implemented jumbo fields. The pinned
[interface generator](https://github.com/dotnet/java-interop/blob/87c5d3ea09de94c40424c1d3eb2bc2bd9a1449ff/tools/generator/SourceWriters/BoundInterface.cs)
omits registration on constant-only interfaces; its
[compatibility-class generator](https://github.com/dotnet/java-interop/blob/87c5d3ea09de94c40424c1d3eb2bc2bd9a1449ff/tools/generator/SourceWriters/InterfaceMemberAlternativeClass.cs)
uses the `mono/internal/` registration. Both sibling files must match the exact
managed owner, assembly and type signatures. Each listed field must match both
siblings' JNI names, managed signatures, DocIds, integer return types and pinned
[native values](https://android.googlesource.com/platform/libcore/+/fff4fcc0cf7f080cf2511cbb57561482b13b218f/dalvik/src/main/java/dalvik/bytecode/Opcodes.java).
The official page must declare the exact interface and field with that value.
The jumbo mappings do not include the implemented `OP_CONST_STRING_JUMBO` or
confuse `OP_CONST_CLASS_JUMBO` with the distinct `OP_CONST_METHOD_TYPE` field
that has the same numeric value. Other constants, missing prose and empty
channels are not filled. Native hashed
fixtures and offline production tests cover both projections, changed bindings
and sources, authored documentation, bounded writes, byte preservation and
persisted zero-write repeats.

Further reviewed exclusions cover exact ICU return and date-format errors, the
lost `java.text.MessageFormat` link qualification, incomplete Net and Provider
result lists, conflicting PeopleContract restrictions, the PeopleContract list
marker, and the WifiNetworkSuggestion priority range. Graphics exclusions hold
the proven blend and bitmap packing errors, omitted linear-transfer details,
equation-dependent TransferParameters prose, and the contradictory adaptation
ID sentence. The two BT.2020/BT.709 summaries that stop at `Rec.` are withheld
without changing the general summary splitter. Safe sibling channels remain
eligible, and authored documentation is not repaired or removed.
The four Java 21 `Spliterators.Abstract*Spliterator.estimateSize()` summaries
that stop inside `Consumer<?` are also withheld. Their valid remarks and return
channels remain eligible; no general generic-type or sentence-parser change
is made.
The exact Android `FilePermission` and `SerializablePermission` projections
have a separate, source-pinned legacy-security path. Java 21 permission checks,
action lists and retained permission names contradict the API 37.2 Android
stubs. Complete binding metadata, canonical declarations and full parsed source
fingerprints are required. Contradicted channels are reported as ambiguous,
without replacement prose or generic enrichment; safe constructor parameter
labels remain eligible. Changed source or binding identity is preserved and
reported rather than guessed.
Prior-copy withdrawal requires the complete exact original Docs snapshot,
independently reproduced by the immutable importer at
`8f08cbfd813a176044a947587916c153865f61d2`. The `Implies` exception additionally
requires the exact mixed-owner snapshot from review commit
`3c24283038340cf92288d8fcdee2f4ea390790ee`: only its independently unchanged
parameter and return spans are withdrawn, never its authored paragraph.
Other repairs remove only contradicted producer-owned spans and retain every
source-reference and attribution byte. Each member's repair is atomic within
the change budget. `java-io-legacy-security.json` retains original binding bytes,
independent producer inputs/outputs, the reviewed mixed snapshot, native source
fragments and SDK archive provenance. Registered offline tests cover first fills,
historical ownership, altered content/source/binding, bounded writes, BOM/newline
preservation and persisted zero-write repeats.
The exact `HardwareBufferRenderer.RenderRequest.setColorSpace` remarks are
withheld when their non-null requirement conflicts with the parameter's
documented null-to-SRGB behavior. The summary and parameter remain eligible.
The exact `WifiMode.FullLowLatency` enum summary is withheld when it includes
the stale dual-lock background fallback to `WIFI_MODE_FULL_HIGH_PERF`.
Independent fields remain eligible; no replacement behavior is inferred.
The Java 21 `TreeSet.subSet(E, boolean, E, boolean)` and
`tailSet(E, boolean)` return text is withheld when it promises fixed endpoint
inclusion despite the exact inclusion-flag contracts. Valid summaries,
parameters and unflagged overloads remain eligible.
The exact `MessageFormat.Field.ARGUMENT` remarks that promise only an Integer
array index are withheld because Map arguments use String names. Its safe
summary remains eligible. The seven `RelativeDateTimeUnit` weekday summary
and remarks channels are withheld only for the complete numeric-offset examples
rejected by the shipped formatter. Retained qualitative text is not replaced,
and numeric day units remain eligible.

Direct remarks placeholders use the same XML decoding and whitespace
normalization during selection and replacement. Repeated spaces, inter-word
newlines and numeric character references are accepted. Surrounding whitespace
and adjacent metadata retain their original bytes.

The focused preservation tests also run in `--self-test`. Their base64 source
fragments retain exact native declaration bytes, with full-page and fragment
SHA-256 values in `tools/importer-fixtures/preservation-source-fragments.txt`
and `tools/importer-fixtures/reviewed-source-fragments.txt`
(`name|page hash|fragment hash|base64`). The reviewed-source tests check exact
registered owners, channel boundaries, changed sources and valid siblings.
The preservation tests use isolated copies of the
registered XML inputs, cover LF/CRLF and UTF-8 BOM states, check protected bytes,
and require zero-write persisted repeats.

Limitations:

- Java module routing is intentionally limited to `java.base`, `java.sql`,
  `java.xml`, and `java.net.http`.
- Documentation is imported as XML-escaped plain text; source HTML formatting
  is not reproduced.
- Only existing placeholders are replaced. Exception text is filled only when
  an existing managed `cref` has one unambiguous source exception match.
- Source-page layout changes cause conservative skips rather than guessed text.
- The exact stale `ResponderConfig.Builder.set80211mcSupported(boolean)` summary
  and remarks are reported and skipped because they incorrectly rule out the
  separately configured IEEE 802.11az protocol when IEEE 802.11mc support is false.
  This guard requires the complete original prose, canonical source URL, source
  identity and managed member; valid parameter and return channels remain eligible.
- The exact `ResponderConfig.Builder.setChannelWidth(int)` summary, remarks and
  parameter text are likewise skipped when they describe encoded `ScanResult`
  channel-width constants as numeric MHz values. The full original parameter
  description must also match; the valid builder return channel remains eligible.
- Exact stale remarks for `ResponderConfig.Builder.setMacAddress(MacAddress)`
  exclude valid USD-only identification, while `PasnConfig.Builder.setWifiSsid`
  and `PasnConfig.getWifiSsid` overlook PMK-authenticated PASN without a password
  or SSID. Only these three remarks channels are withheld when the managed
  member, canonical URL, source identity, complete summary and ordered original
  paragraphs match. Safe summaries, parameters and returns remain eligible,
  as does changed official prose. A bounded repair replaces the complete stale
  importer-owned prose with a placeholder only when the entire remarks structure,
  reference and attribution match; the reference and attribution are retained.
  Authored or mixed XML, CDATA, comments, processing instructions, duplicate
  channels and mismatched provenance are reported and preserved.
- The two `MultisensoryManager` drag-indicator token remarks retain their exact
  official continuous-effect sentence. Only their exact Android source URLs and
  generated `ERROR(MultisensoryContinuousEffectModifier/...)` link wrapper are
  normalized to the linked type name; unrelated malformed source markup remains
  a conservative skip.
- `Device.Builder.setUdi(String)` retains its complete official permission and
  upsert-exception paragraph only when the canonical member URL contains the
  unchanged `ERROR(/HealthPermissions#WRITE_DEVICE_UDI)` wrapper and complete
  source text. That wrapper is normalized to the official
  `android.permission.health.WRITE_DEVICE_UDI` value verified by
  `HealthPermissions.WRITE_DEVICE_UDI`. Rendering additionally requires the
  exact managed `SetUdi(String)` member, JNI descriptor, Android source label,
  and URL. Recovery runs only in method prose after parameter, return, and
  exception tables are separated; matching malformed table text is retained in
  its original channel and receives the ordinary conservative `ERROR(...)` skip.
  The recovery event is retained as member-scoped provenance through later prose
  formatting, including flat-list coalescing. A recovered contract that fails
  any managed/source identity check rejects the entire mapping so no derived
  summary or remarks can be written. Other managed
  identities, URLs, malformed wrappers, or changed paragraphs retain the
  ordinary conservative skip. Existing
  authored or mixed remarks remain protected by the ordinary importer-ownership
  checks.
- `ReadMedicalResourcesInitialRequest.Builder.setPageSize(int)` and
  `ReadMedicalResourcesPageRequest.Builder.setPageSize(int)` render the
  `pageSize` range as `ERROR(/android.health.connect.Constants#MINIMUM_PAGE_SIZE)`
  and `ERROR(/android.health.connect.Constants#MAXIMUM_PAGE_SIZE)`. These two
  tokens are replaced with `1` and `5000` only in the `pageSize` parameter cell,
  and only when the canonical member URL and title match, the member has one
  `Parameters` table with the exact parameter row, and one `Throws` table with
  the exact `IllegalArgumentException` row ("less than 1 or more than 5000").
  Each table must have exactly one data row. Rendering also requires the exact
  managed type, `Mono.Android` type and member assemblies, DocId, C# signature,
  return type, `pageSize` parameter, and `(I)` JNI descriptor; otherwise the
  mapping is skipped as `source_channel_ambiguous`. The global `ERROR(...)` skip
  is unchanged. The `ReadMedicalResourcesRequest.getPageSize()` return is not
  repaired because its page does not state the bounds.
- `CompanionDeviceManager.TrustPairingCallback` type remarks are withheld only
  when the exact official class link has an `int[]` request signature but visible
  scalar-`int` prose, and the managed type registration and signature also match.
  An exact prior importer-owned remarks block can be withdrawn to its placeholder;
  authored or changed documentation and corrected source remain eligible.
- `AuthenticationPolicyManager.createCrossDeviceAuthenticationRequest` omits only
  its exact stale trust-pairing paragraph when the official paragraph links an
  `int[]` request signature but visibly names a scalar `int`. The guard requires
  the exact managed owner, JNI descriptor, full source paragraph sequence,
  canonical URL and label. A strict prior importer-owned repair removes only that
  paragraph, retaining the valid source paragraphs, reference, attribution, and
  all other documentation channels.

The exact `MloLink.getChannel()` value channel is withheld when its complete
official range says `Value is 1 or greater`. The exported constructor initializes
the channel to zero and the getter returns that stored value unchanged
(`src/android/net/wifi/MloLink.java:129-141,185-188` in the official API 37.2
source archive, SHA-256
`9d637c3af6654a2f1b696b3d19c54bb77e38df2b0106116934703f314b3d4e84`).
The exclusion requires the exact managed type, assembly, property signature,
integer value type, JNI getter, native declaration, canonical Android source URL and label, and
complete defective value text. It reports `source_channel_ambiguous` without
inventing a replacement range. Safe sibling channels and future corrected
source remain eligible; existing documentation is not withdrawn or rewritten.
The native fragment in `mlo-channel-reference.html.b64` has SHA-256
`705820e68adc7e117272085c844b40952fe3a9299a2b08e6cd6f1889a987d4ad`,
from page SHA-256
`93a3d0408e5ed690d8634d9015d46b4fd3a4dc8fb57c0983a9a1acc485b2689b`.
Registered offline production tests cover the exclusion, attached-owner
metadata negatives, changed source and provenance, authored-content preservation,
bounded sibling writes, and byte-identical persisted repeats.

The exact `WindowInsetsAnimationController.getCurrentFraction()` value channel
is withheld when its complete official return equates progress 0/1 with
hidden/shown states. In the pinned API 37.2 implementation,
`InsetsAnimationControlImpl.finish(false)` supplies hidden insets with fraction 1,
and the applied fraction is stored independently of the insets.
The exclusion requires the exact managed interface/property, assembly,
signatures, JNI getter, canonical source URL/label, native declaration, and full
original return text. It affects only that value channel. Authored and prior
documentation is retained; safe sibling channels and corrected future source
remain eligible. No replacement progress contract is inferred.
The native fragment in `current-fraction-reference.html.b64` has SHA-256
`b33fd36224b7dc8b9a35acb670fcc9d85dd7714121bdae4de85b3081c7001567`,
from page SHA-256
`fd3b6aa53eccbbf5365f21ed6c56a91d22be741c6b46d700112fa36ad1b27205`.
Registered production tests cover the exclusion, meaningful attached binding
and source negatives, source-context changes, authored/mixed preservation,
bounded sibling writes, encoding/newline preservation, and persisted repeats.

The exact `ViewParent.getTextDirection()` value channel is withheld when its
complete official list omits the first-strong LTR and RTL modes. The pinned
API 37.2 `View.getTextDirection()` reads the resolved-direction bits, and
`resolveTextDirection()` explicitly supports both modes; `ViewGroup` inherits
that implementation while implementing `ViewParent`.
The guard requires the exact managed interface/property, assembly, signatures,
JNI getter, canonical source identity, native declaration, and full original
value text. It preserves authored and prior content and all other channels,
and does not infer a replacement enumeration. Corrected future source remains
eligible. The fragment in `view-parent-text-direction-reference.html.b64`
has SHA-256 `61c86689b01ac5f51b828a3d2280c0fc15a30f850ecfb0c43336bf2a04a60ee2`,
from page SHA-256
`ed32ac121eb51abb44b21bf89acaf1bca435dd7b76fb96010cac969d3f6dfa17`.
Registered bounded production tests cover exact exclusion, attached metadata
and source negatives, changed JNI, authored/mixed preservation, safe sibling
fills, corrected or removed source, and zero-write persisted repeats.
