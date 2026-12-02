"
The benchmarks of PCRE2 (not loaded by default: the group `Benchmarks` of `BaselineOfPCRE2`).

- `PCRE2Benchmark run` answers, and shows on the Transcript, a table of find-all times on 1 MB subjects (a ByteString, a WideString and UTF-8 bytes) for four patterns, with PCRE2's JIT, its interpreter and Pharo's own regular expressions (Rx), and the compile times; `PCRE2Benchmark runSize: n` with other sizes.
"
Class {
	#name : 'ManifestPCRE2Benchmarks',
	#superclass : 'PackageManifest',
	#category : 'PCRE2-Benchmarks-Manifest',
	#package : 'PCRE2-Benchmarks',
	#tag : 'Manifest'
}
