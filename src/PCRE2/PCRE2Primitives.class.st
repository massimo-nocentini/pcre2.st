"
I am the binding of the `PCRE2Plugin` of the VM, on my class side only (`docs/PCRE2.md` of `massimo-nocentini/pharo-vm`, section Primitive contract, is the contract; `plugins/PCRE2Plugin/README.md` is its summary).

The twelve primitives are `primInfo`, `primStatistics`, `primCompile:...`, `primScan:...`, `primSubstitute:...`, `primFree:`, `primFreeAll`, `primNameTable:into:`, `primErrorMessage:`, `primUtf8Count:from:to:`, `primUtf8Skip:from:count:` and `primSetBudgetsCompiled:transient:`. A failed primitive answers a `PCRE2Failure` (its error code); without the module `primInfo` answers nil. PCRE2's outcomes (no match, compile errors, limits, UTF errors) are answers, never failures: a failure is a bug of the caller.

The plugin is used only when it speaks my protocol (`pluginInfo`, asked once per session); `ensureAvailable` signals `PCRE2Unavailable` otherwise.

## The classes of the arguments

Every argument must be of the exact class the image passes (no subclass), or the primitive fails with `#'bad argument'` and writes nothing: a pattern, a subject or a replacement is a `ByteString`, `ByteSymbol` or `ByteArray` (8-bit units) or a `WideString` or `WideSymbol` (32-bit units); the context, limits, info, scan buffer and substitution state are `WordArray`s; a substitution's destination is a `ByteString` or `ByteArray` for an 8-bit code, a `WideString` for a 32-bit one; the name table's destination and the bytes of `primUtf8Count:from:to:` and `primUtf8Skip:from:count:` are `ByteArray`s; handles, modes, options, offsets, counts and budgets are SmallIntegers. `units:` turns any other String or bytes object (a subclass of `ByteString`, `WideString` or `ByteArray`, another String) into a copy of one of these classes, keeping its width: every pattern, subject and replacement of a regex goes through it (a search tests the common classes first, without a send).

## Sessions and epochs

A compiled pattern is a handle into a table of C memory that lives as long as the plugin is loaded. `session` is the session the handles belong to and `epoch` counts the calls of `freeAll`, which make every handle stale: a `PCRE2Code` of another session or epoch is compiled again before it is used, without a round trip with a stale handle.

## Test hooks

`testHook:value:`, nil removes one, `clearTestHooks` removes all; each forgets `pluginInfo`:

- `#pluginMissing` (true: behave as if the module were absent);
- `#protocol` (an Integer: pretend the plugin answered this protocol);
- `#noJit` (true: every compile asks for no JIT code and every scan or substitution for PCRE2's interpreter);
- `#session` (any object: pretend that it is the session, so that every code compiled before is compiled again).
"
Class {
	#name : 'PCRE2Primitives',
	#superclass : 'Object',
	#classVars : [
		'Epoch',
		'PluginInfo',
		'SessionToken',
		'TestHooks'
	],
	#category : 'PCRE2-Backends',
	#package : 'PCRE2',
	#tag : 'Backends'
}

