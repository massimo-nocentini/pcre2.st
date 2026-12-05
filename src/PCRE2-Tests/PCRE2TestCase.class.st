"
I am the abstract test of PCRE2. My subclasses run with `engine` `#jit` and `#interpreter` (`engines`): `#interpreter` sets the test hook `#noJit` of `PCRE2Primitives`, so that every compile asks for no JIT code and every search for PCRE2's interpreter; `#jit` skips where the JIT does not work (WebAssembly, `PHARO_PCRE2_NO_JIT`). A subclass whose tests do not depend on the engine answers `#( #any )`.

`requirePlugin` skips a test that needs the `PCRE2Plugin` when the VM has none (or it is hidden by the test hook `#pluginMissing`); `setUp` and `tearDown` remove every test hook. `isSmall` (WebAssembly) makes large inputs smaller.

`subclassInstance:` makes an instance of a subclass of `ByteString`, `WideString` or `ByteArray`, as a user may define one: one anonymous subclass of each, made once and kept in the class variable `Subclasses` (with a new anonymous class per call, collected soon after, a send such as `isWideString` to these instances now and then answered for another class in full runs on the Cog VM, 5 runs of 16 on 2026-12-05; one class each, kept, gave 48 green runs of 48).
"
Class {
	#name : 'PCRE2TestCase',
	#superclass : 'ParametrizedTestCase',
	#instVars : [
		'engine'
	],
	#classVars : [
		'Subclasses'
	],
	#category : 'PCRE2-Tests-Support',
	#package : 'PCRE2-Tests',
	#tag : 'Support'
}

{ #category : 'accessing' }
PCRE2TestCase class >> defaultTimeLimit [
	"The WebAssembly VMs run the large cases ten to forty times slower than the native ones"

	^ 2 minutes
]

{ #category : 'building suites' }
PCRE2TestCase class >> engines [
	"The engines my tests run with"

	^ #( #jit #interpreter )
]

{ #category : 'testing' }
PCRE2TestCase class >> isAbstract [
	^ self == PCRE2TestCase
]

{ #category : 'testing' }
PCRE2TestCase class >> isSmall [
	"Whether the inputs are the small ones: on WebAssembly, which the plugin tells"

	^ PCRE2Primitives platform = 'emscripten'
]

{ #category : 'building suites' }
PCRE2TestCase class >> testParameters [
	^ ParametrizedTestMatrix new
		  forSelector: #engine addOptions: self engines;
		  yourself
]

{ #category : 'helpers' }
PCRE2TestCase >> assertFailure: anAnswer is: aSymbol [
	"anAnswer is a PCRE2Failure with the error code aSymbol"

	self assert: anAnswer pcre2Failed description: [ 'the primitive answered ' , anAnswer printString , ', not ' , aSymbol ].
	self assert: anAnswer ec equals: aSymbol
]

{ #category : 'accessing' }
PCRE2TestCase >> engine [
	^ engine
]

{ #category : 'accessing' }
PCRE2TestCase >> engine: aSymbol [
	engine := aSymbol
]

{ #category : 'helpers' }
PCRE2TestCase >> random [
	"A Random with a fixed seed, so that a failure can be replayed"

	^ Random seed: 20261202
]

{ #category : 'helpers' }
PCRE2TestCase >> requirePlugin [
	"Skip the test unless the VM has a PCRE2Plugin of the protocol of PCRE2Primitives, and, for the engine #jit, a working JIT"

	PCRE2 isAvailable ifFalse: [ self skip: 'PCRE2Plugin not available' ].
	(engine = #jit and: [ PCRE2 jitAvailable not ]) ifTrue: [ self skip: 'the JIT of the PCRE2Plugin does not work here' ]
]

{ #category : 'running' }
PCRE2TestCase >> setUp [
	super setUp.
	PCRE2Primitives clearTestHooks.
	engine = #interpreter ifTrue: [ PCRE2Primitives testHook: #noJit value: true ]
]

{ #category : 'helpers' }
PCRE2TestCase >> size: anInteger [
	"The size of a large input: a tenth on WebAssembly"

	^ self class isSmall
		  ifTrue: [ anInteger // 10 ]
		  ifFalse: [ anInteger ]
]

{ #category : 'helpers' }
PCRE2TestCase >> subclassInstance: anObject [
	"A copy of anObject (a ByteString, a WideString, a ByteArray) whose class is an anonymous subclass of its class, as an instance of a subclass that a user defined; the subclass is made once and kept"

	| copy subclass |
	Subclasses ifNil: [ Subclasses := IdentityDictionary new ].
	subclass := Subclasses at: anObject class ifAbsentPut: [ anObject class newAnonymousSubclass ].
	copy := anObject copy.
	subclass adoptInstance: copy.
	^ copy
]

{ #category : 'helpers' }
PCRE2TestCase >> stringOf: codePoints [
	"The String of the code points codePoints: a ByteString when they all fit, else a WideString"

	| s |
	s := WideString new: codePoints size.
	codePoints doWithIndex: [ :each :i | s at: i put: (Character value: each) ].
	^ (codePoints allSatisfy: [ :each | each < 256 ])
		  ifTrue: [ s asByteString ]
		  ifFalse: [ s ]
]

{ #category : 'running' }
PCRE2TestCase >> tearDown [
	PCRE2Primitives clearTestHooks.
	super tearDown
]

{ #category : 'helpers' }
PCRE2TestCase >> wide: aString [
	"aString as a WideString, even when it is Latin-1"

	| s |
	s := WideString new: aString size.
	aString doWithIndex: [ :each :i | s at: i put: each ].
	^ s
]
