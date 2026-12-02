"
I test the life of compiled codes: `release` (and its finalization entry), finalization of collected regexes, a new session (the test hook `#session`), `PCRE2 releaseAll` and `PCRE2Primitives primFreeAll` (codes compiled again, transparently, a search going on from where it was), and the compiled budget.
"
Class {
	#name : 'PCRE2LifecycleTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'building suites' }
PCRE2LifecycleTest class >> engines [
	^ #( #any )
]

{ #category : 'helpers' }
PCRE2LifecycleTest >> liveHandles [
	^ PCRE2 statistics at: #liveHandles
]

{ #category : 'running' }
PCRE2LifecycleTest >> setUp [
	super setUp.
	self requirePlugin
]

{ #category : 'tests' }
PCRE2LifecycleTest >> testBudget [
	"A compiled budget that is used up: the compile collects garbage, tries again, then signals"

	| kept |
	[
	kept := PCRE2 compile: '(\w+)\d{3}[a-z]+'.
	PCRE2 budgetCompiled: 1 transient: 0.
	self should: [ PCRE2 compile: '\w+\d' ] raise: PCRE2Error.
	self assert: (kept search: 'abc123def') ] ensure: [ PCRE2 budgetCompiled: 0 transient: 0 ].
	self assert: ((PCRE2 compile: '\w+\d') search: 'a1')
]

{ #category : 'tests' }
PCRE2LifecycleTest >> testFinalization [
	| before |
	self collectGarbage.
	before := self liveHandles.
	1 to: 20 do: [ :i | (PCRE2 compile: 'x' , i printString) search: (self wide: 'x1') ].
	self assert: self liveHandles >= (before + 20).
	self collectGarbage.
	self assert: self liveHandles <= before
]

{ #category : 'tests' }
PCRE2LifecycleTest >> testFreeAllDuringASearch [
	"primFreeAll in the middle of matchesIn:do:: every match is delivered once, the search compiling again and resuming"

	| regex subject starts |
	regex := PCRE2 compile: 'a'.
	subject := String new: 10000 withAll: $a.
	starts := OrderedCollection new.
	regex matchesIn: subject do: [ :each |
		starts add: each start.
		(starts size = 10 or: [ starts size = 5000 ]) ifTrue: [ self assert: PCRE2Primitives primFreeAll >= 1 ] ].
	self assert: starts asArray equals: (1 to: 10000) asArray
]

{ #category : 'tests' }
PCRE2LifecycleTest >> testNewSession [
	"After a new session (an image restart) codes are compiled again before they are used"

	| regex old compiles |
	regex := PCRE2 compile: '\d+'.
	old := regex codeAt: 0 variant: #search.
	self assert: old isLive.
	compiles := PCRE2 statistics at: #compiles.
	PCRE2Primitives testHook: #session value: Object new.
	self deny: old isLive.
	self assert: (regex firstMatchIn: 'a12') string equals: '12'.
	self assert: (PCRE2 statistics at: #compiles) equals: compiles + 1.
	self deny: (regex codeAt: 0 variant: #search) == old.
	self assert: (regex codeAt: 0 variant: #search) isLive.
	"the stale code was released"
	self assert: old handle isNil
]

{ #category : 'tests' }
PCRE2LifecycleTest >> testRelease [
	| regex code handle |
	regex := PCRE2 compile: '\d+'.
	code := regex codeAt: 0 variant: #search.
	handle := code handle.
	regex release.
	self assert: code handle isNil.
	self deny: code isLive.
	"its finalization entry is gone, and the plugin freed it"
	self assert: (FinalizationRegistry default remove: code ifAbsent: [ #absent ]) equals: #absent.
	self deny: (PCRE2Primitives primFree: handle).
	self assert: (regex codes allSatisfy: [ :each | each isNil ]).
	"the regex compiles again"
	self assert: (regex search: 'a1').
	code release.
	code release
]

{ #category : 'tests' }
PCRE2LifecycleTest >> testReleaseAll [
	| regex code compiles |
	regex := PCRE2 compile: '\d+'.
	code := regex codeAt: 0 variant: #search.
	compiles := PCRE2 statistics at: #compiles.
	self assert: PCRE2 releaseAll >= 1.
	self deny: code isLive.
	self assert: self liveHandles equals: 0.
	self assert: (regex firstMatchIn: 'a12') string equals: '12'.
	self assert: (PCRE2 statistics at: #compiles) equals: compiles + 1.
	"a freed handle in the plugin: compiled again, transparently"
	PCRE2Primitives primFreeAll.
	self assert: (regex firstMatchIn: 'a12') string equals: '12'.
	self assert: (PCRE2 statistics at: #compiles) equals: compiles + 2
]

{ #category : 'helpers' }
PCRE2LifecycleTest >> collectGarbage [
	"Collect garbage and let the finalization process run"

	3 timesRepeat: [
		Smalltalk garbageCollect.
		(Delay forMilliseconds: 20) wait ]
]
