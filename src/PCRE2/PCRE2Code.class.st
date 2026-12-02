"
I am one compiled code of a `PCRE2Regex` in the `PCRE2Plugin`: its `handle` (a SmallInteger naming a slot of the plugin's table of C memory), its `mode` (0 latin1, 1 utf8, 2 wide, 3 utf32), its `variant` (`#search`, `#full` with ANCHORED and ENDANCHORED, `#anchored`), and the 16 `info` words of the compile (capture count, names, JIT status, flags...). I hold no buffer: each operation has its own (`PCRE2ScanOperation`).

I am live while my handle is set and the `session` and `epoch` of `PCRE2Primitives` are the ones I was compiled in: after an image restart or `PCRE2 releaseAll` my regex compiles its pattern again before calling the plugin.

When I am collected, my `PCRE2CodeFinalizer` (registered in `FinalizationRegistry default`, holding only my handle, session and epoch) frees my code in the plugin. `release` frees it at once and removes my entry from the registry, so that a later finalizer cannot free a slot the plugin reused.
"
Class {
	#name : 'PCRE2Code',
	#superclass : 'Object',
	#instVars : [
		'handle',
		'mode',
		'variant',
		'session',
		'epoch',
		'info',
		'finalizer'
	],
	#category : 'PCRE2-Backends',
	#package : 'PCRE2',
	#tag : 'Backends'
}

{ #category : 'instance creation' }
PCRE2Code class >> handle: anInteger mode: aMode variant: aSymbol info: infoWords [
	"A new code for the handle anInteger, whose finalization frees it"

	| code |
	code := self new
		        setHandle: anInteger
		        mode: aMode
		        variant: aSymbol
		        info: infoWords.
	FinalizationRegistry default add: code finalizer: code finalizer.
	^ code
]

{ #category : 'accessing' }
PCRE2Code >> captureCount [
	^ info at: 2
]

{ #category : 'accessing' }
PCRE2Code >> finalizer [
	^ finalizer
]

{ #category : 'accessing' }
PCRE2Code >> handle [
	^ handle
]

{ #category : 'accessing' }
PCRE2Code >> info [
	"The 16 info words of the compile (docs/PCRE2.md, primitiveCompile)"

	^ info
]

{ #category : 'testing' }
PCRE2Code >> isLive [
	"Whether my handle can be passed to the plugin: set, and of the current session and epoch"

	handle ifNil: [ ^ false ].
	^ session == PCRE2Primitives session and: [ epoch = PCRE2Primitives epoch ]
]

{ #category : 'testing' }
PCRE2Code >> isUtf [
	"Whether I match in a UTF mode (1 utf8, 3 utf32)"

	^ mode = 1 or: [ mode = 3 ]
]

{ #category : 'testing' }
PCRE2Code >> isWindowable [
	"Whether a search with me is cut into windows of start positions between time slices: only with JIT code and a pattern that allows them (no anchoring, \G, (*COMMIT), (*SKIP), FIRSTLINE...)"

	^ ((info at: 16) bitAnd: 1) = 1
]

{ #category : 'accessing' }
PCRE2Code >> jitStatus [
	"#jit (JIT code), #none (no JIT in the plugin: WebAssembly, or a native build with -DPCRE2_PLUGIN_JIT=OFF) or #interpreter (not asked for, refused, or no executable memory)"

	(info at: 7) = 0 ifTrue: [ ^ #jit ].
	(info at: 7) = 2 ifTrue: [ ^ #none ].
	^ #interpreter
]

{ #category : 'accessing' }
PCRE2Code >> mode [
	^ mode
]

{ #category : 'accessing' }
PCRE2Code >> nameCount [
	^ info at: 3
]

{ #category : 'accessing' }
PCRE2Code >> nameEntrySize [
	"In code units"

	^ info at: 4
]

{ #category : 'accessing' }
PCRE2Code >> pairs [
	"The offset pairs of a match: the capture count plus one"

	^ (info at: 2) + 1
]

{ #category : 'printing' }
PCRE2Code >> printOn: aStream [
	super printOn: aStream.
	aStream
		nextPut: $(;
		print: mode;
		space;
		print: variant;
		nextPutAll: (self isLive
				 ifTrue: [ ' live' ]
				 ifFalse: [ ' stale' ]);
		nextPut: $)
]

{ #category : 'lifecycle' }
PCRE2Code >> release [
	"Free my code in the plugin now (when it is of this session and epoch) and remove my finalization entry"

	handle ifNil: [ ^ self ].
	FinalizationRegistry default remove: self ifAbsent: [ nil ].
	finalizer finalize.
	handle := nil
]

{ #category : 'accessing' }
PCRE2Code >> session [
	^ session
]

{ #category : 'initialization' }
PCRE2Code >> setHandle: anInteger mode: aMode variant: aSymbol info: infoWords [
	handle := anInteger.
	mode := aMode.
	variant := aSymbol.
	info := infoWords.
	session := PCRE2Primitives session.
	epoch := PCRE2Primitives epoch.
	finalizer := PCRE2CodeFinalizer handle: anInteger
]

{ #category : 'accessing' }
PCRE2Code >> variant [
	^ variant
]

{ #category : 'accessing' }
PCRE2Code >> width [
	"8 or 32: the library of my mode"

	^ mode >= 2
		  ifTrue: [ 32 ]
		  ifFalse: [ 8 ]
]
