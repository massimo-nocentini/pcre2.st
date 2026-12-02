"
I am the facade of PCRE2, on my class side: the regular expressions of PCRE2 10.49, matched by the `PCRE2Plugin` of the VM, with PCRE2's own syntax (Perl-compatible) and API.

- `compile:` and `compile:options:` (a `PCRE2Regex`; the options are `PCRE2Options` or an Array of their unary messages, `#( #caseless #multiline )`);
- `isAvailable`, `pluginInfo` (a Dictionary, or nil without the plugin), `version` (`'10.49'`), `jitAvailable`;
- `statistics` (the counters of the plugin, a Dictionary), `releaseAll` (frees every compiled code; regexes compile again when used), `budgetCompiled:transient:` (the memory the plugin may hold for compiled codes and use per call);
- `defaultMatchContext` and `defaultMatchContext:` (the limits of every regex that has none of its own), `useJit` and `useJit:` (whether `PCRE2Options` ask for JIT code by default).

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
	"A PCRE2Regex of aPattern (a String, a Symbol, a Text, or a ByteArray of Latin-1 bytes) with PCRE2Options default"

	^ self compile: aPattern options: PCRE2Options default
]

{ #category : 'compiling' }
PCRE2 class >> compile: aPattern options: optionsOrArray [
	"A PCRE2Regex of aPattern with optionsOrArray, PCRE2Options or an Array of their unary messages (#( #caseless #multiline )).  The mode of the pattern's own width is compiled at once (signals PCRE2CompileError); without the plugin, signals PCRE2Unavailable"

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

{ #category : 'plugin' }
PCRE2 class >> releaseAll [
	"Free every compiled code of the plugin: the regexes compile again when they are used.  Answer the number of codes freed (0 without the plugin)"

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
