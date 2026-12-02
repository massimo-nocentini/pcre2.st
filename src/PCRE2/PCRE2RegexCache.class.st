"
I am the cache of compiled regexes of the String conveniences (`'a1b22' pcre2AllRangesOf: '\d+'`, `pcre2Search:`, `pcre2Substitute:with:`...): the last 64 patterns used, each with its options, so that a pattern given as a String is compiled once and not at every call.

- The key is the pattern's characters (a ByteString and an equal WideString or Symbol are one key) and the `PCRE2Options`; `regexFor:options:` answers the cached `PCRE2Regex`, or compiles it (signalling `PCRE2CompileError` or `PCRE2Unavailable` as `PCRE2 compile:options:` does) and keeps it, forgetting the one used longest ago when there are 64.
- Every access holds my `Mutex`, so processes can share me, but the compile of a missing pattern runs outside it: a `PCRE2CompileError` (a typo) or `PCRE2Unavailable` runs its handlers, or opens a debugger, without blocking the conveniences of the other processes. When two processes compile the same pattern at once, the regex kept first is the one both get, and the other is left to the garbage collector. A regex is safe to share: each search has its own buffer (`PCRE2ScanOperation`).
- I am emptied at a new session (`PCRE2Primitives session`) and by `PCRE2 releaseAll`. A regex I forget is not released at once (a search may still use it): its codes are freed when it is collected.
"
Class {
	#name : 'PCRE2RegexCache',
	#superclass : 'Object',
	#instVars : [
		'mutex',
		'entries',
		'order',
		'session',
		'capacity'
	],
	#classVars : [
		'Default'
	],
	#category : 'PCRE2-Backends',
	#package : 'PCRE2',
	#tag : 'Backends'
}

{ #category : 'accessing' }
PCRE2RegexCache class >> default [
	"The cache of the String conveniences"

	^ Default ifNil: [ Default := self new ]
]

{ #category : 'accessing' }
PCRE2RegexCache >> capacity [
	"The number of regexes I keep"

	^ capacity
]

{ #category : 'accessing' }
PCRE2RegexCache >> capacity: anInteger [
	(anInteger isInteger and: [ anInteger >= 1 ]) ifFalse: [ ^ PCRE2ArgumentError signal: 'a capacity is a positive Integer' ].
	mutex critical: [
		capacity := anInteger.
		[ order size > capacity ] whileTrue: [ entries removeKey: order removeFirst ] ]
]

{ #category : 'private' }
PCRE2RegexCache >> checkSession [
	"Forget everything at a new session: the codes of the regexes belong to the old one"

	session == PCRE2Primitives session ifFalse: [
		entries := Dictionary new.
		order := OrderedCollection new.
		session := PCRE2Primitives session ]
]

{ #category : 'initialization' }
PCRE2RegexCache >> empty [
	"Forget every regex"

	mutex critical: [
		entries := Dictionary new.
		order := OrderedCollection new ]
]

{ #category : 'testing' }
PCRE2RegexCache >> includes: aPattern options: aPCRE2Options [
	"Whether I hold a regex of aPattern with aPCRE2Options"

	^ mutex critical: [
		  self checkSession.
		  entries includesKey: (self keyFor: aPattern options: aPCRE2Options) ]
]

{ #category : 'initialization' }
PCRE2RegexCache >> initialize [
	super initialize.
	mutex := Mutex new.
	capacity := 64.
	entries := Dictionary new.
	order := OrderedCollection new.
	session := PCRE2Primitives session
]

{ #category : 'private' }
PCRE2RegexCache >> keyFor: aPattern options: aPCRE2Options [
	"The pattern's characters (a String, whatever its width, or a ByteArray) and the options"

	| source |
	source := (aPattern isKindOf: Text)
		          ifTrue: [ aPattern string ]
		          ifFalse: [ aPattern ].
	source isSymbol ifTrue: [ source := source asString ].
	^ {
		  source.
		  aPCRE2Options }
]

{ #category : 'private' }
PCRE2RegexCache >> lookUp: aKey [
	"Under my Mutex: the regex of aKey, now the one used last, or nil"

	| regex |
	self checkSession.
	regex := entries at: aKey ifAbsent: [ ^ nil ].
	order remove: aKey.
	order addLast: aKey.
	^ regex
]

{ #category : 'accessing' }
PCRE2RegexCache >> regexFor: aPattern options: aPCRE2Options [
	"The regex of aPattern with aPCRE2Options: the one I hold, or a new one I keep.  The compile runs outside my Mutex, so that the error it may signal is handled, or debugged, without holding me"

	| regex key |
	regex := mutex critical: [ self lookUp: (self keyFor: aPattern options: aPCRE2Options) ].
	regex ifNotNil: [ ^ regex ].
	regex := PCRE2 compile: aPattern options: aPCRE2Options.
	key := self keyFor: regex pattern options: regex options.
	^ mutex critical: [
		  (self lookUp: key) ifNil: [
			  entries at: key put: regex.
			  order addLast: key.
			  order size > capacity ifTrue: [ entries removeKey: order removeFirst ].
			  regex ] ]
]

{ #category : 'accessing' }
PCRE2RegexCache >> size [
	"The number of regexes I hold"

	^ mutex critical: [
		  self checkSession.
		  entries size ]
]
