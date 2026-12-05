"
I am a compiled regular expression: a pattern (a read-only copy of the one given, so that changing the caller's string changes nothing), its `PCRE2Options`, and its compiled codes in the `PCRE2Plugin`. `PCRE2 compile:` and `PCRE2 compile:options:` make me.

## Subjects and modes

A subject is matched where it is, by the library of its width, and offsets are character indices:

- ByteString, ByteSymbol, ByteArray (raw bytes): mode 0, PCRE2's 8-bit library, Latin-1 (a ByteArray pattern is Latin-1 there and in mode 2, but UTF-8 for a `PCRE2Utf8` subject, mode 1);
- WideString, WideSymbol: mode 2, the 32-bit library, every 32-bit value a character (mode 3, UTF-32, with `PCRE2Options>>utf32:`; a subject with values that are not code points then falls back to mode 2);
- Text: its string;
- a subclass of `ByteString`, `WideString` or `ByteArray`, or another String: a copy of its units in `ByteString`, `WideString` or `ByteArray` (`PCRE2Primitives class>>units:`; the plugin takes these classes and the two Symbol classes only), matched in the mode of its width. The same holds for a pattern and a replacement of a subclass of `ByteString` or `WideString` (a pattern or a replacement of bytes is a `ByteArray` exactly).

I compile one code per mode and variant, lazily, the first time a subject needs it (`PCRE2 compile:` compiles the pattern's own mode at once, so that a syntax error shows). A pattern that mode 0 cannot hold (a character above 255, `\x{100}`) matches ByteStrings with its 32-bit code: the plugin widens the subject for the first call, and the search goes on with `asWideString`.

The variants are `#search` (the options as given), `#full` (anchored at both ends, for `matches:`) and `#anchored` (for `matchesPrefix:` and `matchAt:in:`): anchoring is compiled in, which keeps the JIT.

## Matching

Indices are 1-based and intervals inclusive.

- `matches:` (the whole subject), `matchesPrefix:`, `search:` (anywhere): Booleans;
- `firstMatchIn:`, `firstMatchIn:startingAt:`, `matchAt:in:` (anchored at an index): a `PCRE2Match` or nil;
- `matchesIn:` (an Array of `PCRE2Match`), `matchesIn:do:`, `matchesIn:collect:`, `matchingRangesIn:` (Intervals, no match objects), `countIn:`;
- `matchCursorIn:`, `matchCursorIn:from:` and `rangeCursorIn:`: a `PCRE2MatchCursor`, which finds the same matches as they are asked for (`next`, `nextBatch`, `do:`), in batches that grow from 16 to 4096 matches a call.

A `PCRE2Utf8` (a ByteArray of UTF-8, `aByteArray pcre2Utf8`) is matched in mode 1, PCRE2's 8-bit library in UTF mode: its matches answer character intervals and decoded strings, and byte intervals too.

## Rewriting and splitting

- `copy:substituting:` replaces every match with PCRE2's expansion of a template: `$1`, `${2}`, `${name}`, `$$`, `$0` or `$&` (the match), and with the option `#extended` also `\n`, `\t`, `\x{hh}`, case forcing (`\U`, `\L`, `\u`, `\l`, `\E`), `${1:-default}` and `${1:+set:unset}`;
- `copy:substitutingFirst:` the first match only; `copy:substituting:options:` with an Array of `#extended`, `#unsetEmpty` (an unset group expands to nothing instead of an error), `#unknownUnset` (an unknown group too), `#literal` (the template is plain text), `#first` (only the first match);
- `copy:replacingMatchesWith:` plain text, no `$`;
- `copy:translatingMatchesUsing:` the value of a block with each `PCRE2Match` (done in Smalltalk);
- `split:` the pieces between the matches (empty pieces kept, groups ignored, an empty match splits too), `split:limit:` at most that many pieces, the last one the rest.

Substitution runs in the plugin, cut by the time slices like a search; the answer is a String of the subject's kind (a ByteArray of UTF-8 for a `PCRE2Utf8`).

Each search is a `PCRE2ScanOperation` with its own buffer, so a block may use the same regex again. The limits are those of `matchContext` (by default `PCRE2 defaultMatchContext`); `PCRE2MatchContext strict` is for untrusted patterns or subjects.

## Information

`pattern`, `options`, `captureCount`, `captureNames` (group order, nil for an unnamed group), `namedGroups` (name -> group numbers), `jitStatus` (mode -> `#jit`, `#interpreter` or `#none`), `isWindowable` (whether a ByteString search is cut into windows between time slices: JIT code, a pattern without anchoring, `\G`, `(*COMMIT)`, `(*SKIP)`..., and a match context that uses the JIT with time slices).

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

{ #category : 'accessing' }
PCRE2Regex class >> substituteOptions [
	"The substitution options of copy:substituting:options: and their bits"

	^ Dictionary new
		  at: #extended put: 16r200;
		  at: #unsetEmpty put: 16r400;
		  at: #unknownUnset put: 16r800;
		  at: #literal put: 16r8000;
		  yourself
]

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

	| escaped source word context info answer |
	PCRE2Primitives ensureAvailable.
	"a literal caseless String pattern with ucp: its escape, with UCP (PCRE2Options>>escapesLiteral)"
	escaped := options escapesLiteral and: [ pattern isString ].
	source := escaped
		          ifTrue: [ PCRE2 escape: pattern ]
		          ifFalse: [ pattern ].
	word := (options optionWordFor: mode escaped: escaped) bitOr: (self variantBits: variant).
	context := options contextWordsFor: mode.
	info := WordArray new: 16.
	answer := PCRE2Primitives primCompile: source mode: mode options: word context: context info: info.
	(answer = 1 or: [ answer = 2 ]) ifTrue: [
		self collectGarbage.
		answer := PCRE2Primitives primCompile: source mode: mode options: word context: context info: info ].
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

{ #category : 'rewriting' }
PCRE2Regex >> copy: aSubject replacingMatchesWith: aString [
	"A copy of aSubject with every match replaced by aString, as it is (no $ expansion)"

	^ self copy: aSubject substituting: aString options: #( #literal )
]

{ #category : 'rewriting' }
PCRE2Regex >> copy: aSubject substituting: aTemplate [
	"A copy of aSubject with every match replaced by PCRE2's expansion of aTemplate ($1, ${name}, $$...)"

	^ self copy: aSubject substituting: aTemplate options: #(  )
]

{ #category : 'rewriting' }
PCRE2Regex >> copy: aSubject substituting: aTemplate options: anArray [
	"A copy of aSubject with the matches replaced by PCRE2's expansion of aTemplate; anArray holds #extended, #unsetEmpty, #unknownUnset, #literal (substitution options of PCRE2) and #first (only the first match)"

	| bits |
	bits := 16r100.
	anArray do: [ :each |
		each = #first
			ifTrue: [ bits := bits bitClear: 16r100 ]
			ifFalse: [
				bits := bits bitOr: (self class substituteOptions at: each ifAbsent: [
						         ^ PCRE2ArgumentError signal: 'no substitution option ' , each printString ]) ] ].
	^ (self operationOn: aSubject variant: #search from: 1 max: 1) substitute: aTemplate options: bits
]

{ #category : 'rewriting' }
PCRE2Regex >> copy: aSubject substitutingFirst: aTemplate [
	"A copy of aSubject with the first match replaced by PCRE2's expansion of aTemplate"

	^ self copy: aSubject substituting: aTemplate options: #( #first )
]

{ #category : 'rewriting' }
PCRE2Regex >> copy: aSubject translatingMatchesUsing: aBlock [
	"A copy of aSubject with every match replaced by the value of aBlock with its PCRE2Match (a String; bytes for a ByteArray subject).  Every match is found before aBlock runs"

	| matches units utf8 last |
	matches := self matchesIn: aSubject.
	units := self subjectUnits: aSubject.
	utf8 := aSubject class == PCRE2Utf8.
	last := 0.
	^ (units isString
		   ifTrue: [ String ]
		   ifFalse: [ ByteArray ]) new: units size streamContents: [ :stream |
		  matches do: [ :each |
			  stream nextPutAll: (units copyFrom: last + 1 to: (each offsets at: 1)).
			  stream nextPutAll: (self translation: (aBlock value: each) into: units utf8: utf8).
			  last := each offsets at: 2 ].
		  stream nextPutAll: (units copyFrom: last + 1 to: units size) ]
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
	"Whether a search of a ByteString is cut into windows of start positions between time slices: JIT code, a pattern that allows windows, and a match context (mine, or PCRE2 defaultMatchContext) that runs the JIT (usesJit) with time slices (timeSlice not 0); without, a search is cut only between matches"

	| code context |
	PCRE2Primitives ensureAvailable.
	context := matchContext ifNil: [ PCRE2 defaultMatchContext ].
	(context usesJit and: [ context timeSlice ~= 0 ]) ifFalse: [ ^ false ].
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

{ #category : 'matching' }
PCRE2Regex >> matchCursorIn: aSubject [
	"A PCRE2MatchCursor over the PCRE2Matches in aSubject: they are found as they are asked for (next, nextBatch, do:), in batches that grow from 16 to 4096"

	^ self matchCursorIn: aSubject from: 1
]

{ #category : 'matching' }
PCRE2Regex >> matchCursorIn: aSubject from: anIndex [
	"A PCRE2MatchCursor over the PCRE2Matches in aSubject from the character index anIndex (1 to its size plus 1)"

	| operation |
	operation := self operationOn: aSubject variant: #search from: anIndex max: nil.
	^ PCRE2MatchCursor on: operation converting: [ :offsets | operation matchFor: offsets ]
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

	| operation |
	operation := self operationOn: aSubject variant: #search from: 1 max: nil.
	^ Array streamContents: [ :stream |
		  operation
			  collect: [ :offsets | operation rangeFor: offsets ]
			  do: [ :each | stream nextPut: each ] ]
]

{ #category : 'matching' }
PCRE2Regex >> rangeCursorIn: aSubject [
	"A PCRE2MatchCursor over the Intervals of the matches in aSubject (no match objects), as matchingRangesIn: answers them"

	| operation |
	operation := self operationOn: aSubject variant: #search from: 1 max: nil.
	^ PCRE2MatchCursor on: operation converting: [ :offsets | operation rangeFor: offsets ]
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
	pattern := PCRE2Primitives units: source.
	pattern == source ifTrue: [ pattern := source copy ].
	pattern beReadOnlyObject.
	options := aPCRE2Options copy beReadOnlyObject; yourself.
	codes := Array new: 12.
	captureCount := 0.
	captureNames := #(  )
]

{ #category : 'splitting' }
PCRE2Regex >> split: aSubject [
	"The pieces of aSubject between my matches (Strings; empty pieces kept, groups ignored)"

	^ self split: aSubject limit: nil
]

{ #category : 'splitting' }
PCRE2Regex >> split: aSubject limit: anInteger [
	"The pieces of aSubject between my first anInteger - 1 matches, the last piece the rest (nil: every match)"

	| units utf8 pieces last operation |
	anInteger ifNotNil: [
		(anInteger isInteger and: [ anInteger >= 1 ]) ifFalse: [ ^ PCRE2ArgumentError signal: 'a limit is a positive Integer, not ' , anInteger printString ] ].
	units := self subjectUnits: aSubject.
	utf8 := aSubject class == PCRE2Utf8.
	anInteger = 1 ifTrue: [
		aSubject pcre2SubjectMode.
		^ { (self piece: units from: 0 to: units size utf8: utf8) } ].
	pieces := OrderedCollection new.
	last := 0.
	operation := self
		             operationOn: aSubject
		             variant: #search
		             from: 1
		             max: (anInteger ifNotNil: [ anInteger - 1 ]).
	operation
		collect: [ :offsets | (offsets at: 1) -> (offsets at: 2) ]
		do: [ :each |
			pieces add: (self piece: units from: last to: each key utf8: utf8).
			last := each value ].
	pieces add: (self piece: units from: last to: units size utf8: utf8).
	^ pieces asArray
]

{ #category : 'private' }
PCRE2Regex >> piece: units from: start to: end utf8: aBoolean [
	"The units from the 0-based offset start to end (excluded), decoded when they are UTF-8"

	| piece |
	piece := units copyFrom: start + 1 to: end.
	^ aBoolean
		  ifTrue: [ PCRE2Utf8 decode: piece ]
		  ifFalse: [ piece ]
]

{ #category : 'private' }
PCRE2Regex >> translation: anObject into: units utf8: aBoolean [
	"What copy:translatingMatchesUsing: writes for the value anObject of its block"

	units isString ifTrue: [
		anObject isString ifFalse: [ ^ PCRE2ArgumentError signal: 'a translation is a String, not ' , anObject printString ].
		^ anObject ].
	anObject class == ByteArray ifTrue: [ ^ anObject ].
	anObject isString ifFalse: [ ^ PCRE2ArgumentError signal: 'a translation is a String or a ByteArray, not ' , anObject printString ].
	^ aBoolean
		  ifTrue: [ anObject utf8Encoded ]
		  ifFalse: [ anObject asByteArray ]
]

{ #category : 'private' }
PCRE2Regex >> subjectUnits: aSubject [
	"What the plugin reads of aSubject: the string of a Text, the private bytes of a PCRE2Utf8, else aSubject itself"

	(aSubject isKindOf: Text) ifTrue: [ ^ aSubject string ].
	aSubject class == PCRE2Utf8 ifTrue: [ ^ aSubject pcre2Units ].
	^ aSubject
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
					aCode mode = 1 ifTrue: [ name := PCRE2Utf8 decode: name asByteArray ] ]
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
