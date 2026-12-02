"
The package PCRE2: the regular expressions of PCRE2 10.49 for Pharo 12 to 15, matched by the `PCRE2Plugin` of the VM, with PCRE2's own syntax and API. Strings are matched where they are, without conversion: a ByteString (Latin-1) by PCRE2's 8-bit library, a WideString by its 32-bit library; offsets are character indices.

## Core

- `PCRE2`: the facade (availability, plugin information, statistics, settings);
- `PCRE2Options`: the compile options of a pattern;
- `PCRE2MatchContext`: the limits of a search, its time slices and timeout.

## Backends

- `PCRE2Primitives`: the twelve primitives of the plugin, its availability per session, the test hooks;
- `PCRE2Failure`: the answer of a failed primitive.

## Errors

`PCRE2Error` and its subclasses: `PCRE2Unavailable`, `PCRE2CompileError`, `PCRE2MatchError` (`PCRE2LimitExceeded`, `PCRE2MatchTimeout`, `PCRE2UtfError`), `PCRE2SubstituteError`, `PCRE2SubjectError`, `PCRE2ArgumentError`, `PCRE2InternalError`.

## Extensions

Every method this package adds to a class of Pharo begins with `pcre2`: nothing of Pharo is changed, and Pharo's own regular expressions are not used.
"
Class {
	#name : 'ManifestPCRE2',
	#superclass : 'PackageManifest',
	#category : 'PCRE2-Manifest',
	#package : 'PCRE2',
	#tag : 'Manifest'
}
