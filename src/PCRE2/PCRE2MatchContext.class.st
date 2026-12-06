"
I am the limits of a search, as PCRE2's match context, plus the time slices of the plugin and a timeout of my own. A nil limit is the plugin's default (`PCRE2 pluginInfo at: #defaults`).

- `matchLimit:` the calls of PCRE2's internal match function per start position (default 10,000,000). With the JIT it also sizes the windows of a search (at most `matchLimit // 1000` start positions each, docs/PCRE2.md), so a small limit makes them small and slow: over 64 MiB without a match, 61 ms with 100,000 (`strict`), 0.59 s with 10,000 and 5.5 s with 1,000, against 5 to 7 ms with the default; keep it at 100,000 or more and bound the time with `timeout:` instead;
- `depthLimit:` the backtracking depth (the JIT ignores it);
- `heapLimit:` in KiB, the heap PCRE2's interpreter may use for backtracking (default 256 MiB natively, 16 MiB on WebAssembly);
- `jitStackLimit:` in KiB, the largest JIT stack (default 8 MiB);
- `timeSlice:` in milliseconds (default 50 natively, 20 on WebAssembly; 0: no slices): a call of the plugin ends after its slice, between matches, and with the JIT also between windows of start positions, so that a long search lets other processes run; with the interpreter (WebAssembly always, `PHARO_PCRE2_NO_JIT`, `useJit: false`, no JIT code) only between matches, so a long stretch without a match is one call that the slice does not cut;
- `timeout:` a Duration or nil: the search signals `PCRE2MatchTimeout` when it has spent longer in the plugin (the sum of the time of its calls: a block of `matchesIn:do:` and the other processes that run between two calls do not count), checked between the calls of the plugin (so, with the interpreter, not within a stretch without a match);
- `useJit:` false asks for PCRE2's interpreter even where the regex has JIT code.

The bound of one call of the plugin is about the time slice plus the time of one start position at the match limit with the JIT; with the interpreter (WebAssembly, `PHARO_PCRE2_NO_JIT`, `useJit: false`, no JIT code) a search is cut only between matches, so a call without a match is bounded only by the subject's length times one start position at the match limit (docs/PCRE2.md, Blocking and time slices). `strict` (match limit 100,000, heap limit 4,096 KiB, timeout 1 second) is for untrusted patterns or subjects; on WebAssembly keep untrusted subjects short too.
"
Class {
	#name : 'PCRE2MatchContext',
	#superclass : 'Object',
	#instVars : [
		'matchLimit',
		'depthLimit',
		'heapLimit',
		'jitStackLimit',
		'timeSlice',
		'timeout',
		'useJit',
		'callout'
	],
	#category : 'PCRE2-Core',
	#package : 'PCRE2',
	#tag : 'Core'
}

