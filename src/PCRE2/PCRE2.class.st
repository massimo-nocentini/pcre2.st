"
I am the facade of PCRE2, on my class side: the regular expressions of PCRE2 10.49, matched by the `PCRE2Plugin` of the VM, with PCRE2's own syntax (Perl-compatible) and API.

- `compile:` and `compile:options:` (a `PCRE2Regex`; the options are `PCRE2Options` or an Array of their unary messages, `#( #caseless #multiline )`);
- `escape:` (the pattern that matches a String literally, also with `extended`; it needs no plugin);
- `regexFor:` (the regex of the String conveniences for a pattern: compiled once and kept in `PCRE2RegexCache`);
- `isAvailable`, `pluginInfo` (a Dictionary, or nil without the plugin), `version` (`'10.49'`), `jitAvailable`;
- `statistics` (the counters of the plugin, a Dictionary), `releaseAll` (frees every compiled code; regexes compile again when used), `budgetCompiled:transient:` (the memory the plugin may hold for compiled codes and use per call);
- `defaultMatchContext` and `defaultMatchContext:` (the limits of every regex that has none of its own), `useJit` and `useJit:` (whether `PCRE2Options` ask for JIT code by default: read when a code is compiled, so it changes no code compiled before; `releaseAll` makes every regex compile again).

Without the plugin `isAvailable` is false and everything that compiles or matches signals `PCRE2Unavailable`; `PCRE2Options` and `PCRE2MatchContext` work. Pharo's own regular expressions (`RxMatcher`, `String>>matchesRegex:` and the like) are neither used nor changed.
"
Class {
	#name : 'PCRE2',
	#superclass : 'Object',
	#classVars : [
		'DefaultMatchContext',
		'UseJit'
	],
	#category : 'PCRE2-Core',
	#package : 'PCRE2',
	#tag : 'Core'
}