{ #category : 'testing' }
PCRE2Primitives class >> clearTestHooks [
	"Remove every test hook"

	TestHooks := nil.
	SessionToken := nil
]

{ #category : 'plugin' }
PCRE2Primitives class >> ensureAvailable [
	"Signal PCRE2Unavailable unless the VM has a PCRE2Plugin of my protocol"

	self pluginInfo ifNil: [ ^ self signalUnavailable ]
]

{ #category : 'sessions' }
PCRE2Primitives class >> epoch [
	"The number of freeAll since the image started: a handle of another epoch is stale"

	^ Epoch ifNil: [ Epoch := 0 ]
]

{ #category : 'plugin' }
PCRE2Primitives class >> errorMessage: anInteger [
	"PCRE2's message for a compile or match error code, or nil (unknown code, or no plugin)"

	| answer |
	self isAvailable ifFalse: [ ^ nil ].
	answer := self primErrorMessage: anInteger.
	^ answer pcre2Failed
		  ifTrue: [ nil ]
		  ifFalse: [ answer ]
]

{ #category : 'sessions' }
PCRE2Primitives class >> freeAll [
	"Free every compiled code of the plugin (primFreeAll) and start a new epoch; answer the number of codes freed (0 without the plugin)"

	| answer |
	self isAvailable ifFalse: [ ^ 0 ].
	Epoch := self epoch + 1.
	answer := self primFreeAll.
	answer pcre2Failed ifTrue: [ ^ answer signal ].
	^ answer
]

{ #category : 'plugin' }
PCRE2Primitives class >> isAvailable [
	"Whether the VM has a PCRE2Plugin of my protocol"

	^ self pluginInfo notNil
]

{ #category : 'plugin' }
PCRE2Primitives class >> jitState [
	"The JIT state of the plugin: 0 works, 1 no executable memory, 2 not built (WebAssembly), 3 disabled by PHARO_PCRE2_NO_JIT; nil without the plugin"

	^ self pluginInfo ifNotNil: [ :info | info at: 5 ]
]

{ #category : 'testing' }
PCRE2Primitives class >> noJit [
	"Whether the test hook #noJit forces PCRE2's interpreter"

	^ (self testHook: #noJit) == true
]

{ #category : 'plugin' }
PCRE2Primitives class >> platform [
	"'native' or 'emscripten', or nil without the plugin"

	^ self pluginInfo ifNotNil: [ :info | info at: 4 ]
]

{ #category : 'plugin' }
PCRE2Primitives class >> pluginInfo [
	"The answer of primitiveInfo (19 slots, docs/PCRE2.md) as it was when first asked in this session, or nil when the module is missing or speaks another protocol"

	^ self sessionMemo first
]

{ #category : 'primitives' }
PCRE2Primitives class >> primCompile: pattern mode: mode options: options context: contextWords info: infoWords [
	"A handle (a SmallInteger of at least 2 raisedTo: 56), or a status: 1 over budget, 2 table full, 3 not representable, PCRE2's compile error 101 to 220, or a negative UTF code; infoWords (16 words) is written.  Or a PCRE2Failure"

	<primitive: 'primitiveCompile' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'primitives' }
PCRE2Primitives class >> primErrorMessage: code [
	"A new ByteString with PCRE2's message for the error code, nil for a code PCRE2 does not know, or a PCRE2Failure"

	<primitive: 'primitiveErrorMessage' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'primitives' }
PCRE2Primitives class >> primFree: handle [
	"true when a live code was freed, false otherwise; or a PCRE2Failure"

	<primitive: 'primitiveFree' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'primitives' }
PCRE2Primitives class >> primFreeAll [
	"The number of codes freed: every handle becomes stale; or a PCRE2Failure"

	<primitive: 'primitiveFreeAll' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'primitives' }
PCRE2Primitives class >> primInfo [
	"{ protocol. plugin version. PCRE2 version. platform. JIT state. JIT target. Unicode version. LINK_SIZE. match limit. depth limit. heap limit (KiB). time slice (ms). JIT stack maximum (KiB). maximum pattern length. compiled budget. transient budget. maximum handles. parentheses nesting cap. compile stack guard (KiB) }, or nil without the plugin"

	<primitive: 'primitiveInfo' module: 'PCRE2Plugin' error: ec>
	^ nil
]

{ #category : 'primitives' }
PCRE2Primitives class >> primNameTable: handle into: aByteArray [
	"The number of bytes of PCRE2's name table of the code written into aByteArray, or a PCRE2Failure"

	<primitive: 'primitiveNameTable' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'primitives' }
PCRE2Primitives class >> primScan: handle subject: subject from: start options: matchOptions limits: limitsWords max: maxMatches into: buffer [
	"0 END, 1 FULL, 2 INCOMPLETE, or a negative PCRE2 code; the header of buffer (12 words) and its records are written.  Or a PCRE2Failure"

	<primitive: 'primitiveScan' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'primitives' }
PCRE2Primitives class >> primSetBudgetsCompiled: compiledBytes transient: transientBytes [
	"Set the compiled and transient budgets of the plugin (0: the default; clamped to the caps): true, or a PCRE2Failure"

	<primitive: 'primitiveSetBudgets' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'primitives' }
PCRE2Primitives class >> primStatistics [
	"The 20 counters of the plugin (statisticsKeys), or a PCRE2Failure"

	<primitive: 'primitiveStatistics' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'primitives' }
PCRE2Primitives class >> primSubstitute: handle subject: subject replacement: replacement options: options limits: limitsWords into: dest state: stateWords [
	"0 END, 1 OVERFLOW, 2 INCOMPLETE, or a negative PCRE2 code; dest and stateWords (12 words) are written.  Or a PCRE2Failure"

	<primitive: 'primitiveSubstitute' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'primitives' }
PCRE2Primitives class >> primUtf8Count: bytes from: start to: stop [
	"The number of UTF-8 characters of bytes from the 0-based offset start to stop (excluded), or a PCRE2Failure: valid sequences, and each byte that does not start one (PCRE2Utf8 class>>decode: makes it U+FFFD)"

	<primitive: 'primitiveUtf8Count' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'primitives' }
PCRE2Primitives class >> primUtf8Skip: bytes from: start count: count [
	"The 0-based byte offset after skipping count UTF-8 characters (as primUtf8Count:from:to: counts them) of bytes from the 0-based offset start (it stops at the end), or a PCRE2Failure"

	<primitive: 'primitiveUtf8Skip' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : 'plugin' }
PCRE2Primitives class >> protocol [
	"The protocol of the plugin I speak (slot 1 of primitiveInfo)"

	^ 1
]

{ #category : 'sessions' }
PCRE2Primitives class >> session [
	"The session the handles of the plugin belong to: Smalltalk session, or the object of the test hook #session"

	^ (self testHook: #session) ifNil: [ Smalltalk session ]
]

{ #category : 'plugin' }
PCRE2Primitives class >> sessionMemo [
	"{ pluginInfo or nil. the protocol the plugin answered, or nil without the module }, asked once per session; a new session or a test hook forgets it"

	SessionToken == Smalltalk session ifFalse: [
		| info protocol |
		info := (self testHook: #pluginMissing) == true
			        ifTrue: [ nil ]
			        ifFalse: [ self primInfo ].
		protocol := (info isArray and: [ info notEmpty ])
			            ifTrue: [ (self testHook: #protocol) ifNil: [ info first ] ]
			            ifFalse: [ nil ].
		PluginInfo := {
			              (protocol = self protocol
				               ifTrue: [ info ]
				               ifFalse: [ nil ]).
			              protocol }.
		SessionToken := Smalltalk session ].
	^ PluginInfo
]

{ #category : 'errors' }
PCRE2Primitives class >> signalUnavailable [
	"Signal that the VM has no usable PCRE2Plugin: none, or one of another protocol"

	| protocol |
	protocol := self sessionMemo at: 2.
	(protocol notNil and: [ protocol ~= self protocol ]) ifTrue: [
		^ PCRE2Unavailable signalProtocol: protocol expected: self protocol ].
	^ PCRE2Unavailable new signal
]

{ #category : 'plugin' }
PCRE2Primitives class >> statisticsKeys [
	"The names of the 20 counters of primStatistics, in their order"

	^ #( #liveHandles #liveCompiledBytes #liveJitBytes #transientLiveBytes #transientPeakBytes #compiles #compileErrors #codesWithJit #jitCompileFailures #calls #matches #jitStackRetries #interpreterFallbacks #widenedSubjects #incompleteAnswers #budgetRefusals #handlesFreed #staleLookups #windowRetries #pluginBugs )
]

{ #category : 'converting' }
PCRE2Primitives class >> units: aStringOrBytes [
	"aStringOrBytes as the primitives take a pattern, a subject or a replacement: itself when it is a ByteString, a WideString, a ByteArray, a ByteSymbol or a WideSymbol (the classes the plugin accepts, exactly), else a new object with the same units: a WideString for a String of 32-bit units (a subclass of WideString) or with a character above 255, a ByteString for another String (a subclass of ByteString), a ByteArray for a subclass of ByteArray of pure bytes; anything else (a CompiledMethod) as it is, which the plugin refuses"

	| class |
	class := aStringOrBytes class.
	(class == ByteString or: [ class == WideString or: [ class == ByteArray or: [ class == ByteSymbol or: [ class == WideSymbol ] ] ] ]) ifTrue: [ ^ aStringOrBytes ].
	aStringOrBytes isString ifTrue: [
		^ (aStringOrBytes isWideString or: [ aStringOrBytes isOctetString not ])
			  ifTrue: [ WideString withAll: aStringOrBytes ]
			  ifFalse: [ ByteString withAll: aStringOrBytes ] ].
	^ ((aStringOrBytes isKindOf: ByteArray) and: [ class instSpec between: 16 and: 23 ])
		  ifTrue: [ ByteArray withAll: aStringOrBytes ]
		  ifFalse: [ aStringOrBytes ]
]

{ #category : 'testing' }
PCRE2Primitives class >> testHook: aSymbol [
	"The value of the test hook aSymbol, or nil"

	^ TestHooks ifNotNil: [ :hooks | hooks at: aSymbol ifAbsent: [ nil ] ]
]

{ #category : 'testing' }
PCRE2Primitives class >> testHook: aSymbol value: anObject [
	"Set the test hook aSymbol (nil removes it): #pluginMissing, #protocol, #noJit or #session (see my comment); pluginInfo is asked again"

	(#( #pluginMissing #protocol #noJit #session ) includes: aSymbol) ifFalse: [
		^ PCRE2ArgumentError signal: 'no test hook ' , aSymbol printString ].
	TestHooks ifNil: [ TestHooks := Dictionary new ].
	anObject
		ifNil: [ TestHooks removeKey: aSymbol ifAbsent: [ nil ] ]
		ifNotNil: [ TestHooks at: aSymbol put: anObject ].
	TestHooks isEmpty ifTrue: [ TestHooks := nil ].
	SessionToken := nil
]
