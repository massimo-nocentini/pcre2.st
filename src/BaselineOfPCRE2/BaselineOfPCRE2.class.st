"
The baseline of PCRE2 (https://github.com/massimo-nocentini/pcre2.st): the regular expressions of PCRE2 10.49 (https://github.com/PCRE2Project/pcre2) for Pharo 12 to 15, with PCRE2's own API and syntax, matched in C by the `PCRE2Plugin` of the VM (`plugins/PCRE2Plugin` and `docs/PCRE2.md` of https://github.com/massimo-nocentini/pharo-vm).

## Groups

- `Core` (the package `PCRE2`: the facade, the options, the compiled regexes, their matches, the primitives and the errors);
- `Tests` (`PCRE2-Tests`);
- `Benchmarks` (`PCRE2-Benchmarks`: PCRE2's JIT and interpreter against Pharo's own regular expressions; not loaded by default);
- `default` loads `Core` and `Tests`.

## Dependencies

None: the packages need nothing but the stock images and, to compile or match, a VM with the `PCRE2Plugin`. Without the plugin they load, and everything that compiles or matches signals `PCRE2Unavailable`.
"
Class {
	#name : 'BaselineOfPCRE2',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfPCRE2',
	#package : 'BaselineOfPCRE2'
}

{ #category : 'baselines' }
BaselineOfPCRE2 >> baseline: spec [
	<baseline>
	spec for: #common do: [
		spec
			package: 'PCRE2';
			package: 'PCRE2-Tests' with: [ spec requires: #( 'PCRE2' ) ];
			package: 'PCRE2-Benchmarks' with: [ spec requires: #( 'PCRE2' ) ].
		spec
			group: 'Core' with: #( 'PCRE2' );
			group: 'Tests' with: #( 'PCRE2-Tests' );
			group: 'Benchmarks' with: #( 'PCRE2-Benchmarks' );
			group: 'default' with: #( 'Core' 'Tests' ) ]
]
