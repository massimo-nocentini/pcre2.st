"
I am a compiled regular expression: a pattern (a read-only copy of the one given, so that changing the caller's string changes nothing), its `PCRE2Options`, and its compiled codes in the `PCRE2Plugin`. `PCRE2 compile:` and `PCRE2 compile:options:` make me.

## Subjects and modes

A subject is matched where it is, by the library of its width, and offsets are character indices:

- ByteString, ByteSymbol, ByteArray (raw bytes): mode 0, PCRE2's 8-bit library, Latin-1;
- WideString, WideSymbol: mode 2, the 32-bit library, every 32-bit value a character (mode 3, UTF-32, with `PCRE2Options>>utf32:`; a subject with values that are not code points then falls back to mode 2);
- Text: its string.

I compile one code per mode and variant, lazily, the first time a subject needs it (`PCRE2 compile:` compiles the pattern's own mode at once, so that a syntax error shows). A pattern that mode 0 cannot hold (a character above 255, `\x{100}`) matches ByteStrings with its 32-bit code: the plugin widens the subject for the first call, and the search goes on with `asWideString`.

The variants are `#search` (the options as given), `#full` (anchored at both ends, for `matches:`) and `#anchored` (for `matchesPrefix:` and `matchAt:in:`): anchoring is compiled in, which keeps the JIT.

## Matching

Indices are 1-based and intervals inclusive.

- `matches:` (the whole subject), `matchesPrefix:`, `search:` (anywhere): Booleans;
- `firstMatchIn:`, `firstMatchIn:startingAt:`, `matchAt:in:` (anchored at an index): a `PCRE2Match` or nil;
- `matchesIn:` (an Array of `PCRE2Match`), `matchesIn:do:`, `matchesIn:collect:`, `matchingRangesIn:` (Intervals, no match objects), `countIn:`.

Each search is a `PCRE2ScanOperation` with its own buffer, so a block may use the same regex again. The limits are those of `matchContext` (by default `PCRE2 defaultMatchContext`); `PCRE2MatchContext strict` is for untrusted patterns or subjects.

## Information

`pattern`, `options`, `captureCount`, `captureNames` (group order, nil for an unnamed group), `namedGroups` (name -> group numbers), `jitStatus` (mode -> `#jit`, `#interpreter` or `#none`), `isWindowable` (whether a ByteString search is cut into windows between time slices: JIT code and a pattern without anchoring, `\G`, `(*COMMIT)`, `(*SKIP)`...).

Lazy compilation tolerates races: when two processes compile the same code, the first stored wins and the other is released at once. `release` frees every code now; I compile again when used.
"
Class {
	#name : 'PCRE2Regex',
	#superclass : 'Object',
	#instVars : [
		'pattern',
		'options',
		'matchContext',
		'codes',
		'captureCount',
		'captureNames'
	],
	#category : 'PCRE2-Core',
	#package : 'PCRE2',
	#tag : 'Core'
}

{ #category : 'instance creation' }
PCRE2Regex class >> pattern: aPattern options: aPCRE2Options [
	"A regex of aPattern (a String, a Symbol, a Text or a ByteArray), compiled for the mode of its own width; signals PCRE2Unavailable without the plugin, PCRE2CompileError for a bad pattern"

	^ self new
		  setPattern: aPattern options: aPCRE2Options;
		  compileOwnMode;
		  yourself
]

{ #category : 'information' }
PCRE2Regex >> captureCount [
	^ captureCount
]

{ #category : 'information' }
PCRE2Regex >> captureNames [
	"An Array of the names of the groups, in their order (nil for a group without a name)"

	^ captureNames
]

{ #category : 'private' }
PCRE2Regex >> codeAt: mode variant: variant [
	"The code compiled for mode and variant now: a PCRE2Code, #impossible, or nil"

	^ codes at: (self indexOf: mode variant: variant)
]

{ #category : 'private' }
PCRE2Regex >> codeFor: mode variant: variant [
	"A live PCRE2Code for mode and variant, compiled when there is none, or #impossible (mode 0 cannot hold the pattern)"

	| index slot fresh |
	index := self indexOf: mode variant: variant.
	slot := codes at: index.
	slot == #impossible ifTrue: [ ^ slot ].
	(slot notNil and: [ slot isLive ]) ifTrue: [ ^ slot ].
	fresh := self compile: mode variant: variant.
	(codes at: index) == slot ifFalse: [
		"another process stored a code first: keep it"
		fresh == #impossible ifFalse: [ fresh release ].
		^ self codeFor: mode variant: variant ].
	codes at: index put: fresh.
	slot ifNotNil: [ :stale | stale release ].
	^ fresh
]

{ #category : 'private' }
PCRE2Regex >> compile: mode variant: variant [
	"A new PCRE2Code of my pattern for mode and variant, or #impossible.  Over budget or a full table: collect garbage (finalization frees the codes no regex holds) and try once more"

	| word context info answer |
	PCRE2Primitives ensureAvailable.
	word := (options optionWordFor: mode) bitOr: (self variantBits: variant).
	context := options contextWordsFor: mode.
	info := WordArray new: 16.
	answer := PCRE2Primitives primCompile: pattern mode: mode options: word context: context info: info.
	(answer = 1 or: [ answer = 2 ]) ifTrue: [
		self collectGarbage.
		answer := PCRE2Primitives primCompile: pattern mode: mode options: word context: context info: info ].
	answer pcre2Failed ifTrue: [ ^ answer signal ].
	answer >= (1 bitShift: 56) ifTrue: [
		^ PCRE2Code
			  handle: answer
			  mode: mode
			  variant: variant
			  info: info ].
	answer = 1 ifTrue: [ ^ PCRE2Error new signal: 'the compiled budget of the PCRE2Plugin is used up (PCRE2 budgetCompiled:transient:)' ].
	answer = 2 ifTrue: [ ^ PCRE2Error new signal: 'the PCRE2Plugin holds as many compiled codes as it can' ].
	(mode = 0 and: [ answer = 3 or: [ answer = 134 ] ]) ifTrue: [ ^ #impossible ].
	^ PCRE2CompileError
		  signalCode: answer
		  pattern: pattern
		  position: (info at: 1) + 1
		  mode: mode
]

{ #category : 'private' }
PCRE2Regex >> compileOwnMode [
	"Compile the #search code of the mode of my pattern's width, and take the capture count and the names from it"

	| mode code |
	mode := self modeOfPattern.
	code := self codeFor: mode variant: #search.
	code == #impossible ifTrue: [ code := self codeFor: 2 variant: #search ].
	self takeNamesFrom: code
]

{ #category : 'private' }
PCRE2Regex >> collectGarbage [
	"Collect garbage and let the finalization process free the codes of the collected regexes"

	Smalltalk garbageCollect.
	(Delay forMilliseconds: 10) wait
]

{ #category : 'information' }
PCRE2Regex >> codes [
	"A copy of my codes, mode by mode and variant by variant (#search #full #anchored)"

	^ codes copy
]

{ #category : 'matching' }
PCRE2Regex >> countIn: aSubject [
	"The number of matches in aSubject"

	| count |
	count := 0.
	(self operationOn: aSubject variant: #search from: 1 max: nil)
		collect: [ :offsets | nil ]
		do: [ :each | count := count + 1 ].
	^ count
]

{ #category : 'matching' }
PCRE2Regex >> firstMatchIn: aSubject [
	"The first PCRE2Match in aSubject, or nil"

	^ self firstMatchIn: aSubject startingAt: 1
]

{ #category : 'matching' }
PCRE2Regex >> firstMatchIn: aSubject startingAt: anIndex [
	"The first PCRE2Match in aSubject from the character index anIndex (1 to its size plus 1), or nil"

	^ self first: #search in: aSubject at: anIndex
]

{ #category : 'private' }
PCRE2Regex >> first: variant in: aSubject at: anIndex [
	"The first PCRE2Match of the variant in aSubject from anIndex, or nil"

	| operation |
	operation := self operationOn: aSubject variant: variant from: anIndex max: 1.
	operation
		collect: [ :offsets | operation matchFor: offsets ]
		do: [ :each | ^ each ].
	^ nil
]

{ #category : 'private' }
PCRE2Regex >> indexOf: mode variant: variant [
	^ mode * 3 + (#( #search #full #anchored ) indexOf: variant)
]

{ #category : 'private' }
PCRE2Regex >> invalidate: aCode [
	"aCode answered #'not found' (the plugin freed it: primFreeAll, or another process released it): forget it, so that codeFor:variant: compiles again"

	| index |
	index := self indexOf: aCode mode variant: aCode variant.
	(codes at: index) == aCode ifTrue: [ codes at: index put: nil ].
	aCode release
]

{ #category : 'information' }
PCRE2Regex >> isWindowable [
	"Whether a search of a ByteString is cut into windows of start positions between time slices (JIT code, and a pattern that allows windows); without, a search is cut only between matches"

	| code |
	PCRE2Primitives ensureAvailable.
	code := self codeFor: 0 variant: #search.
	code == #impossible ifTrue: [ code := self codeFor: 2 variant: #search ].
	^ code isWindowable
]

{ #category : 'information' }
PCRE2Regex >> jitStatus [
	"A Dictionary of the modes compiled for #search to #jit, #interpreter or #none"

	| answer |
	answer := Dictionary new.
	0 to: 3 do: [ :mode |
		(self codeAt: mode variant: #search) ifNotNil: [ :code | code == #impossible ifFalse: [ answer at: mode put: code jitStatus ] ] ].
	^ answer
]

{ #category : 'context' }
PCRE2Regex >> matchContext [
	"The limits of my searches (nil: PCRE2 defaultMatchContext)"

	^ matchContext
]

{ #category : 'context' }
PCRE2Regex >> matchContext: aMatchContext [
	(aMatchContext isNil or: [ aMatchContext isKindOf: PCRE2MatchContext ]) ifFalse: [
		^ PCRE2ArgumentError signal: 'not a PCRE2MatchContext: ' , aMatchContext printString ].
	matchContext := aMatchContext
]

{ #category : 'matching' }
PCRE2Regex >> matchAt: anIndex in: aSubject [
	"The PCRE2Match that starts exactly at the character index anIndex of aSubject, or nil"

	^ self first: #anchored in: aSubject at: anIndex
]

{ #category : 'testing' }
PCRE2Regex >> matches: aSubject [
	"Whether I match the whole of aSubject"

	^ (self first: #full in: aSubject at: 1) notNil
]

{ #category : 'matching' }
PCRE2Regex >> matchesIn: aSubject [
	"An Array of every PCRE2Match in aSubject"

	^ Array streamContents: [ :stream | self matchesIn: aSubject do: [ :each | stream nextPut: each ] ]
]

{ #category : 'matching' }
PCRE2Regex >> matchesIn: aSubject collect: aBlock [
	"An Array of aBlock evaluated with every PCRE2Match in aSubject"

	^ Array streamContents: [ :stream | self matchesIn: aSubject do: [ :each | stream nextPut: (aBlock value: each) ] ]
]

{ #category : 'matching' }
PCRE2Regex >> matchesIn: aSubject do: aBlock [
	"Evaluate aBlock with every PCRE2Match in aSubject, in order.  The block may use me again"

	| operation |
	operation := self operationOn: aSubject variant: #search from: 1 max: nil.
	operation
		collect: [ :offsets | operation matchFor: offsets ]
		do: aBlock
]

{ #category : 'testing' }
PCRE2Regex >> matchesPrefix: aSubject [
	"Whether I match a beginning of aSubject"

	^ (self first: #anchored in: aSubject at: 1) notNil
]

{ #category : 'matching' }
PCRE2Regex >> matchingRangesIn: aSubject [
	"An Array of the Intervals of every match in aSubject (no match objects)"

	^ Array streamContents: [ :stream |
		  (self operationOn: aSubject variant: #search from: 1 max: nil)
			  collect: [ :offsets | (offsets at: 1) + 1 to: (offsets at: 2) ]
			  do: [ :each | stream nextPut: each ] ]
]

{ #category : 'private' }
PCRE2Regex >> modeOf: aSubject [
	"The mode aSubject is matched in: 0, 1 or 2 by its class, 3 for a WideString when options say utf32"

	| mode |
	mode := aSubject pcre2SubjectMode.
	^ (mode = 2 and: [ options utf32 ])
		  ifTrue: [ 3 ]
		  ifFalse: [ mode ]
]

{ #category : 'private' }
PCRE2Regex >> modeOfPattern [
	^ self modeOf: pattern
]

{ #category : 'information' }
PCRE2Regex >> namedGroups [
	"A Dictionary of each name to the Array of its group numbers (several with dupNames)"

	| answer |
	answer := Dictionary new.
	captureNames doWithIndex: [ :name :group |
		name ifNotNil: [ answer at: name put: (answer at: name ifAbsent: [ #(  ) ]) , { group } ] ].
	^ answer
]

{ #category : 'private' }
PCRE2Regex >> operationOn: aSubject variant: variant from: anIndex max: max [
	"A new PCRE2ScanOperation of the variant on aSubject from the character index anIndex; max matches per call (nil: up to 4096)"

	^ PCRE2ScanOperation
		  regex: self
		  subject: aSubject
		  variant: variant
		  start: anIndex
		  max: max
]

{ #category : 'information' }
PCRE2Regex >> options [
	^ options
]

{ #category : 'information' }
PCRE2Regex >> pattern [
	"A read-only copy of the pattern I was made with"

	^ pattern
]

{ #category : 'printing' }
PCRE2Regex >> printOn: aStream [
	super printOn: aStream.
	aStream
		nextPut: $(;
		print: pattern;
		nextPut: $)
]

{ #category : 'lifecycle' }
PCRE2Regex >> release [
	"Free every code of mine in the plugin now; I compile again when used"

	| old |
	old := codes.
	codes := Array new: 12.
	old do: [ :each | (each notNil and: [ each ~~ #impossible ]) ifTrue: [ each release ] ]
]

{ #category : 'testing' }
PCRE2Regex >> search: aSubject [
	"Whether I match anywhere in aSubject"

	^ (self firstMatchIn: aSubject) notNil
]

{ #category : 'initialization' }
PCRE2Regex >> setPattern: aPattern options: aPCRE2Options [
	| source |
	source := (aPattern isKindOf: Text)
		          ifTrue: [ aPattern string ]
		          ifFalse: [ aPattern ].
	(source isString or: [ source class == ByteArray ]) ifFalse: [
		^ PCRE2ArgumentError signal: 'a pattern is a String or a ByteArray, not ' , aPattern printString ].
	(aPCRE2Options isKindOf: PCRE2Options) ifFalse: [ ^ PCRE2ArgumentError signal: 'not PCRE2Options: ' , aPCRE2Options printString ].
	pattern := source copy beReadOnlyObject; yourself.
	options := aPCRE2Options copy beReadOnlyObject; yourself.
	codes := Array new: 12.
	captureCount := 0.
	captureNames := #(  )
]

{ #category : 'private' }
PCRE2Regex >> subjectUnits: aSubject [
	"What the plugin reads of aSubject: the string of a Text, else aSubject itself"

	^ (aSubject isKindOf: Text)
		  ifTrue: [ aSubject string ]
		  ifFalse: [ aSubject ]
]

{ #category : 'private' }
PCRE2Regex >> takeNamesFrom: aCode [
	"The capture count and the names of the groups, from PCRE2's name table of aCode"

	| count size unit bytes answer names |
	captureCount := aCode captureCount.
	names := Array new: captureCount.
	count := aCode nameCount.
	count > 0 ifTrue: [
		size := aCode nameEntrySize.
		unit := aCode width // 8.
		bytes := ByteArray new: count * size * unit.
		answer := PCRE2Primitives primNameTable: aCode handle into: bytes.
		answer pcre2Failed ifTrue: [ ^ answer signal ].
		0 to: count - 1 do: [ :i |
			| base group name |
			base := i * size * unit.
			unit = 1
				ifTrue: [
					| stop |
					group := (bytes at: base + 1) * 256 + (bytes at: base + 2).
					stop := base + 3.
					[ stop <= (base + size) and: [ (bytes at: stop) ~= 0 ] ] whileTrue: [ stop := stop + 1 ].
					name := (bytes copyFrom: base + 3 to: stop - 1) asString.
					aCode mode = 1 ifTrue: [ name := name asByteArray utf8Decoded ] ]
				ifFalse: [
					| littleEndian codePoints k |
					littleEndian := EndianDetector isLittleEndian.
					group := bytes unsignedLongAt: base + 1 bigEndian: littleEndian not.
					codePoints := OrderedCollection new.
					k := 1.
					[ k < size and: [ (bytes unsignedLongAt: base + (k * 4) + 1 bigEndian: littleEndian not) ~= 0 ] ] whileTrue: [
						codePoints add: (bytes unsignedLongAt: base + (k * 4) + 1 bigEndian: littleEndian not).
						k := k + 1 ].
					name := String withAll: (codePoints collect: [ :each | Character value: each ]) ].
			(group between: 1 and: captureCount) ifTrue: [ names at: group put: name ] ] ].
	captureNames := names
]

{ #category : 'private' }
PCRE2Regex >> variantBits: variant [
	"The compile options of a variant: #full ANCHORED and ENDANCHORED, #anchored ANCHORED"

	variant = #full ifTrue: [ ^ 16rA0000000 ].
	variant = #anchored ifTrue: [ ^ 16r80000000 ].
	^ 0
]
