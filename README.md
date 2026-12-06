# pcre2.st

The regular expressions of [PCRE2](https://github.com/PCRE2Project/pcre2) 10.49 for Pharo 12 to 15, with PCRE2's own syntax and API: fast regexes, Latin-1 and UTF-32 matching without conversion.

The work is done by the PCRE2Plugin of the VM of [massimo-nocentini/pharo-vm](https://github.com/massimo-nocentini/pharo-vm) (`plugins/PCRE2Plugin`, whose `docs/PCRE2.md` is the contract): PCRE2 is built into it twice, as its 8-bit library for ByteStrings and as its 32-bit library for WideStrings, so that Pharo's strings are matched where they are, without conversion, and offsets are character indices. The JIT runs natively; the WebAssembly VM uses PCRE2's interpreter.

Pharo's own regular expressions (`RxMatcher`, `String>>matchesRegex:` and the like) are neither used nor changed: every method this repository adds to a class of Pharo begins with `pcre2`. Without the plugin everything that compiles or matches signals `PCRE2Unavailable`; there is no fallback.

This repository is the submodule `plugins/PCRE2Plugin/pcre2.st` of that VM.

## Requirements

- Pharo 12, 13, 14 or 15, 64-bit.
- A VM with the PCRE2Plugin (protocol 1).

## Loading

```smalltalk
Metacello new
	baseline: 'PCRE2';
	repository: 'github://massimo-nocentini/pcre2.st:master/src';
	load
```

Groups: `Core` (the package `PCRE2`), `Tests` (`PCRE2-Tests`), `Benchmarks` (`PCRE2-Benchmarks`, not loaded by default), `default` (`Core` and `Tests`). From a clone: `repository: 'tonel:///path/to/pcre2.st/src'`.

## A tour

```smalltalk
| re m |
re := PCRE2 compile: '(?<y>\d{4})-(?<m>\d\d)-(?<d>\d\d)'.
m := re firstMatchIn: 'due 2026-12-02, paid 2026-12-24'.
m string.               "'2026-12-02'"
m at: 1.                "'2026'"
m at: 'm'.              "'12'"
m interval.             "(5 to: 14)"
(re matchesIn: 'due 2026-12-02, paid 2026-12-24') collect: [ :each | each at: 'd' ].   "#('02' '24')"
re copy: 'due 2026-12-02' substituting: '${d}/${m}/${y}'.          "'due 02/12/2026'"
(PCRE2 compile: '\s*,\s*') split: 'a , b,c'.                         "#('a' 'b' 'c')"
(PCRE2 compile: 'caf\w' options: #(#caseless)) search: 'CAFÉ'.      "true: UCP makes É a word character"
(PCRE2 compile: '\p{Greek}+') firstMatchIn: 'abc αβγ' asWideString.  "a match with interval (5 to: 7)"
(PCRE2 compile: '[^λ]+') firstMatchIn: 'abc'.                        "'abc': the ByteString is widened"
(PCRE2 compile: '(\w+)') copy: 'hello world' substituting: '\u$1' options: #(#extended).  "'Hello World'"
PCRE2 escape: 'a.b*c(1)'.                                            "'a\.b\*c\(1\)'"
'a1b22' pcre2AllRangesOf: '\d+'.                                     "{ 2 to: 2. 4 to: 5 }"
((PCRE2 compile: '\p{Greek}+') firstMatchIn: (PCRE2Utf8 fromString: 'aλβc')) byteInterval.   "(2 to: 5)"
(PCRE2 compile: '(a+)+$') matchContext: PCRE2MatchContext strict; search: (String new: 40 withAll: $a), '!'.
   "signals PCRE2LimitExceeded (limitName #match)"
```

## Subjects and modes

A subject is matched in place by the library of its width; offsets are character indices, no subject is converted:

- ByteString, ByteSymbol and ByteArray (raw bytes): mode 0, the 8-bit library, Latin-1 (with UCP, `é` is a word character and `É` matches `é` caselessly);
- a pattern may be a ByteArray too: its bytes are Latin-1 for the subjects of modes 0 and 2, but UTF-8 for a `PCRE2Utf8` subject (mode 1), where `#[233]` is a cut character and a compile error; a String pattern is encoded to UTF-8 for mode 1 instead;
- group names that are not ASCII and `\N{U+hhhh}` work only in the UTF modes (1 and 3), and `PCRE2 compile:` compiles the pattern's own mode at once: mode 0 for a ByteString pattern, whatever `utf32:` says, so such a pattern signals `PCRE2CompileError` there. Use `\x{3BB}` (any mode) and ASCII names, or a WideString pattern with `utf32: true` (`PCRE2 compile: '\N{U+3BB}' asWideString options: (PCRE2Options new utf32: true; yourself)`), which compiles mode 3;
- WideString and WideSymbol: mode 2, the 32-bit library, every 32-bit value a character (valid code points get Unicode semantics through UCP; `PCRE2Options>>utf32: true` asks for mode 3, strict UTF-32, which falls back to mode 2 for a subject with values that are not code points);
- `PCRE2Utf8` (`aByteArray pcre2Utf8`, or `PCRE2Utf8 fromString: aString`): mode 1, the 8-bit library in UTF mode; its matches answer character intervals (`interval`, counted lazily, in linear time for a walk over all the matches and their groups; with `invalidUtf: #skip` a byte that does not start a valid sequence is one character, U+FFFD in `string`) and byte intervals (`byteInterval`), decoded strings (`string`, `at:`) and bytes (`byteString`); start indices are characters; it keeps a private read-only copy of the bytes (`bytes` answers a copy, its matches answer it as their `subject`), so that nothing can change them during a search and the plugin checks the UTF-8 once per search;
- Text: its string;
- a subclass of ByteString, WideString or ByteArray (or another String): a copy of its units in ByteString, WideString or ByteArray, of the same width (`PCRE2Primitives class>>units:`), since the plugin takes the five classes above exactly and nothing else; a pattern or a replacement of a subclass of ByteString or WideString too.

A regex compiles one code per mode, lazily, the first time a subject needs it; `PCRE2 compile:` compiles the pattern's own mode at once, so that a syntax error shows. A pattern that the 8-bit library cannot hold (a character above 255, `\x{100}`) still matches ByteStrings: its 32-bit code is used, the plugin widens the subject for the first call, and a long search goes on with one `asWideString` (the only conversion, and only in that case).

## Matching

Indices are 1-based and intervals inclusive.

- `matches:` (the whole subject), `matchesPrefix:`, `search:` (anywhere): Booleans;
- `firstMatchIn:`, `firstMatchIn:startingAt:`, `matchAt:in:` (anchored at an index): a `PCRE2Match` or nil;
- `matchesIn:` (an Array of `PCRE2Match`), `matchesIn:do:`, `matchesIn:collect:`, `matchingRangesIn:` (Intervals, no match objects), `countIn:`;
- `matchCursorIn:`, `matchCursorIn:from:` and `rangeCursorIn:`: a `PCRE2MatchCursor`, the same matches pulled as they are needed (`next`, `atEnd`, `do:`, `upToEnd`, `close`; `nextBatch`, the batch source protocol of lazy sequences), in batches that grow from 16 to 4096 matches a call, so that the first 1000 matches take 6 calls of the plugin;
- a `PCRE2Match` answers `string`, `at:` (a group number or name; nil when unset), `interval`, `intervalAt:`, `start`, `stop`, `isSet:`, `groups`, `namedGroups`, `isEmpty`;
- the regex answers `captureCount`, `captureNames`, `namedGroups`, `jitStatus`, `isWindowable`.

Each search has its own buffer, so a block may use the same regex again, from the same or another process.

## Substitution and splitting

- `copy:substituting:` replaces every match with PCRE2's expansion of a template: `$1`, `${2}`, `${name}`, `$$`, `$0`; with the option `#extended` also `\n`, `\t`, `\x{hh}`, case forcing `\U \L \u \l \E`, `${1:-default}` and `${1:+set:unset}`;
- `copy:substitutingFirst:`; `copy:substituting:options:` with `#extended`, `#unsetEmpty` (an unset group expands to nothing), `#unknownUnset`, `#literal`, `#first`;
- `copy:replacingMatchesWith:` (plain text, no `$`), `copy:translatingMatchesUsing:` (the value of a block for each `PCRE2Match`);
- `split:` (the pieces between the matches; empty pieces kept, groups ignored, an empty match splits too: `(PCRE2 compile: ',') split: 'a,,b,'` is `#('a' '' 'b' '')`) and `split:limit:`.

Substitution runs in the plugin (`pcre2_substitute` for each match), cut by time slices like a search; the answer is a String of the subject's kind (a replacement with characters above 255 on a ByteString selects the 32-bit code and gives a WideString; on a raw ByteArray it signals `PCRE2ArgumentError`), a ByteArray of UTF-8 for a `PCRE2Utf8`.

## Conveniences

On String (and so Symbol) and Text, the receiver being the subject: `pcre2Matches:`, `pcre2Search:`, `pcre2AllMatches:`, `pcre2AllRangesOf:`, `pcre2Matches:do:`, `pcre2Substitute:with:`, `pcre2Replace:with:`, `pcre2Split:`; the receiver being the pattern: `pcre2Regex`, `pcre2RegexIgnoringCase`. The patterns of the conveniences are compiled once and kept in `PCRE2RegexCache` (the last 64, shared between processes under a Mutex, emptied at a new session and by `PCRE2 releaseAll`); a `PCRE2Regex` can be given instead of a pattern. `PCRE2 escape: aString` is the pattern that matches `aString` literally (also with `#extended`).

## Options, limits and errors

- `PCRE2Options` (or an Array of its unary messages, `#(#caseless #multiline)`): the compile options of PCRE2 (`caseless multiline dotAll extended extendedMore ungreedy anchored literal dupNames noAutoCapture ...`), its extra options (`matchWord matchLine asciiDigits ...`), `ucp:` (true by default), `newline:` (`#anycrlf` by default: Pharo's text uses CR), `bsr:`, `utf32:`, `invalidUtf: #skip`, `jit:` (by default `PCRE2 useJit`, read when a code is compiled: `PCRE2 useJit: false` applies to the codes compiled afterwards, `PCRE2 releaseAll` makes every regex compile again). `literal` with `caseless` compiles `PCRE2 escape:` of the pattern, with UCP, since PCRE2 refuses UCP with LITERAL.
- `PCRE2MatchContext`: `matchLimit:`, `depthLimit:`, `heapLimit:`, `jitStackLimit:`, `timeSlice:` (milliseconds; with the JIT a call of the plugin ends at least that often; with the interpreter only after a match, and `timeout:` is checked only between calls, so a long stretch without a match is neither cut nor timed out), `timeout:` (a Duration of time spent in the plugin: the sum of the calls of one search, so that a slow block of `matchesIn:do:` or other processes never time out a fast search), `useJit:`. `PCRE2MatchContext strict` (match limit 100,000, heap 4 MiB, timeout 1 s) is for untrusted patterns or subjects: with the JIT a call of the plugin lasts about one time slice plus one start position at the match limit; with the interpreter (WebAssembly, `PHARO_PCRE2_NO_JIT=1`, no JIT code) a search is cut only between matches, so its bound is the match limit times the subject's length.
- Errors (`on: PCRE2Error`): `PCRE2Unavailable`, `PCRE2CompileError` (PCRE2's code, message and 1-based position), `PCRE2LimitExceeded` (`limitName`), `PCRE2MatchTimeout`, `PCRE2UtfError` (the position of the bad byte or character), `PCRE2SubstituteError` (the position in the template), `PCRE2SubjectError`, `PCRE2ArgumentError`, `PCRE2InternalError` (a bug of the plugin or of pcre2.st).

Compiled codes live in C memory: `release` frees a regex's codes at once, finalization frees them when the regex is collected, `PCRE2 releaseAll` frees all of them, and regexes compile again when used (also after an image restart).

## Callouts

The group `Callouts` (package `PCRE2-Callouts`; it needs the image's half of the VM's callback kit first, the group `Callbacks` of vm-plugins-primitives.st) lets a Smalltalk block answer PCRE2's callouts (`(?C1)`, `(?C"text")`, or one before every item with `PCRE2Options>>#autoCallout: true`):

```smalltalk
| hits regex |
hits := 0.
regex := (PCRE2 compile: '\w+(?C1)')
	matchContext: (PCRE2MatchContext new callout: [ :c | hits := hits + 1. #continue ]; yourself);
	yourself.
regex matchesIn: 'ab cd'.	"2 matches; hits = 2"
(PCRE2 compile: 'a(?C7)b') callouts.	"{a PCRE2CalloutInfo(7 at 6)}"
```

The block gets a `PCRE2Callout` (`number`, `string`, `position`, `startMatch`, `captures`, `mark`, `patternPosition`, `nextItemLength`, `isStartMatch`, `isBacktrack`) and answers `#continue` (or 0, or nil), `#fail` (or a positive Integer: the match fails at this point) or `#abort` (or a negative Integer: the search ends with that error, `PCRE2MatchError` -37). It runs in the searching process, between two calls of the plugin: its errors reach that process unchanged (the search ends), and it may search too, with the same regex. A search with callouts is not cut into JIT windows, and costs about 0.75 us per callout (native Cog VM, `\w+(?C1)` over 1 MB: 166,887 callouts in 180 ms against 53 ms without the block). Where the VM's kit has no backend (WebAssembly) `callout:` signals `CallbackKitUnavailable`. A block may compile regexes, release the searching one or free every code: the plugin frees a code only when the searches with callouts that run it end. The scan copies its subject out of object memory, and that copy counts against the transient budget (`PCRE2 budgetCompiled:transient:`). Quitting the image closes the searches with callouts still live (`PCRE2Callouts`).

## Tests

`PCRE2-Tests` has 20 test classes and 236 test runs (the tests that depend on the engine run once with the JIT and once with the interpreter). `PCRE2-Callouts-Tests` (group `CalloutsTests`): `PCRE2CalloutTest`, 19 tests, 36 runs (2 skip by design: `testUnavailable` where the kit has a backend), passing on Pharo 15 with pharo-vm's `pharo-12-cbkit` (11 tests passed on Pharo 12 to 15 before agy's review of workflow 5). In the VM's tree:

```sh
PCRE2_TESTDATA_DIR=<pcre2-10.49>/testdata sh plugins/PCRE2Plugin/tests/run-st-tests.sh <vm-dir> <image>
PCRE2_EXPECT_PLUGIN=no sh plugins/PCRE2Plugin/tests/run-st-tests.sh <vm-dir without the plugin> <image>
```

Results on 2026-12-05 (Linux x86_64, the native VM of pharo-vm's branch `pharo-12-phase2`, whose plugin takes the exact classes of every argument):

- Pharo 12, 13, 14 and 15 with the plugin and PCRE2's test data: 236 runs, 236 passed, in about 9 seconds (about 12 s with the load);
- with `PHARO_PCRE2_NO_JIT=1` and no test data: 148 passed, 88 skipped (the `#jit` runs, `PCRE2TestdataTest` and `PCRE2MatchCursorTest>>testTestdata`);
- without the plugin: 28 passed, 208 skipped ("PCRE2Plugin not available");
- `PCRE2TestdataTest` with PCRE2's own test data, in each engine: `testoutput1` (1379 blocks, 111 skipped for their modifiers or directives) 2474 subjects in mode 0 and 2474 in mode 2, no difference; `testoutput4` 1288 subjects of its UTF blocks in mode 3 (UTF-32) and 1288 in mode 1 (UTF-8), no difference, 1355 in mode 2 with 171 allowed differences (161 caseless matches above 127, which in a mode that is not UTF need UCP, the default of `PCRE2Options`, and then give pcre2test's answer; 7 group names that are not ASCII; 3 `\N{U+...}`), and the 77 subjects of its other blocks in mode 0, no difference;
- `PCRE2RxDifferentialTest`: 30 patterns on 100 random ASCII subjects, the same ranges as Pharo's Rx;
- `PCRE2MatchCursorTest`: the cursor, pulled by `next`, by `nextBatch`, by both in turn and by `do:`, answers what `matchesIn:` answers for the 20 patterns and 29 subjects of `PCRE2EngineEquivalenceTest` (ByteString, WideString and `PCRE2Utf8`), and, in each engine, for the subjects of PCRE2's test data: `testoutput1` 2474 in mode 0 and 2474 in mode 2, the UTF blocks of `testoutput4` 1288 in mode 1 and 1288 in mode 3; a mode 3 search over surrogates goes on in mode 2, at the first call and at a later one; only a call that fills its buffer doubles the next one; an error in any pull closes the cursor, before a handler of a PCRE2 error runs; a closed cursor holds neither the buffer nor the subject.

## Benchmarks

`PCRE2Benchmark run` (group `Benchmarks`) finds all the matches of four patterns in 1 MB subjects (a ByteString, a WideString with a Greek word now and then, and that text as UTF-8), with PCRE2's JIT, its interpreter and Pharo's Rx (milliseconds, best of 3; Rx once), and times the compiles. On 2026-12-02, Pharo 15, the native VM of `pharo-12-pcre2` (Linux x86_64, an Intel Xeon Gold 6238R at 2.2 GHz):

| subject | pattern | JIT | interpreter | Rx | matches |
|---|---|---:|---:|---:|---:|
| ByteString | `\d+` | 7.6 | 31.9 | 324.8 | 17566 |
| WideString | `\d+` | 8.0 | 31.5 | 319.2 | 17720 |
| UTF-8 | `\d+` | 11.5 | 36.8 | | 17720 |
| ByteString | `[A-Za-z]+@[a-z]+\.com` | 3.6 | 26.3 | 1606.6 | 5287 |
| WideString | `[A-Za-z]+@[a-z]+\.com` | 4.0 | 24.2 | 1494.9 | 5322 |
| UTF-8 | `[A-Za-z]+@[a-z]+\.com` | 5.9 | 29.1 | | 5322 |
| ByteString | 100 words | 39.1 | 185.3 | 17911.9 | 142133 |
| WideString | 100 words | 41.1 | 181.5 | 18086.8 | 143425 |
| UTF-8 | 100 words | 63.9 | 234.0 | | 143425 |
| ByteString | `pharo`, caseless | 3.3 | 4.6 | 533.8 | 14202 |
| WideString | `pharo`, caseless | 1.9 | 2.5 | 527.5 | 5294 |
| UTF-8 | `pharo`, caseless | 3.4 | 4.2 | | 5294 |

Compile times in microseconds (mean of 100; JIT, interpreter, Rx): `\d+` 13.2, 4.9, 4.1; the e-mail pattern 12.2, 5.5, 39.0; the 100 words 71.5, 23.8, 123.3; caseless `pharo` 11.0, 5.0, 3.9. The JIT pays for itself after a few hundred characters of subject.

## Licence

MIT (`LICENSE`). PCRE2 itself (BSD-3-Clause with the PCRE2 exception) and its JIT compiler sljit (BSD-2-Clause) are in the VM, not here.
