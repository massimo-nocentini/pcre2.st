# pcre2.st

The regular expressions of [PCRE2](https://github.com/PCRE2Project/pcre2) 10.49 for Pharo 12 to 15, with PCRE2's own syntax and API.

The work is done by the PCRE2Plugin of the VM of [massimo-nocentini/pharo-vm](https://github.com/massimo-nocentini/pharo-vm) (`plugins/PCRE2Plugin`, whose `docs/PCRE2.md` is the contract): PCRE2 is built into it twice, as its 8-bit library for ByteStrings and as its 32-bit library for WideStrings, so that Pharo's strings are matched where they are, without conversion, and offsets are character indices. The JIT runs natively; the WebAssembly VM uses PCRE2's interpreter.

Pharo's own regular expressions (`RxMatcher`, `String>>matchesRegex:` and the like) are neither used nor changed: every method this repository adds to a class of Pharo begins with `pcre2`. Without the plugin everything that compiles or matches signals `PCRE2Unavailable`; there is no fallback.

This repository is the submodule `plugins/PCRE2Plugin/pcre2.st` of that VM.

## Requirements

- Pharo 12, 13, 14 or 15, 64-bit.
- A VM with the PCRE2Plugin.

## Loading

    Metacello new
    	baseline: 'PCRE2';
    	repository: 'github://massimo-nocentini/pcre2.st:master/src';
    	load

Groups: `Core` (the package `PCRE2`), `Tests` (`PCRE2-Tests`), `default` (both).

## Status

Work in progress: the primitives, options, match contexts and errors are in place; compiled regexes, matches, substitution, splitting and the conveniences follow.

## Licence

MIT (`LICENSE`). PCRE2 itself (BSD-3-Clause with the PCRE2 exception) and its JIT compiler sljit (BSD-2-Clause) are in the VM, not here.
