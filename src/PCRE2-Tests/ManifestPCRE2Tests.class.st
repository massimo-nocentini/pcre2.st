"
The tests of PCRE2. They run twice when the engine matters, with `#jit` and `#interpreter` (`PCRE2TestCase`).

Without the plugin (they always run):

- `PCRE2UnavailableTest` what PCRE2 does without the plugin (the test hooks `#pluginMissing` and `#protocol` of `PCRE2Primitives`);
- `PCRE2OptionsTest` the bits and words of `PCRE2Options` and `PCRE2MatchContext`;
- `PCRE2ErrorTest` the errors and `PCRE2Failure` (PCRE2's messages need the plugin);
- `PCRE2PackageTest` the packages themselves;
- `PCRE2EscapeTest` the rules of `PCRE2 escape:` (matching the escapes needs the plugin).

With the plugin (each test skips without it):

- `PCRE2PrimitiveContractTest` the twelve primitives: layouts, known answers, argument checks in their order;
- `PCRE2CompileTest` options, compile errors, names, the lazy codes per mode and variant;
- `PCRE2MatchTest` every kind of subject, groups, empty matches, the testing messages, many calls, re-entrancy;
- `PCRE2WidthTest` the 8-bit and the 32-bit libraries give the same answers; widening;
- `PCRE2UnicodeTest` UCP, caseless matching, properties, values that are not code points;
- `PCRE2Utf8Test` UTF-8 subjects: byte and character intervals, invalid UTF-8, a linear walk;
- `PCRE2SubstituteTest` substitution and translation: PCRE2's replacement syntax, errors, growth, many calls, every kind of subject;
- `PCRE2SplitTest` splitting;
- `PCRE2MatchCursorTest` `PCRE2MatchCursor`, the pull form of a search: the answers of `matchesIn:` by every pull, growing batches, time slices, errors after matches, errors in any pull close it, mode 3 falling back to mode 2, a new session in the middle;
- `PCRE2ConvenienceTest` the String conveniences and `PCRE2RegexCache`;
- `PCRE2LimitsTest` the match and heap limits, the timeout, time slices, other processes, concurrent searches, windows;
- `PCRE2LifecycleTest` release, finalization, sessions, releaseAll and stale handles, the compiled budget;
- `PCRE2EngineEquivalenceTest` the JIT and the interpreter, with and without time slices, give the same answers;
- `PCRE2RxDifferentialTest` PCRE2 and Pharo's own regular expressions find the same matches (read only);
- `PCRE2TestdataTest` PCRE2's own test data (`testoutput1` and `testoutput4`, from the directory of `PCRE2_TESTDATA_DIR`; skipped when it is not set).
"
Class {
	#name : 'ManifestPCRE2Tests',
	#superclass : 'PackageManifest',
	#category : 'PCRE2-Tests-Manifest',
	#package : 'PCRE2-Tests',
	#tag : 'Manifest'
}
