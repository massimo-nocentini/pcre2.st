"
I test the contract of the twelve primitives of the `PCRE2Plugin` as `PCRE2Primitives` sees them (each test needs the plugin): the layouts of `primInfo`, `primStatistics`, the compile info, the scan header and the substitution state; the known answers of the contract's examples; and the argument checks in their order (the argument count, the handle, the kinds of the objects, the exact classes of the objects a primitive writes and of those it reads, and their distinctness, the numbers and offsets, then whether the destinations are mutable and large enough), a failing call writing nothing; and `PCRE2Primitives class>>units:`, which gives the plugin the classes it takes.

The methods of the category `wrong arity` call each primitive with one argument too many or too few.
"
Class {
	#name : 'PCRE2PrimitiveContractTest',
	#superclass : 'PCRE2TestCase',
	#instVars : [
		'handles'
	],
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'building suites' }
PCRE2PrimitiveContractTest class >> engines [
	^ #( #any )
]

{ #category : 'helpers' }
PCRE2PrimitiveContractTest >> buffer: units [
	"A scan buffer of units words, filled with a mark"

	^ (WordArray new: units) atAllPut: 16r5A5A5A5A; yourself
]

{ #category : 'helpers' }
PCRE2PrimitiveContractTest >> compile: pattern mode: mode [
	^ self compile: pattern mode: mode options: 0
]

{ #category : 'helpers' }
PCRE2PrimitiveContractTest >> compile: pattern mode: mode options: options [
	"A handle of pattern, freed by tearDown"

	| handle |
	handle := PCRE2Primitives primCompile: pattern mode: mode options: options context: self context info: (WordArray new: 16).
	self assert: (handle isInteger and: [ handle >= (1 bitShift: 56) ]) description: [ 'compile answered ' , handle printString ].
	handles add: handle.
	^ handle
]

{ #category : 'helpers' }
PCRE2PrimitiveContractTest >> context [
	"The context words: newline ANYCRLF, JIT wanted"

	^ (WordArray new: 8)
		  at: 1 put: 5;
		  at: 6 put: 1;
		  yourself
]

{ #category : 'helpers' }
PCRE2PrimitiveContractTest >> records: buffer [
	"The records of a scan buffer, as an Array"

	^ (buffer copyFrom: 13 to: 12 + ((buffer at: 1) * 2 * (buffer at: 4))) asArray
]

{ #category : 'helpers' }
PCRE2PrimitiveContractTest >> scan: handle subject: subject max: max into: buffer [
	^ PCRE2Primitives primScan: handle subject: subject from: 0 options: 0 limits: (WordArray new: 8) max: max into: buffer
]

{ #category : 'running' }
PCRE2PrimitiveContractTest >> setUp [
	super setUp.
	self requirePlugin.
	handles := OrderedCollection new
]

{ #category : 'helpers' }
PCRE2PrimitiveContractTest >> substitute: handle subject: subject replacement: replacement options: options into: dest state: state [
	^ PCRE2Primitives primSubstitute: handle subject: subject replacement: replacement options: options limits: (WordArray new: 8) into: dest state: state
]

{ #category : 'running' }
PCRE2PrimitiveContractTest >> tearDown [
	handles ifNotNil: [ handles do: [ :each | PCRE2Primitives primFree: each ] ].
	super tearDown
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testBadNumberOfArguments [
	| bytes words |
	bytes := ByteArray new: 8.
	words := WordArray new: 16.
	{
		[ self primInfo: 1 ].
		[ self primStatistics: 1 ].
		[ self primFreeAll: 1 ].
		[ self primFree ].
		[ self primErrorMessage ].
		[ self primNameTable: 1 ].
		[ self primSetBudgetsCompiled: 0 ].
		[ self primUtf8Count: bytes from: 0 ].
		[ self primUtf8Skip: bytes from: 0 ].
		[ self primCompile: 'a' mode: 0 options: 0 context: self context ].
		[ self primScan: 1 subject: 'a' from: 0 options: 0 limits: words max: 1 ].
		[ self primSubstitute: 1 subject: 'a' replacement: 'b' options: 0 limits: words into: bytes ] } do: [ :each |
		self assertFailure: each value is: #'bad number of arguments' ]
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testCompileChecks [
	| ctx info |
	ctx := self context.
	info := WordArray new: 16.
	{ nil. 42. #( 1 2 ). Object new } do: [ :each |
		self assertFailure: (PCRE2Primitives primCompile: each mode: 0 options: 0 context: ctx info: info) is: #'bad argument' ].
	{ -1. 4. nil. 1.5 } do: [ :each |
		self assertFailure: (PCRE2Primitives primCompile: 'a' mode: each options: 0 context: ctx info: info) is: #'bad argument' ].
	"options the plugin sets itself, or does not allow"
	#( 16r80000 16r1000 16r40000000 16r100000 16r800000 16r100000000 -1 ) do: [ :each |
		self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 0 options: each context: ctx info: info) is: #'bad argument' ].
	"AUTO_CALLOUT (16r4) is allowed since the callouts of Phase 2 (a search with a callout block answers them, PCRE2 skips them otherwise)"
	handles add: (PCRE2Primitives primCompile: 'a' mode: 0 options: 16r4 context: ctx info: info).
	self assert: (handles last isInteger and: [ handles last > (1 bitShift: 56) ]).
	"MATCH_INVALID_UTF in the UTF modes only"
	self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 0 options: 16r4000000 context: ctx info: info) is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 2 options: 16r4000000 context: ctx info: info) is: #'bad argument'.
	handles add: (PCRE2Primitives primCompile: 'a' asByteArray mode: 1 options: 16r4000000 context: ctx info: info).
	handles add: (PCRE2Primitives primCompile: (self wide: 'a') mode: 3 options: 16r4000000 context: ctx info: info).
	self assert: (handles allSatisfy: [ :each | each isInteger and: [ each >= (1 bitShift: 56) ] ]).
	"context words"
	{
		(WordArray new: 7).
		(ByteArray new: 32).
		(self context at: 1 put: 7; yourself).
		(self context at: 2 put: 3; yourself).
		(self context at: 6 put: 2; yourself).
		(self context at: 7 put: 1; yourself).
		(self context at: 8 put: 1; yourself).
		(self context at: 5 put: 16r40; yourself).
		(self context at: 5 put: 16r20000; yourself) } do: [ :each |
		self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 0 options: 0 context: each info: info) is: #'bad argument' ].
	"ALLOW_SURROGATE_ESCAPES in the UTF modes only"
	self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 0 options: 0 context: (self context at: 5 put: 1; yourself) info: info) is: #'bad argument'.
	"info: words, distinct from the pattern and the context, mutable, of 16 words"
	self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 0 options: 0 context: ctx info: (ByteArray new: 64)) is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 0 options: 0 context: ctx info: ctx) is: #'bad argument'.
	info := self wide: 'abcdefghijklmnopq'.
	self assertFailure: (PCRE2Primitives primCompile: info mode: 2 options: 0 context: ctx info: info) is: #'bad argument'.
	info := (WordArray new: 16) beReadOnlyObject; yourself.
	self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 0 options: 0 context: ctx info: info) is: #'no modification'.
	self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 0 options: 0 context: ctx info: (WordArray new: 15)) is: #'bad argument'.
	"the order: the numbers before the mutability, the mutability before the size"
	self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 9 options: 0 context: ctx info: info) is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 0 options: 0 context: ctx info: ((WordArray new: 15) beReadOnlyObject; yourself)) is: #'no modification'
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testCompileInfo [
	| info handle jitStatus |
	info := WordArray new: 16.
	handle := PCRE2Primitives primCompile: '(\d+)-(?<m>\d+)' mode: 0 options: 16r20008 context: self context info: info.
	handles add: handle.
	self assert: handle >= (1 bitShift: 56).
	self assert: handle < (1 bitShift: 57).
	self assert: (info at: 1) equals: 0.
	self assert: (info at: 2) equals: 2.
	self assert: (info at: 3) equals: 1.
	self assert: (info at: 4) equals: 4.
	"ALLOPTIONS: CASELESS, UCP, NEVER_UTF, NEVER_BACKSLASH_C and USE_OFFSET_LIMIT"
	self assert: ((info at: 5) bitAnd: 16r20008) equals: 16r20008.
	self assert: ((info at: 5) bitAnd: 16r1000) equals: 16r1000.
	self assert: ((info at: 5) bitAnd: 16r100000) equals: 16r100000.
	self assert: ((info at: 5) bitAnd: 16r800000) equals: 16r800000.
	jitStatus := #( 0 3 2 1 ) at: PCRE2Primitives jitState + 1.
	self assert: (info at: 7) equals: jitStatus.
	self assert: (info at: 9) > 0 equals: jitStatus = 0.
	self assert: (info at: 10) > 0.
	self assert: (info at: 12) equals: 3.
	self assert: (info at: 13) equals: 0.
	self assert: (info at: 15) equals: 5.
	"windowable only with JIT code; never converted (a ByteString in mode 0); no pre-advance"
	self assert: ((info at: 16) bitAnd: 1) equals: (jitStatus = 0 ifTrue: [ 1 ] ifFalse: [ 0 ]).
	self assert: ((info at: 16) bitAnd: 4 + 8) equals: 0.
	"(*NO_JIT): no JIT code, status 1 where the JIT works"
	handles add: (PCRE2Primitives primCompile: '(*NO_JIT)a' mode: 0 options: 0 context: self context info: info).
	self assert: (info at: 9) equals: 0.
	jitStatus = 0 ifTrue: [ self assert: (info at: 7) equals: 1 ].
	"not asked for"
	handles add: (PCRE2Primitives primCompile: 'a' mode: 0 options: 0 context: (self context at: 6 put: 0; yourself) info: info).
	self assert: (info at: 7) equals: (jitStatus = 2 ifTrue: [ 2 ] ifFalse: [ 1 ]).
	"a WideString pattern in mode 0 is narrowed (bit2), \G is not windowable"
	handles add: (PCRE2Primitives primCompile: (self wide: '\Ga') mode: 0 options: 0 context: self context info: info).
	self assert: ((info at: 16) bitAnd: 5) equals: 4
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testCompileStatuses [
	| info |
	info := WordArray new: 16.
	"a compile error: PCRE2's code, and the 0-based offset"
	self assert: (PCRE2Primitives primCompile: 'a(b' mode: 0 options: 0 context: self context info: info) equals: 114.
	self assert: (info at: 1) equals: 3.
	"a character mode 0 cannot hold: status 3, and its 0-based index"
	self assert: (PCRE2Primitives primCompile: (self stringOf: #( 97 98 955 )) mode: 0 options: 0 context: self context info: info) equals: 3.
	self assert: (info at: 1) equals: 2.
	"a surrogate in mode 1"
	self assert: (PCRE2Primitives primCompile: (self stringOf: #( 97 16rD800 )) mode: 1 options: 0 context: self context info: info) equals: 3.
	self assert: (info at: 1) equals: 1.
	"\x{100} in mode 0"
	self assert: (PCRE2Primitives primCompile: '\x{100}' mode: 0 options: 0 context: self context info: info) equals: 134.
	"NEVER_UTF refuses (*UTF), NEVER_BACKSLASH_C refuses \C"
	self assert: (PCRE2Primitives primCompile: '(*UTF)a' mode: 0 options: 0 context: self context info: info) equals: 174.
	self assert: (PCRE2Primitives primCompile: 'a\C' mode: 0 options: 0 context: self context info: info) equals: 183
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testErrorMessage [
	self assert: (PCRE2Primitives primErrorMessage: 114) equals: 'missing closing parenthesis'.
	self assert: (PCRE2Primitives primErrorMessage: -47) equals: 'match limit exceeded'.
	self assert: (PCRE2Primitives primErrorMessage: 100000) isNil.
	self assert: (PCRE2Primitives primErrorMessage: SmallInteger maxVal) isNil.
	self assert: (PCRE2Primitives primErrorMessage: 0) isNil.
	self assert: (PCRE2Primitives primErrorMessage: 114) class identicalTo: ByteString.
	self assertFailure: (PCRE2Primitives primErrorMessage: 'x') is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primErrorMessage: (1 bitShift: 64)) is: #'bad argument'
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testFree [
	| handle buffer |
	handle := self compile: 'a' mode: 0.
	self assert: (PCRE2Primitives primFree: handle).
	self deny: (PCRE2Primitives primFree: handle).
	self deny: (PCRE2Primitives primFree: 0).
	self deny: (PCRE2Primitives primFree: -1).
	self deny: (PCRE2Primitives primFree: SmallInteger maxVal).
	self assertFailure: (PCRE2Primitives primFree: 'x') is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primFree: nil) is: #'bad argument'.
	"a freed or forged handle (another nonce, bits 57 to 59 set, no tag) is not found, before any other check; a forged index or generation may name a live code of another test"
	buffer := self buffer: 14.
	{ handle. handle bitXor: (1 bitShift: 40). handle bitOr: (1 bitShift: 57). 0. 1 bitShift: 56 } do: [ :each |
		self assertFailure: (self scan: each subject: 'a' max: 1 into: buffer) is: #'not found'.
		self assertFailure: (self scan: each subject: nil max: 0 into: nil) is: #'not found' ].
	self assert: (buffer allSatisfy: [ :each | each = 16r5A5A5A5A ]).
	self assertFailure: (self scan: 'x' subject: 'a' max: 1 into: buffer) is: #'bad argument'
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testFreeAll [
	| a b c buffer |
	a := self compile: 'a' mode: 0.
	b := self compile: 'b' mode: 2.
	self assert: PCRE2Primitives primFreeAll >= 2.
	buffer := WordArray new: 20.
	self assertFailure: (self scan: a subject: 'a' max: 1 into: buffer) is: #'not found'.
	self assertFailure: (self scan: b subject: 'b' max: 1 into: buffer) is: #'not found'.
	self deny: (PCRE2Primitives primFree: a).
	"a new handle works, and differs from the old ones"
	c := self compile: 'a' mode: 0.
	self deny: c equals: a.
	self assert: (self scan: c subject: 'xa' max: 4 into: buffer) equals: 0.
	self assert: (self records: buffer) equals: #( 1 2 ).
	self assertFailure: (self primFreeAll: 1) is: #'bad number of arguments'
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testInfo [
	| info |
	info := PCRE2Primitives primInfo.
	self assert: info class identicalTo: Array.
	self assert: info size equals: 19.
	self assert: info first equals: 1.
	self assert: (info at: 2) equals: 'PCRE2Plugin 1.0'.
	self assert: (info at: 3) equals: '10.49'.
	self assert: (#( 'native' 'emscripten' ) includes: (info at: 4)).
	self assert: ((0 to: 3) includes: (info at: 5)).
	self assert: (info at: 6) isString.
	self assert: (info at: 6) isEmpty equals: (info at: 5) = 2.
	self assert: ((info at: 7) occurrencesOf: $.) equals: 2.
	self assert: (info at: 8) equals: 4.
	self assert: (info at: 9) equals: 10000000.
	self assert: (info at: 10) equals: 10000000.
	(info at: 4) = 'native'
		ifTrue: [
			self assert: (info at: 11) equals: 262144.
			self assert: (info at: 12) equals: 50.
			"the JIT stack: 0 without the JIT in the build (-DPCRE2_PLUGIN_JIT=OFF)"
			self assert: (info at: 13) equals: ((info at: 5) = 2
					 ifTrue: [ 0 ]
					 ifFalse: [ 8192 ]).
			self assert: (info at: 18) equals: 300.
			self assert: (info at: 19) equals: 512 ]
		ifFalse: [
			self assert: (info at: 11) equals: 16384.
			self assert: (info at: 12) equals: 20.
			self assert: (info at: 13) equals: 0.
			self assert: (info at: 18) equals: 250.
			self assert: (info at: 19) equals: 144 ].
	"JIT state 2 (not built): always on WebAssembly, natively with -DPCRE2_PLUGIN_JIT=OFF; then no JIT target and no JIT stack"
	(info at: 4) = 'emscripten' ifTrue: [ self assert: (info at: 5) equals: 2 ].
	(info at: 5) = 2 ifTrue: [
		self assert: (info at: 6) isEmpty.
		self assert: (info at: 13) equals: 0 ].
	(16 to: 17) do: [ :i | self assert: (info at: i) > 0 ].
	self assert: (info at: 14) > 0.
	self assert: (info at: 17) equals: (1 bitShift: 20).
	self assert: (PCRE2 pluginInfo at: #version) equals: '10.49'.
	self assert: ((PCRE2 pluginInfo at: #defaults) at: #matchLimit) equals: 10000000.
	self assert: (PCRE2 pluginInfo at: #parensCap) equals: (info at: 18).
	self assert: PCRE2 version equals: '10.49'
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testNameTable [
	| handle bytes |
	handle := self compile: '(\d+)-(?<m>\d+)' mode: 0.
	bytes := ByteArray new: 4.
	self assert: (PCRE2Primitives primNameTable: handle into: bytes) equals: 4.
	"8 bits: a big-endian group number, then the name, NUL-terminated"
	self assert: bytes equals: #[ 0 2 109 0 ].
	self assertFailure: (PCRE2Primitives primNameTable: handle into: (ByteArray new: 3)) is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primNameTable: handle into: (WordArray new: 4)) is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primNameTable: handle into: ((ByteArray new: 8) beReadOnlyObject; yourself)) is: #'no modification'.
	"32 bits: native-endian units, the group number first"
	handle := self compile: '(\d+)-(?<m>\d+)' mode: 2.
	bytes := ByteArray new: 12.
	self assert: (PCRE2Primitives primNameTable: handle into: bytes) equals: 12.
	self assert: ((1 to: 3) collect: [ :i | bytes unsignedLongAt: i * 4 - 3 bigEndian: EndianDetector isLittleEndian not ]) asArray equals: #( 2 109 0 ).
	"no names"
	handle := self compile: 'a' mode: 0.
	self assert: (PCRE2Primitives primNameTable: handle into: ByteArray new) equals: 0.
	PCRE2Primitives primFree: handle.
	self assertFailure: (PCRE2Primitives primNameTable: handle into: ByteArray new) is: #'not found'
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testInputClasses [
	"The parity of the outputs (testOutputClasses) for the objects a primitive reads: a pattern, a subject or a replacement is a ByteString, a ByteSymbol or a ByteArray (8-bit units) or a WideString or a WideSymbol (32-bit units), exactly; the context and the limits are WordArrays.  Any other class of the right format is 'bad argument' at step 3, before the numbers and offsets, with nothing written.  Before the check a subclass, a LargePositiveInteger, a BoxedFloat64, a WordArray, a Bitmap or a WideString of 8 words was read"

	| byte wide wideSymbol accepted refused buffer state answer |
	byte := self compile: '\d' mode: 0.
	wide := self compile: '\d' mode: 2.
	wideSymbol := ('pcreinputs' , (self stringOf: #( 16r3BB )) , '1b2') asSymbol.
	self assert: wideSymbol class identicalTo: WideSymbol.
	accepted := { 'a1b2'. #a1b2. 'a1b2' asByteArray. self wide: 'a1b2'. wideSymbol }.
	refused := {
		           (self subclassInstance: 'a1b2').
		           (self subclassInstance: (self wide: 'a1b2')).
		           (self subclassInstance: 'a1b2' asByteArray).
		           ((2 raisedTo: 100) + 1).
		           (1.0e300 * 1.0e5 / 1.0e10).
		           (WordArray withAll: #( 97 49 98 50 )).
		           (Bitmap new: 4) }.
	self assert: (refused at: 5) class identicalTo: BoxedFloat64.
	"patterns"
	accepted do: [ :each |
		answer := PCRE2Primitives primCompile: each mode: 2 options: 0 context: self context info: (WordArray new: 16).
		self assert: (answer isInteger and: [ answer >= (1 bitShift: 56) ]) description: [ 'a pattern ' , each class name ].
		handles add: answer ].
	refused do: [ :each |
		self assertFailure: (PCRE2Primitives primCompile: each mode: 2 options: 0 context: self context info: (WordArray new: 16)) is: #'bad argument'.
		self assertFailure: (PCRE2Primitives primCompile: each mode: 9 options: 0 context: self context info: (WordArray new: 16)) is: #'bad argument' ].
	"the context: a WordArray (zeros are valid words)"
	{ WideString new: 8. Bitmap new: 8 } do: [ :each |
		self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 0 options: 0 context: each info: (WordArray new: 16)) is: #'bad argument' ].
	"subjects"
	buffer := WordArray new: 44.
	accepted do: [ :each |
		self assert: (self scan: wide subject: each max: 16 into: buffer) equals: 0.
		self assert: (buffer at: 1) equals: 2 ].
	(accepted first: 3) do: [ :each |
		self assert: (self scan: byte subject: each max: 16 into: buffer) equals: 0.
		self assert: (buffer at: 1) equals: 2 ].
	buffer := self buffer: 44.
	refused do: [ :each |
		self assertFailure: (self scan: wide subject: each max: 16 into: buffer) is: #'bad argument'.
		self assertFailure: (PCRE2Primitives primScan: wide subject: each from: 99 options: 0 limits: (WordArray new: 8) max: 16 into: buffer) is: #'bad argument' ].
	"the limits: a WordArray"
	{ WideString new: 8. Bitmap new: 8 } do: [ :each |
		self assertFailure: (PCRE2Primitives primScan: byte subject: 'a1' from: 0 options: 0 limits: each max: 16 into: buffer) is: #'bad argument'.
		self assertFailure: (PCRE2Primitives primSubstitute: byte subject: 'a1' replacement: '-' options: 0 limits: each into: (String new: 8) state: (WordArray new: 12)) is: #'bad argument' ].
	self assert: (buffer allSatisfy: [ :each | each = 16r5A5A5A5A ]).
	"substitution: every accepted subject with every accepted replacement"
	accepted do: [ :subject |
		accepted do: [ :replacement |
			| dest |
			dest := WideString new: 128.
			state := WordArray new: 12.
			self assert: (self substitute: wide subject: subject replacement: replacement options: 0 into: dest state: state) equals: 0 ] ].
	refused do: [ :each |
		state := WordArray new: 12.
		self assertFailure: (self substitute: wide subject: each replacement: '-' options: 0 into: (WideString new: 16) state: state) is: #'bad argument'.
		self assertFailure: (self substitute: wide subject: 'a1b2' replacement: each options: 0 into: (WideString new: 16) state: state) is: #'bad argument'.
		self assert: (state allSatisfy: [ :word | word = 0 ]) ]
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testOutputClasses [
	"glue-2: every object a primitive writes must be of the exact class the image passes (info, buffer, state: a WordArray; dest: a ByteString or a ByteArray for an 8-bit code, a WideString for a 32-bit one), else 'bad argument' at step 3, before the numbers and offsets, with nothing written.  Before the check a mutable WideSymbol, ByteSymbol, BoxedFloat64 or LargePositiveInteger of the right format and size was overwritten (the Symbol table, a Float's value and a LargeInteger corrupted)"

	| byte wide wideSymbol byteSymbol float large bitmap copy |
	byte := self compile: '\d' mode: 0.
	wide := self compile: '\d' mode: 2.
	wideSymbol := ('pcre2contractwords' , (self stringOf: #( 16r3BB )) , (String new: 40 withAll: $a)) asSymbol.
	self assert: wideSymbol class identicalTo: WideSymbol.
	byteSymbol := ('pcre2contractbytes' , (String new: 40 withAll: $a)) asSymbol.
	self assert: byteSymbol class identicalTo: ByteSymbol.
	float := 1.0e300 * 1.0e5 / 1.0e10.
	self assert: float class identicalTo: BoxedFloat64.
	large := (2 raisedTo: 400) + 1.
	self assert: large class identicalTo: LargePositiveInteger.
	bitmap := Bitmap new: 44.
	"compile's info"
	{ wideSymbol. bitmap. WideString new: 16 } do: [ :each |
		copy := each copy.
		self assertFailure: (PCRE2Primitives primCompile: '(a)(b)' mode: 0 options: 0 context: self context info: each) is: #'bad argument'.
		self assert: each equals: copy ].
	"before the mode (step 4)"
	self assertFailure: (PCRE2Primitives primCompile: 'a' mode: 9 options: 0 context: self context info: wideSymbol) is: #'bad argument'.
	"scan's buffer, before the header's input slots (step 4)"
	{ wideSymbol. bitmap. WideString new: 44 } do: [ :each |
		copy := each copy.
		self assertFailure: (self scan: byte subject: 'a1b2' max: 8 into: each) is: #'bad argument'.
		self assert: each equals: copy ].
	"substitute's state"
	{ wideSymbol. bitmap. WideString new: 12 } do: [ :each |
		copy := each copy.
		self assertFailure: (self substitute: byte subject: 'a1b2' replacement: '-' options: 0 into: (String new: 16) state: each) is: #'bad argument'.
		self assert: each equals: copy ].
	"the 8-bit destination: a ByteString or a ByteArray"
	{ byteSymbol. large } do: [ :each |
		copy := each copy.
		self assertFailure: (self substitute: byte subject: 'a1b2' replacement: '-' options: 0 into: each state: (WordArray new: 12)) is: #'bad argument'.
		self assert: each equals: copy ].
	"the 32-bit destination: a WideString"
	{ wideSymbol. float. WordArray new: 16. bitmap } do: [ :each |
		copy := each copy.
		self assertFailure: (self substitute: wide subject: (self wide: 'a1b2') replacement: '-' options: 0 into: each state: (WordArray new: 12)) is: #'bad argument'.
		self assert: each equals: copy ].
	"nothing changed: the Symbols are still the interned ones, the numbers their values"
	self assert: ('pcre2contractwords' , (self stringOf: #( 16r3BB )) , (String new: 40 withAll: $a)) asSymbol identicalTo: wideSymbol.
	self assert: ('pcre2contractbytes' , (String new: 40 withAll: $a)) asSymbol identicalTo: byteSymbol.
	self assert: float equals: 1.0e300 * 1.0e5 / 1.0e10.
	self assert: large equals: (2 raisedTo: 400) + 1.
	"the classes the image passes"
	{ String new: 16. ByteArray new: 16 } do: [ :each |
		| state |
		state := WordArray new: 12.
		self assert: (self substitute: byte subject: 'a1b2' replacement: '-' options: 16r100 into: each state: state) equals: 0.
		self assert: (each copyFrom: 1 to: (state at: 4)) asString equals: 'a-b-' ].
	copy := WideString new: 16.
	self assert: (self substitute: wide subject: (self wide: 'a1b2') replacement: '-' options: 16r100 into: copy state: (WordArray new: 12)) equals: 0.
	self assert: (copy copyFrom: 1 to: 4) equals: (self wide: 'a-b-')
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testScanAliasing [
	| handle words subject |
	handle := self compile: 'a' mode: 2.
	words := WordArray new: 44.
	self assertFailure: (PCRE2Primitives primScan: handle subject: 'a' from: 0 options: 0 limits: words max: 1 into: words) is: #'bad argument'.
	subject := self wide: (String new: 44 withAll: $a).
	self assertFailure: (PCRE2Primitives primScan: handle subject: subject from: 0 options: 0 limits: (WordArray new: 8) max: 1 into: subject) is: #'bad argument'.
	self assert: (subject allSatisfy: [ :each | each = $a ])
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testScanChecks [
	| handle buffer limits |
	handle := self compile: '\d+' mode: 0.
	buffer := self buffer: 44.
	limits := WordArray new: 8.
	"kinds"
	{ nil. 42. #( 1 2 ). self wide: 'a1' } do: [ :each |
		self assertFailure: (PCRE2Primitives primScan: handle subject: each from: 0 options: 0 limits: limits max: 16 into: buffer) is: #'bad argument' ].
	{ WordArray new: 7. ByteArray new: 32. nil } do: [ :each |
		self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: 0 options: 0 limits: each max: 16 into: buffer) is: #'bad argument' ].
	{ WordArray new: 11. ByteArray new: 64. nil } do: [ :each |
		self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: 0 options: 0 limits: limits max: 1 into: each) is: #'bad argument' ].
	"numbers"
	{ nil. 'x'. 1.5 } do: [ :each |
		self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: each options: 0 limits: limits max: 16 into: buffer) is: #'bad argument' ].
	#( 16r40000000 16r10 16r20 16r100 16r4000 -1 16r100000000 ) do: [ :each |
		self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: 0 options: each limits: limits max: 16 into: buffer) is: #'bad argument' ].
	#( 0 65536 -1 ) do: [ :each |
		self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: 0 options: 0 limits: limits max: each into: buffer) is: #'bad argument' ].
	{ (WordArray new: 8) at: 6 put: 8; yourself. (WordArray new: 8) at: 7 put: 1; yourself. (WordArray new: 8) at: 8 put: 1; yourself } do: [ :each |
		self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: 0 options: 0 limits: each max: 16 into: buffer) is: #'bad argument' ].
	"offsets"
	#( -1 3 ) do: [ :each |
		self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: each options: 0 limits: limits max: 16 into: buffer) is: #'bad index' ].
	buffer at: 9 put: 2.
	self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: 0 options: 0 limits: limits max: 16 into: buffer) is: #'bad index'.
	buffer at: 9 put: 16r5A5A5A5A.
	self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: 0 options: 0 limits: limits max: 16 into: buffer) is: #'bad index'.
	"nothing was written"
	self assert: (buffer allSatisfy: [ :each | each = 16r5A5A5A5A ]).
	buffer at: 9 put: 0.
	"destination: mutable, then large enough"
	self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: 0 options: 0 limits: limits max: 16 into: (buffer copy beReadOnlyObject; yourself)) is: #'no modification'.
	self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: 0 options: 0 limits: limits max: 17 into: buffer) is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: 0 options: 0 limits: limits max: 17 into: (buffer copy beReadOnlyObject; yourself)) is: #'no modification'.
	"the order: the offsets before the mutability"
	self assertFailure: (PCRE2Primitives primScan: handle subject: 'a1' from: 5 options: 0 limits: limits max: 16 into: (buffer copy beReadOnlyObject; yourself)) is: #'bad index'.
	"the end of the subject is a valid start"
	self assert: (PCRE2Primitives primScan: handle subject: 'a1' from: 2 options: 0 limits: limits max: 16 into: buffer) equals: 0.
	self assert: (buffer at: 1) equals: 0
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testScanHeader [
	| handle buffer answer wide |
	handle := self compile: '\d+' mode: 0.
	buffer := WordArray new: 44.
	answer := self scan: handle subject: 'a12b345' max: 16 into: buffer.
	self assert: answer equals: 0.
	self assert: (buffer at: 1) equals: 2.
	self assert: (buffer at: 4) equals: 1.
	self assert: (self records: buffer) equals: #( 1 3 4 7 ).
	self assert: ((buffer at: 5) bitAnd: 1) equals: (PCRE2 jitAvailable ifTrue: [ 1 ] ifFalse: [ 0 ]).
	self assert: (buffer at: 9) equals: 0.
	self assert: ((buffer at: 11) + (buffer at: 12)) equals: 0.
	"FULL, and the resumption"
	answer := self scan: handle subject: 'a12b345' max: 1 into: buffer.
	self assert: answer equals: 1.
	self assert: (self records: buffer) equals: #( 1 3 ).
	self assert: (buffer at: 2) equals: 3.
	self assert: (buffer at: 3) equals: 0.
	answer := PCRE2Primitives primScan: handle subject: 'a12b345' from: (buffer at: 2) options: (buffer at: 3) limits: (WordArray new: 8) max: 1 into: buffer.
	self assert: (#( 0 1 ) includes: answer).
	self assert: (self records: buffer) equals: #( 4 7 ).
	"the window size passed back is clamped"
	buffer at: 7 put: 16rFFFFFFFF.
	self assert: (self scan: handle subject: 'a12b345' max: 16 into: buffer) equals: 0.
	self assert: (buffer at: 7) <= 65536.
	"an empty match then NOTEMPTY_ATSTART"
	handle := self compile: 'a*' mode: 0.
	self assert: (self scan: handle subject: 'baaac' max: 16 into: buffer) equals: 0.
	self assert: (self records: buffer) equals: #( 0 0 1 4 4 4 5 5 ).
	self assert: (self scan: handle subject: 'baaac' max: 1 into: buffer) equals: 1.
	self assert: (buffer at: 2) equals: 0.
	self assert: (buffer at: 3) equals: 8.
	"unset groups"
	handle := self compile: '(a)|(b)' mode: 0.
	self assert: (self scan: handle subject: 'b' max: 4 into: buffer) equals: 0.
	self assert: (self records: buffer) equals: #( 0 1 16rFFFFFFFF 16rFFFFFFFF 0 1 ).
	"a WideString, and a ByteString widened for a code of 32 bits (flag bit3)"
	handle := self compile: '\d+' mode: 2.
	wide := self stringOf: #( 955 49 50 ).
	self assert: (self scan: handle subject: wide max: 16 into: buffer) equals: 0.
	self assert: (self records: buffer) equals: #( 1 3 ).
	self assert: ((buffer at: 5) bitAnd: 8) equals: 0.
	self assert: (self scan: handle subject: 'a12b345' max: 16 into: buffer) equals: 0.
	self assert: (self records: buffer) equals: #( 1 3 4 7 ).
	self assert: ((buffer at: 5) bitAnd: 8) equals: 8.
	"an 8-bit code refuses words"
	handle := self compile: '\d+' mode: 0.
	self assertFailure: (self scan: handle subject: wide max: 16 into: buffer) is: #'bad argument'
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testScanStatuses [
	| handle buffer limits answer |
	buffer := WordArray new: 44.
	"the match limit, with no slices"
	handle := self compile: '^(\w+\s?)*$' mode: 0.
	limits := (WordArray new: 8) at: 1 put: 100000; at: 4 put: 0; yourself.
	answer := PCRE2Primitives primScan: handle subject: (String new: 30 withAll: $a) , '!' from: 0 options: 0 limits: limits max: 1 into: buffer.
	self assert: answer equals: -47.
	"a UTF error, with its offset"
	handle := self compile: 'a' mode: 1.
	answer := self scan: handle subject: #[ 97 255 97 ] max: 16 into: buffer.
	self assert: answer equals: -23.
	self assert: (buffer at: 6) equals: 1.
	"a start inside a character"
	answer := PCRE2Primitives primScan: handle subject: #[ 195 169 97 ] from: 1 options: 0 limits: (WordArray new: 8) max: 16 into: buffer.
	self assert: answer equals: -36
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testSetBudgets [
	[
	self assert: (PCRE2Primitives primSetBudgetsCompiled: 1 transient: 1) identicalTo: true.
	self assert: (PCRE2Primitives primSetBudgetsCompiled: SmallInteger maxVal transient: SmallInteger maxVal) identicalTo: true.
	self assertFailure: (PCRE2Primitives primSetBudgetsCompiled: -1 transient: 0) is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primSetBudgetsCompiled: 0 transient: 'x') is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primSetBudgetsCompiled: (1 bitShift: 64) transient: 0) is: #'bad argument' ] ensure: [
		PCRE2Primitives primSetBudgetsCompiled: 0 transient: 0 ].
	self assert: (PCRE2Primitives primInfo at: 15) > 0
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testStatistics [
	| before after handle |
	before := PCRE2Primitives primStatistics.
	self assert: before class identicalTo: Array.
	self assert: before size equals: 20.
	self assert: (before allSatisfy: [ :each | each isInteger and: [ each >= 0 ] ]).
	handle := self compile: 'a' mode: 0.
	self assert: (self scan: handle subject: 'aa' max: 4 into: (WordArray new: 20)) equals: 0.
	after := PCRE2Primitives primStatistics.
	self assert: (after at: 6) equals: (before at: 6) + 1.
	self assert: (after at: 10) equals: (before at: 10) + 1.
	self assert: (after at: 11) equals: (before at: 11) + 2.
	self assert: (PCRE2 statistics at: #compiles) equals: (after at: 6).
	self assert: PCRE2Primitives statisticsKeys size equals: 20
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testSubstitute [
	| handle dest state answer grown |
	"the examples of the contract"
	handle := self compile: '(\d+)-(\d+)-(\d+)' mode: 0.
	dest := String new: 64.
	state := WordArray new: 12.
	self assert: (self substitute: handle subject: 'date 2026-12-02' replacement: '$3/$2/$1' options: 16r100 into: dest state: state) equals: 0.
	self assert: (dest first: (state at: 4)) equals: 'date 02/12/2026'.
	self assert: (state at: 5) equals: 1.
	handle := self compile: 'x*' mode: 0.
	state := WordArray new: 12.
	self assert: (self substitute: handle subject: 'abc' replacement: '-' options: 16r100 into: dest state: state) equals: 0.
	self assert: (dest first: (state at: 4)) equals: '-a-b-c-'.
	handle := self compile: 'b*' mode: 0.
	state := WordArray new: 12.
	self assert: (self substitute: handle subject: 'abc' replacement: '-' options: 16r100 into: dest state: state) equals: 0.
	self assert: (dest first: (state at: 4)) equals: '-a--c-'.
	"first only"
	state := WordArray new: 12.
	self assert: (self substitute: handle subject: 'abc' replacement: '-' options: 0 into: dest state: state) equals: 0.
	self assert: (dest first: (state at: 4)) equals: '-abc'.
	"OVERFLOW: grow, keep what is written, call again"
	handle := self compile: '\d' mode: 0.
	dest := String new: 2.
	state := WordArray new: 12.
	answer := self substitute: handle subject: 'a1b2' replacement: '<$0>' options: 16r100 into: dest state: state.
	[ answer = 1 ] whileTrue: [
		self assert: (state at: 6) > 0.
		grown := String new: (state at: 4) + (state at: 6).
		grown replaceFrom: 1 to: (state at: 4) with: dest startingAt: 1.
		dest := grown.
		answer := self substitute: handle subject: 'a1b2' replacement: '<$0>' options: 16r100 into: dest state: state ].
	self assert: answer equals: 0.
	self assert: (dest first: (state at: 4)) equals: 'a<1>b<2>'.
	"a code of 32 bits: a WideString destination, a ByteString replacement widened"
	handle := self compile: 'x*' mode: 2.
	dest := WideString new: 16.
	state := WordArray new: 12.
	self assert: (self substitute: handle subject: (self wide: 'abc') replacement: '-' options: 16r100 into: dest state: state) equals: 0.
	self assert: (dest first: (state at: 4)) equals: '-a-b-c-'.
	"replacement errors"
	handle := self compile: '(a)' mode: 0.
	state := WordArray new: 12.
	self assert: (self substitute: handle subject: 'a' replacement: '$9' options: 16r100 into: (String new: 8) state: state) equals: -49
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testSubstituteElapsed [
	"The state's [11] (at: 12) is the elapsed microseconds of the call, on the plugin's monotonic clock as the scan header's [7] (the operation sums them for its timeout); it is ignored on input.  With 1 ms slices an INCOMPLETE call lasted at least its slice"

	| handle subject limits dest state answer total |
	handle := self compile: '\d+' mode: 0.
	subject := String new: 262144 streamContents: [ :stream | 65536 timesRepeat: [ stream nextPutAll: '123-' ] ].
	limits := (WordArray new: 8) at: 4 put: 1; yourself.
	dest := String new: 2 * subject size.
	state := (WordArray new: 12) at: 12 put: 16rFFFFFFFF; yourself.
	total := 0.
	[
	answer := PCRE2Primitives primSubstitute: handle subject: subject replacement: '<$0>' options: 16r100 limits: limits into: dest state: state.
	self assert: (state at: 12) < 16rFFFFFFFF.
	total := total + (state at: 12).
	answer = 2 ] whileTrue: [ self assert: (state at: 12) >= 1000 ].
	self assert: answer equals: 0.
	self assert: (state at: 4) equals: 65536 * 6.
	self assert: total > 0
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testSubstituteChecks [
	| handle wide dest state words limits |
	handle := self compile: 'a' mode: 0.
	wide := self compile: 'a' mode: 2.
	dest := String new: 16.
	state := WordArray new: 12.
	limits := WordArray new: 8.
	"kinds: an 8-bit code takes bytes only, and writes bytes"
	self assertFailure: (self substitute: handle subject: (self wide: 'a') replacement: '-' options: 0 into: dest state: state) is: #'bad argument'.
	self assertFailure: (self substitute: handle subject: 'a' replacement: (self wide: '-') options: 0 into: dest state: state) is: #'bad argument'.
	self assertFailure: (self substitute: handle subject: 'a' replacement: '-' options: 0 into: (WideString new: 4) state: state) is: #'bad argument'.
	self assertFailure: (self substitute: wide subject: 'a' replacement: '-' options: 0 into: dest state: state) is: #'bad argument'.
	self assertFailure: (self substitute: handle subject: 'a' replacement: '-' options: 0 into: dest state: (WordArray new: 11)) is: #'bad argument'.
	self assertFailure: (self substitute: handle subject: nil replacement: '-' options: 0 into: dest state: state) is: #'bad argument'.
	"aliasing"
	words := WordArray new: 16.
	self assertFailure: (self substitute: wide subject: 'a' replacement: '-' options: 0 into: words state: words) is: #'bad argument'.
	words := self wide: 'aaaaaaaaaaaa'.
	self assertFailure: (self substitute: wide subject: words replacement: '-' options: 0 into: (WideString new: 16) state: words) is: #'bad argument'.
	self assertFailure: (self substitute: wide subject: 'a' replacement: words options: 0 into: words state: state) is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primSubstitute: handle subject: 'a' replacement: '-' options: 0 limits: state into: dest state: state) is: #'bad argument'.
	"options the plugin sets itself"
	#( 16r1000 16r10000 16r20000 16r40000000 ) do: [ :each |
		self assertFailure: (self substitute: handle subject: 'a' replacement: '-' options: each into: dest state: state) is: #'bad argument' ].
	"the state, validated before anything is written"
	{
		(WordArray new: 12) at: 1 put: 2; yourself.
		(WordArray new: 12) at: 1 put: 0; at: 3 put: 1; yourself.
		(WordArray new: 12) at: 4 put: 17; yourself.
		(WordArray new: 12) at: 2 put: 1; yourself.
		(WordArray new: 12) at: 10 put: 2; yourself.
		(WordArray new: 12) at: 11 put: 2; yourself.
		(WordArray new: 12) at: 5 put: 3; yourself.
		(WordArray new: 12) at: 8 put: 65537; yourself } do: [ :each |
		| copy |
		copy := each copy.
		self assertFailure: (self substitute: handle subject: 'a' replacement: '-' options: 0 into: dest state: each) is: #'bad index'.
		self assert: each equals: copy ].
	"destinations: mutable"
	self assertFailure: (self substitute: handle subject: 'a' replacement: '-' options: 0 into: (dest copy beReadOnlyObject; yourself) state: state) is: #'no modification'.
	self assertFailure: (self substitute: handle subject: 'a' replacement: '-' options: 0 into: dest state: (state copy beReadOnlyObject; yourself)) is: #'no modification'.
	"a freed handle"
	PCRE2Primitives primFree: handle.
	self assertFailure: (self substitute: handle subject: nil replacement: nil options: 0 into: nil state: nil) is: #'not found'
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testUtf8 [
	| bytes |
	bytes := #[ 97 195 169 226 130 172 ].
	self assert: (PCRE2Primitives primUtf8Count: bytes from: 0 to: 6) equals: 3.
	self assert: (PCRE2Primitives primUtf8Count: bytes from: 1 to: 3) equals: 1.
	self assert: (PCRE2Primitives primUtf8Count: bytes from: 6 to: 6) equals: 0.
	self assert: (PCRE2Primitives primUtf8Skip: bytes from: 0 count: 2) equals: 3.
	self assert: (PCRE2Primitives primUtf8Skip: bytes from: 0 count: 0) equals: 0.
	self assert: (PCRE2Primitives primUtf8Skip: bytes from: 1 count: 1) equals: 3.
	self assert: (PCRE2Primitives primUtf8Skip: bytes from: 0 count: 10) equals: 6.
	"bytes: a ByteArray exactly"
	{ 'abc'. #abc. self subclassInstance: #[ 97 98 99 ] } do: [ :each |
		self assertFailure: (PCRE2Primitives primUtf8Count: each from: 0 to: 3) is: #'bad argument'.
		self assertFailure: (PCRE2Primitives primUtf8Skip: each from: 0 count: 1) is: #'bad argument' ].
	#( #( -1 2 ) #( 3 2 ) #( 0 7 ) ) do: [ :each |
		self assertFailure: (PCRE2Primitives primUtf8Count: bytes from: each first to: each last) is: #'bad index' ].
	self assertFailure: (PCRE2Primitives primUtf8Count: (WordArray new: 2) from: 0 to: 1) is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primUtf8Count: bytes from: 'x' to: 1) is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primUtf8Skip: bytes from: 7 count: 1) is: #'bad index'.
	self assertFailure: (PCRE2Primitives primUtf8Skip: bytes from: -1 count: 1) is: #'bad index'.
	self assertFailure: (PCRE2Primitives primUtf8Skip: bytes from: 0 count: -1) is: #'bad argument'.
	self assertFailure: (PCRE2Primitives primUtf8Skip: (self wide: 'a') from: 0 count: 1) is: #'bad argument'
]

{ #category : 'tests' }
PCRE2PrimitiveContractTest >> testUnits [
	"units: answers the objects of the classes the plugin takes as they are (the eager paths copy nothing), and a copy of the same units, of the same width, for a subclass of ByteString, WideString or ByteArray"

	| wide |
	wide := self stringOf: #( 955 97 ).
	{ 'ab'. #ab. #[ 1 2 ]. self wide: 'ab'. wide. wide asSymbol } do: [ :each |
		self assert: (PCRE2Primitives units: each) identicalTo: each ].
	{
		('ab' -> ByteString).
		((self wide: 'ab') -> WideString).
		(wide -> WideString).
		(#[ 1 2 255 ] -> ByteArray) } do: [ :each |
		| instance units |
		instance := self subclassInstance: each key.
		units := PCRE2Primitives units: instance.
		self assert: units class identicalTo: each value.
		self assert: units asArray equals: each key asArray ].
	"a CompiledMethod is not bytes the plugin reads: it stays as it is (and the plugin refuses it)"
	self assert: (PCRE2Primitives units: Object >> #yourself) identicalTo: Object >> #yourself
]

{ #category : 'wrong arity' }
PCRE2PrimitiveContractTest >> primCompile: pattern mode: mode options: options context: contextWords [
	<primitive: 'primitiveCompile' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'wrong arity' }
PCRE2PrimitiveContractTest >> primErrorMessage [
	<primitive: 'primitiveErrorMessage' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'wrong arity' }
PCRE2PrimitiveContractTest >> primFree [
	<primitive: 'primitiveFree' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'wrong arity' }
PCRE2PrimitiveContractTest >> primFreeAll: extra [
	<primitive: 'primitiveFreeAll' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'wrong arity' }
PCRE2PrimitiveContractTest >> primInfo: extra [
	<primitive: 'primitiveInfo' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'wrong arity' }
PCRE2PrimitiveContractTest >> primNameTable: handle [
	<primitive: 'primitiveNameTable' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'wrong arity' }
PCRE2PrimitiveContractTest >> primScan: handle subject: subject from: start options: options limits: limits max: max [
	<primitive: 'primitiveScan' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'wrong arity' }
PCRE2PrimitiveContractTest >> primSetBudgetsCompiled: compiled [
	<primitive: 'primitiveSetBudgets' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'wrong arity' }
PCRE2PrimitiveContractTest >> primStatistics: extra [
	<primitive: 'primitiveStatistics' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'wrong arity' }
PCRE2PrimitiveContractTest >> primSubstitute: handle subject: subject replacement: replacement options: options limits: limits into: dest [
	<primitive: 'primitiveSubstitute' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'wrong arity' }
PCRE2PrimitiveContractTest >> primUtf8Count: bytes from: start [
	<primitive: 'primitiveUtf8Count' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'wrong arity' }
PCRE2PrimitiveContractTest >> primUtf8Skip: bytes from: start [
	<primitive: 'primitiveUtf8Skip' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]
