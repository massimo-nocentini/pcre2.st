"
I test what PCRE2 does without the plugin: with the test hook `#pluginMissing` (or on a VM that has no `PCRE2Plugin`) everything that needs the plugin signals `PCRE2Unavailable` before anything is touched (also the searches, substitutions and splits of a regex compiled before, the String conveniences, and before the arguments are checked), and the rest works (options, match contexts, `escape:`, UTF-8 wrappers); with the test hook `#protocol`, a plugin of another protocol is refused. I need no plugin.
"
Class {
	#name : 'PCRE2UnavailableTest',
	#superclass : 'PCRE2TestCase',
	#instVars : [
		'regex'
	],
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'building suites' }
PCRE2UnavailableTest class >> engines [
	^ #( #any )
]

{ #category : 'helpers' }
PCRE2UnavailableTest >> assertUnavailable: aBlock message: aString [
	| e |
	e := aBlock
		     on: PCRE2Unavailable
		     do: [ :ex | ex ].
	self assert: e class identicalTo: PCRE2Unavailable.
	self assert: e messageText equals: aString
]

{ #category : 'helpers' }
PCRE2UnavailableTest >> entryPoints [
	"Blocks of everything that needs the plugin"

	^ {
		  [ PCRE2 version ].
		  [ PCRE2 budgetCompiled: 0 transient: 0 ].
		  [ PCRE2Primitives ensureAvailable ].
		  [ PCRE2 compile: 'a' ].
		  [ PCRE2 compile: 42 ].
		  [ PCRE2 compile: 'a(' options: #( #caseless ) ].
		  [ PCRE2Regex pattern: 'a' options: PCRE2Options new ].
		  [ PCRE2 regexFor: 'a' ].
		  [ 'a' pcre2Search: 'a' ].
		  [ 'a' pcre2Split: ',' ].
		  [ 'a' asText pcre2Substitute: 'a' with: 'b' ].
		  [ 'a' pcre2Regex ] } , (regex
		   ifNil: [ #(  ) ]
		   ifNotNil: [ :re |
			   {
				   [ re search: 'a' ].
				   [ re matches: 'a' ].
				   [ re firstMatchIn: 'a' ].
				   [ re matchesIn: 'a' ].
				   [ re countIn: 'a' ].
				   [ re matchingRangesIn: 'a' ].
				   [ re isWindowable ].
				   [ re search: 42 ].
				   [ re copy: 'a' substituting: 'b' ].
				   [ re copy: 'a' translatingMatchesUsing: [ :m | 'b' ] ].
				   [ re split: 'a' ].
				   [ re search: #[ 97 ] pcre2Utf8 ] } ])
]

{ #category : 'running' }
PCRE2UnavailableTest >> setUp [
	super setUp.
	"a regex made while the plugin is there: its searches signal PCRE2Unavailable too once the plugin is hidden"
	PCRE2 isAvailable ifTrue: [ regex := PCRE2 compile: 'a' ]
]

{ #category : 'tests' }
PCRE2UnavailableTest >> testFailureOfAMissingModule [
	"A primitive whose module is missing fails with #'not found' (or no error code), which signals PCRE2Unavailable"

	| failure |
	PCRE2Primitives testHook: #pluginMissing value: true.
	self assert: (PCRE2Failure on: #'not found') isUnavailable.
	failure := PCRE2Failure on: nil.
	self assert: failure pcre2Failed.
	self assert: failure isUnavailable.
	self deny: failure isNotFound.
	PCRE2Primitives testHook: #pluginMissing value: nil.
	PCRE2 isAvailable ifTrue: [ self deny: (PCRE2Failure on: #'not found') isUnavailable ].
	self assertUnavailable: [ failure signal ] message: 'PCRE2Plugin not available'
]

{ #category : 'tests' }
PCRE2UnavailableTest >> testHooksAreCleared [
	| available |
	available := PCRE2 isAvailable.
	PCRE2Primitives testHook: #pluginMissing value: true.
	self deny: PCRE2 isAvailable.
	PCRE2Primitives testHook: #pluginMissing value: nil.
	self assert: PCRE2 isAvailable equals: available.
	PCRE2Primitives
		testHook: #pluginMissing value: true;
		testHook: #noJit value: true;
		testHook: #session value: Object new.
	PCRE2Primitives clearTestHooks.
	self assert: (PCRE2Primitives testHook: #pluginMissing) isNil.
	self assert: (PCRE2Primitives testHook: #noJit) isNil.
	self assert: (PCRE2Primitives testHook: #session) isNil.
	self assert: PCRE2Primitives session identicalTo: Smalltalk session.
	self assert: PCRE2 isAvailable equals: available.
	self should: [ PCRE2Primitives testHook: #unknown value: true ] raise: PCRE2ArgumentError
]

{ #category : 'tests' }
PCRE2UnavailableTest >> testOptionsWithoutThePlugin [
	"Options and match contexts need no plugin"

	| options context |
	PCRE2Primitives testHook: #pluginMissing value: true.
	options := PCRE2Options fromArray: #( #caseless #multiline ).
	self assert: options compileBits equals: 16r408.
	self assert: ((options contextWordsFor: 0) at: 1) equals: 5.
	context := PCRE2MatchContext strict.
	self assert: (context limitsWords at: 1) equals: 100000.
	self assert: (PCRE2 escape: 'a.b') equals: 'a\.b'.
	self assert: #[ 97 ] pcre2Utf8 bytes equals: #[ 97 ].
	self assert: PCRE2 defaultMatchContext class identicalTo: PCRE2MatchContext
]

{ #category : 'tests' }
PCRE2UnavailableTest >> testPluginMissing [
	| before |
	before := PCRE2 statistics.
	PCRE2Primitives testHook: #pluginMissing value: true.
	self deny: PCRE2 isAvailable.
	self deny: PCRE2 jitAvailable.
	self assert: PCRE2 pluginInfo isNil.
	self assert: PCRE2Primitives pluginInfo isNil.
	self assert: PCRE2Primitives platform isNil.
	self assert: PCRE2Primitives jitState isNil.
	self assert: PCRE2 statistics isNil.
	self assert: PCRE2 releaseAll equals: 0.
	self assert: (PCRE2Primitives errorMessage: 114) isNil.
	self entryPoints do: [ :each | self assertUnavailable: each message: 'PCRE2Plugin not available' ].
	"a PCRE2 error names its code without the plugin's messages"
	self assert: (PCRE2Error code: -47) messageText equals: 'PCRE2 error -47'.
	PCRE2Primitives testHook: #pluginMissing value: nil.
	"no call reached the plugin"
	before ifNotNil: [
		#( #compiles #calls ) do: [ :each | self assert: (PCRE2 statistics at: each) equals: (before at: each) ] ]
]

{ #category : 'tests' }
PCRE2UnavailableTest >> testProtocol [
	| available |
	available := PCRE2 isAvailable.
	PCRE2Primitives testHook: #protocol value: 2.
	self deny: PCRE2 isAvailable.
	self assert: PCRE2 pluginInfo isNil.
	self entryPoints do: [ :each |
		self assertUnavailable: each message: (available
				 ifTrue: [ 'PCRE2Plugin speaks protocol 2, not 1' ]
				 ifFalse: [ 'PCRE2Plugin not available' ]) ].
	PCRE2Primitives testHook: #protocol value: 1.
	self assert: PCRE2 isAvailable equals: available
]

{ #category : 'tests' }
PCRE2UnavailableTest >> testWithoutThePlugin [
	"On a VM without the PCRE2Plugin: what the primitives answer (on a VM with it, the same through the hook)"

	PCRE2Primitives primInfo
		ifNil: [
			"no module: the primitives fail, as unavailable"
			{
				[ PCRE2Primitives primStatistics ].
				[ PCRE2Primitives primFreeAll ].
				[ PCRE2Primitives primFree: 1 ].
				[ PCRE2Primitives primErrorMessage: 114 ].
				[ PCRE2Primitives primSetBudgetsCompiled: 0 transient: 0 ].
				[ PCRE2Primitives primUtf8Count: #[ 1 2 ] from: 0 to: 2 ].
				[ PCRE2Primitives primUtf8Skip: #[ 1 2 ] from: 0 count: 1 ].
				[ PCRE2Primitives primNameTable: 1 into: (ByteArray new: 8) ].
				[ PCRE2Primitives primCompile: 'a' mode: 0 options: 0 context: (WordArray new: 8) info: (WordArray new: 16) ].
				[ PCRE2Primitives primScan: 1 subject: 'a' from: 0 options: 0 limits: (WordArray new: 8) max: 1 into: (WordArray new: 14) ].
				[ PCRE2Primitives primSubstitute: 1 subject: 'a' replacement: 'b' options: 0 limits: (WordArray new: 8) into: (String new: 4) state: (WordArray new: 12) ] }
				do: [ :each | self assert: each value isUnavailable ] ]
		ifNotNil: [ PCRE2Primitives testHook: #pluginMissing value: true ].
	self deny: PCRE2 isAvailable.
	self assertUnavailable: [ PCRE2 version ] message: 'PCRE2Plugin not available'.
	self assert: PCRE2Options default ucp.
	self assert: PCRE2Options default newline equals: #anycrlf
]
