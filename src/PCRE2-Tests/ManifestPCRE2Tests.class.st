"
The tests of PCRE2. They run twice when the engine matters, with `#jit` and `#interpreter` (`PCRE2TestCase`).

Without the plugin (they always run):

- `PCRE2UnavailableTest` what PCRE2 does without the plugin (the test hooks `#pluginMissing` and `#protocol` of `PCRE2Primitives`);
- `PCRE2OptionsTest` the bits and words of `PCRE2Options` and `PCRE2MatchContext`;
- `PCRE2ErrorTest` the errors and `PCRE2Failure` (PCRE2's messages need the plugin);
- `PCRE2PackageTest` the packages themselves.

With the plugin (each test skips without it):

- `PCRE2PrimitiveContractTest` the twelve primitives: layouts, known answers, argument checks in their order;
- `PCRE2CompileTest` options, compile errors, names, the lazy codes per mode and variant;
- `PCRE2MatchTest` every kind of subject, groups, empty matches, the testing messages, many calls, re-entrancy;
- `PCRE2WidthTest` the 8-bit and the 32-bit libraries give the same answers; widening;
- `PCRE2UnicodeTest` UCP, caseless matching, properties, values that are not code points;
- `PCRE2LimitsTest` the match and heap limits, the timeout, time slices, other processes, concurrent searches, windows;
- `PCRE2LifecycleTest` release, finalization, sessions, releaseAll and stale handles, the compiled budget;
- `PCRE2EngineEquivalenceTest` the JIT and the interpreter, with and without time slices, give the same answers.
"
Class {
	#name : 'ManifestPCRE2Tests',
	#superclass : 'PackageManifest',
	#category : 'PCRE2-Tests-Manifest',
	#package : 'PCRE2-Tests',
	#tag : 'Manifest'
}