{ #category : 'instance creation' }
PCRE2MatchContext class >> default [
	"The defaults of the plugin"

	^ self new
]

{ #category : 'instance creation' }
PCRE2MatchContext class >> strict [
	"Low limits for untrusted patterns or subjects: match limit 100,000, heap limit 4,096 KiB, timeout 1 second"

	^ self new
		  matchLimit: 100000;
		  heapLimit: 4096;
		  timeout: 1 second;
		  yourself
]

{ #category : 'accessing' }
PCRE2MatchContext >> callout [
	"The block that PCRE2's callouts ask (the group Callouts: callout:), or nil: then PCRE2 skips them"

	^ callout
]

{ #category : 'comparing' }
PCRE2MatchContext >> = anObject [
	self == anObject ifTrue: [ ^ true ].
	self class = anObject class ifFalse: [ ^ false ].
	^ self fields = anObject fields
]

{ #category : 'accessing' }
PCRE2MatchContext >> depthLimit [
	^ depthLimit
]

{ #category : 'accessing' }
PCRE2MatchContext >> depthLimit: anInteger [
	depthLimit := self limit: anInteger named: 'depthLimit'
]

{ #category : 'private' }
PCRE2MatchContext >> fields [
	^ {
		  matchLimit.
		  depthLimit.
		  heapLimit.
		  jitStackLimit.
		  timeSlice.
		  timeout.
		  useJit.
		  callout }
]

{ #category : 'comparing' }
PCRE2MatchContext >> hash [
	^ self fields hash
]

{ #category : 'accessing' }
PCRE2MatchContext >> heapLimit [
	"In KiB"

	^ heapLimit
]

{ #category : 'accessing' }
PCRE2MatchContext >> heapLimit: anInteger [
	heapLimit := self limit: anInteger named: 'heapLimit'
]

{ #category : 'accessing' }
PCRE2MatchContext >> jitStackLimit [
	"In KiB"

	^ jitStackLimit
]

{ #category : 'accessing' }
PCRE2MatchContext >> jitStackLimit: anInteger [
	jitStackLimit := self limit: anInteger named: 'jitStackLimit'
]

{ #category : 'private' }
PCRE2MatchContext >> limit: anInteger named: aString [
	"anInteger when it is nil (the default) or from 1 to 16rFFFFFFFF"

	anInteger ifNil: [ ^ nil ].
	(anInteger isInteger and: [ anInteger between: 1 and: 16rFFFFFFFF ]) ifFalse: [
		^ PCRE2ArgumentError signal: aString , ' is nil or an Integer from 1 to 16rFFFFFFFF, not ' , anInteger printString ].
	^ anInteger
]

{ #category : 'private' }
PCRE2MatchContext >> limitsWords [
	"The 8 limit words of primitiveScan and primitiveSubstitute (a new WordArray): match, depth and heap limits, time slice, JIT stack limit, flags (bit0 no JIT), 0, 0"

	^ (WordArray new: 8)
		  at: 1 put: (matchLimit ifNil: [ 0 ]);
		  at: 2 put: (depthLimit ifNil: [ 0 ]);
		  at: 3 put: (heapLimit ifNil: [ 0 ]);
		  at: 4 put: (timeSlice ifNil: [ 16rFFFFFFFF ]);
		  at: 5 put: (jitStackLimit ifNil: [ 0 ]);
		  at: 6 put: (self usesJit
				   ifTrue: [ 0 ]
				   ifFalse: [ 1 ]);
		  yourself
]

{ #category : 'accessing' }
PCRE2MatchContext >> matchLimit [
	^ matchLimit
]

{ #category : 'accessing' }
PCRE2MatchContext >> matchLimit: anInteger [
	matchLimit := self limit: anInteger named: 'matchLimit'
]

{ #category : 'printing' }
PCRE2MatchContext >> printOn: aStream [
	super printOn: aStream.
	aStream nextPut: $(.
	#( #matchLimit #depthLimit #heapLimit #jitStackLimit #timeSlice #timeout #useJit #callout ) with: self fields do: [ :name :value |
		value ifNotNil: [
			aStream
				nextPutAll: name;
				nextPutAll: ': ';
				print: value;
				space ] ].
	aStream nextPut: $)
]

{ #category : 'accessing' }
PCRE2MatchContext >> timeSlice [
	"In milliseconds; 0: no slices; nil: the plugin's default"

	^ timeSlice
]

{ #category : 'accessing' }
PCRE2MatchContext >> timeSlice: anInteger [
	anInteger ifNil: [ ^ timeSlice := nil ].
	(anInteger isInteger and: [ anInteger between: 0 and: 16rFFFFFFFE ]) ifFalse: [
		^ PCRE2ArgumentError signal: 'timeSlice is nil or an Integer from 0 to 16rFFFFFFFE, not ' , anInteger printString ].
	timeSlice := anInteger
]

{ #category : 'accessing' }
PCRE2MatchContext >> timeout [
	"A Duration, or nil"

	^ timeout
]

{ #category : 'accessing' }
PCRE2MatchContext >> timeout: aDuration [
	(aDuration isNil or: [ aDuration isKindOf: Duration ]) ifFalse: [
		^ PCRE2ArgumentError signal: 'timeout is nil or a Duration, not ' , aDuration printString ].
	timeout := aDuration
]

{ #category : 'accessing' }
PCRE2MatchContext >> useJit [
	"true, false, or nil (true)"

	^ useJit
]

{ #category : 'accessing' }
PCRE2MatchContext >> useJit: aBoolean [
	(#( true false nil ) includes: aBoolean) ifFalse: [ ^ PCRE2ArgumentError signal: 'useJit is a Boolean' ].
	useJit := aBoolean
]

{ #category : 'testing' }
PCRE2MatchContext >> usesJit [
	"Whether a search may run JIT code: not when useJit is false or the test hook #noJit is set"

	PCRE2Primitives noJit ifTrue: [ ^ false ].
	^ useJit ~~ false
]
