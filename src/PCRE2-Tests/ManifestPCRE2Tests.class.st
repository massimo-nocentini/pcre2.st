"
The tests of PCRE2. They run twice when the engine matters, with `#jit` and `#interpreter` (`PCRE2TestCase`).

Without the plugin (they always run):

- `PCRE2UnavailableTest` what PCRE2 does without the plugin (the test hooks `#pluginMissing` and `#protocol` of `PCRE2Primitives`);
- `PCRE2OptionsTest` the bits and words of `PCRE2Options` and `PCRE2MatchContext`;
- `PCRE2ErrorTest` the errors and `PCRE2Failure` (PCRE2's messages need the plugin);
- `PCRE2PackageTest` the packages themselves.

With the plugin (each test skips without it):

- `PCRE2PrimitiveContractTest` the twelve primitives: layouts, known answers, argument checks in their order.
"
Class {
	#name : 'ManifestPCRE2Tests',
	#superclass : 'PackageManifest',
	#category : 'PCRE2-Tests-Manifest',
	#package : 'PCRE2-Tests',
	#tag : 'Manifest'
}