{ #category : 'plugin' }
PCRE2 class >> budgetCompiled: compiledBytes transient: transientBytes [
	"Set the memory the plugin may hold for its compiled codes and use in one call (bytes; 0: the default; the plugin clamps them to its caps)"

	| answer |
	PCRE2Primitives ensureAvailable.
	{ compiledBytes. transientBytes } do: [ :each |
		(each isInteger and: [ each between: 0 and: SmallInteger maxVal ]) ifFalse: [
			^ PCRE2ArgumentError signal: 'a budget is an Integer of bytes, not ' , each printString ] ].
	answer := PCRE2Primitives primSetBudgetsCompiled: compiledBytes transient: transientBytes.
	answer pcre2Failed ifTrue: [ ^ answer signal ]
]

{ #category : 'settings' }
PCRE2 class >> defaultMatchContext [
	"The limits of every regex that has no match context of its own"

	^ DefaultMatchContext ifNil: [ DefaultMatchContext := PCRE2MatchContext default ]
]

{ #category : 'settings' }
PCRE2 class >> defaultMatchContext: aMatchContext [
	"Set the limits of every regex that has no match context of its own (nil: the plugin's defaults)"

	(aMatchContext isNil or: [ aMatchContext isKindOf: PCRE2MatchContext ]) ifFalse: [
		^ PCRE2ArgumentError signal: 'not a PCRE2MatchContext: ' , aMatchContext printString ].
	DefaultMatchContext := aMatchContext
]

{ #category : 'compiling' }
PCRE2 class >> compile: aPattern [
	"A PCRE2Regex of aPattern (a String, a Symbol, a Text, or a ByteArray: Latin-1 bytes for the subjects of modes 0 and 2, UTF-8 for a PCRE2Utf8 subject, mode 1) with PCRE2Options default"

	^ self compile: aPattern options: PCRE2Options default
]

{ #category : 'compiling' }
PCRE2 class >> compile: aPattern options: optionsOrArray [
	"A PCRE2Regex of aPattern with optionsOrArray, PCRE2Options or an Array of their unary messages (#( #caseless #multiline )).  The mode of the pattern's own width is compiled at once (signals PCRE2CompileError): mode 0 for a ByteString, whatever utf32: says, so \N{U+hhhh} and group names that are not ASCII need a WideString pattern with utf32: true (mode 3); without the plugin, signals PCRE2Unavailable"

	| options |
	options := optionsOrArray isArray
		           ifTrue: [ PCRE2Options fromArray: optionsOrArray ]
		           ifFalse: [ optionsOrArray ].
	PCRE2Primitives ensureAvailable.
	^ PCRE2Regex pattern: aPattern options: options
]

{ #category : 'plugin' }
PCRE2 class >> isAvailable [
	"Whether the VM has a PCRE2Plugin of the protocol of PCRE2Primitives"

	^ PCRE2Primitives isAvailable
]

{ #category : 'plugin' }
PCRE2 class >> jitAvailable [
	"Whether the JIT of the plugin works (false without the plugin, on WebAssembly, and with PHARO_PCRE2_NO_JIT)"

	^ PCRE2Primitives jitState = 0
]

{ #category : 'plugin' }
PCRE2 class >> pluginInfo [
	"primitiveInfo as a Dictionary, or nil without the plugin"

	^ PCRE2Primitives pluginInfo ifNotNil: [ :info |
		  | answer defaults |
		  answer := Dictionary new.
		  #( #protocol #pluginVersion #version #platform #jitState #jitTarget #unicodeVersion #linkSize ) withIndexDo: [ :each :i |
			  answer at: each put: (info at: i) ].
		  defaults := Dictionary new.
		  #( #matchLimit #depthLimit #heapLimit #timeSlice #jitStackLimit #maxPatternLength ) withIndexDo: [ :each :i |
			  defaults at: each put: (info at: i + 8) ].
		  answer at: #defaults put: defaults.
		  #( #compiledBudget #transientBudget #maxHandles #parensCap #compileStackGuard ) withIndexDo: [ :each :i |
			  answer at: each put: (info at: i + 14) ].
		  answer ]
]

{ #category : 'compiling' }
PCRE2 class >> escape: aString [
	"The pattern that matches aString literally: a backslash before every ASCII character that is not a letter, a digit or _ (space and # too, for extended), \x{0} for NUL, and \x{...} for the five characters PCRE2 skips in extended patterns (U+0085, U+200E, U+200F, U+2028, U+2029); any other character is kept.  Works without the plugin"

	| source |
	source := (aString isKindOf: Text)
		          ifTrue: [ aString string ]
		          ifFalse: [ aString ].
	source isString ifFalse: [ ^ PCRE2ArgumentError signal: 'not a String: ' , aString printString ].
	^ String new: source size * 2 streamContents: [ :stream |
		  source do: [ :each |
			  | value |
			  value := each asInteger.
			  value = 0
				  ifTrue: [ stream nextPutAll: '\x{0}' ]
				  ifFalse: [
					  value < 128
						  ifTrue: [
							  ((value between: 48 and: 57) or: [ (value between: 65 and: 90) or: [ (value between: 97 and: 122) or: [ value = 95 ] ] ])
								  ifFalse: [ stream nextPut: $\ ].
							  stream nextPut: each ]
						  ifFalse: [
							  (#( 16r85 16r200E 16r200F 16r2028 16r2029 ) includes: value)
								  ifTrue: [
									  stream
										  nextPutAll: '\x{';
										  nextPutAll: (value printStringBase: 16) asLowercase;
										  nextPut: $} ]
								  ifFalse: [ stream nextPut: each ] ] ] ] ]
]

{ #category : 'compiling' }
PCRE2 class >> regexFor: aPattern [
	"The regex of the String conveniences for aPattern: aPattern itself when it is a PCRE2Regex, else the one PCRE2RegexCache keeps for it with the default options"

	(aPattern isKindOf: PCRE2Regex) ifTrue: [ ^ aPattern ].
	^ PCRE2RegexCache default regexFor: aPattern options: PCRE2Options default
]

{ #category : 'plugin' }
PCRE2 class >> releaseAll [
	"Free every compiled code of the plugin and empty PCRE2RegexCache: the regexes compile again when they are used.  Answer the number of codes freed (0 without the plugin)"

	PCRE2RegexCache default empty.
	^ PCRE2Primitives freeAll
]

{ #category : 'settings' }
PCRE2 class >> resetSettings [
	"The default match context and JIT setting of a new image"

	DefaultMatchContext := nil.
	UseJit := nil
]

{ #category : 'plugin' }
PCRE2 class >> statistics [
	"The counters of the plugin now (PCRE2Primitives statisticsKeys), as a Dictionary, or nil without the plugin"

	| answer statistics |
	PCRE2Primitives isAvailable ifFalse: [ ^ nil ].
	answer := PCRE2Primitives primStatistics.
	answer pcre2Failed ifTrue: [ ^ answer signal ].
	statistics := Dictionary new.
	PCRE2Primitives statisticsKeys withIndexDo: [ :each :i | statistics at: each put: (answer at: i) ].
	^ statistics
]

{ #category : 'settings' }
PCRE2 class >> useJit [
	"Whether PCRE2Options ask for JIT code by default (true unless set)"

	^ UseJit ~~ false
]

{ #category : 'settings' }
PCRE2 class >> useJit: aBoolean [
	(#( true false ) includes: aBoolean) ifFalse: [ ^ PCRE2ArgumentError signal: 'useJit is a Boolean' ].
	UseJit := aBoolean
]

{ #category : 'plugin' }
PCRE2 class >> version [
	"PCRE2's version in the plugin, '10.49'"

	PCRE2Primitives ensureAvailable.
	^ PCRE2Primitives pluginInfo at: 3
]
