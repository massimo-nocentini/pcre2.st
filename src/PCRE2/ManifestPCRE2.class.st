"
The package PCRE2: the regular expressions of PCRE2 10.49 for Pharo 12 to 15, matched by the `PCRE2Plugin` of the VM, with PCRE2's own syntax and API. Strings are matched where they are, without conversion: a ByteString (Latin-1) by PCRE2's 8-bit library, a WideString by its 32-bit library; offsets are character indices. A ByteArray of UTF-8 is matched as UTF-8 through `PCRE2Utf8`.

```
re := PCRE2 compile: '(?<y>\d{4})-(?<m>\d\d)-(?<d>\d\d)'.
(re firstMatchIn: 'due 2026-12-02') at: 'm'.
re copy: 'due 2026-12-02' substituting: '${d}/${m}/${y}'.
'a1b22' pcre2AllRangesOf: '\d+'.
```

The three answers are `'12'`, `'due 02/12/2026'` and `{ 2 to: 2. 4 to: 5 }`.

## Core

- `PCRE2`: the facade (`compile:`, `compile:options:`, `escape:`, `regexFor:`, availability, plugin information, statistics, settings);
- `PCRE2Regex`: a compiled pattern and its searches (`matches:`, `search:`, `firstMatchIn:`, `matchesIn:do:`, `matchingRangesIn:`, `matchCursorIn:`...), substitutions (`copy:substituting:`, `copy:replacingMatchesWith:`, `copy:translatingMatchesUsing:`) and splits (`split:`);
- `PCRE2Match`: one match, its groups and intervals;
- `PCRE2MatchCursor`: the matches of a search pulled as they are needed (`next`, `nextBatch`), in growing batches;
- `PCRE2Options`: the compile options of a pattern;
- `PCRE2MatchContext`: the limits of a search, its time slices and timeout;
- `PCRE2Utf8`: a ByteArray matched as UTF-8 (mode 1), and `PCRE2Utf8Index`, which turns its byte offsets into characters.

## Backends

- `PCRE2Primitives`: the twelve primitives of the plugin, its availability per session, the test hooks;
- `PCRE2Code`: one compiled code in the plugin, and `PCRE2CodeFinalizer`, which frees it when it is collected;
- `PCRE2ScanOperation`: one search or substitution, its calls of the plugin, their buffer, state and resumption;
- `PCRE2RegexCache`: the compiled patterns of the String conveniences;
- `PCRE2Failure`: the answer of a failed primitive.

## Errors

`PCRE2Error` and its subclasses: `PCRE2Unavailable`, `PCRE2CompileError`, `PCRE2MatchError` (`PCRE2LimitExceeded`, `PCRE2MatchTimeout`, `PCRE2UtfError`), `PCRE2SubstituteError`, `PCRE2SubjectError`, `PCRE2ArgumentError`, `PCRE2InternalError`.

## Extensions

- on String (and so Symbol) and Text, with the receiver as the subject: `pcre2Matches:`, `pcre2Search:`, `pcre2AllMatches:`, `pcre2AllRangesOf:`, `pcre2Matches:do:`, `pcre2Substitute:with:`, `pcre2Replace:with:`, `pcre2Split:`; with the receiver as the pattern: `pcre2Regex`, `pcre2RegexIgnoringCase`;
- `ByteArray>>pcre2Utf8`;
- `pcre2SubjectMode` (on ByteString, ByteSymbol, ByteArray, WideString, WideSymbol, Text, and ProtoObject, which signals `PCRE2SubjectError`) and `pcre2Failed`.

Every method this package adds to a class of Pharo begins with `pcre2`: nothing of Pharo is changed, and Pharo's own regular expressions are not used.
"
Class {
	#name : 'ManifestPCRE2',
	#superclass : 'PackageManifest',
	#category : 'PCRE2-Manifest',
	#package : 'PCRE2',
	#tag : 'Manifest'
}
