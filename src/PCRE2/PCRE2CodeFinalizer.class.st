"
I free a compiled code in the `PCRE2Plugin` when its `PCRE2Code` is collected (`FinalizationRegistry default` sends me `finalize`), or when it is released. I hold only the SmallInteger `handle`, the session (`Smalltalk session`) and the epoch of `PCRE2Primitives` of the compile, never the code or its regex.

I free nothing after an image restart (the plugin was loaded again: the handle names nothing) or after `PCRE2 releaseAll` (a new epoch: the plugin freed every code), and I free at most once.
"
Class {
	#name : 'PCRE2CodeFinalizer',
	#superclass : 'Object',
	#instVars : [
		'handle',
		'session',
		'epoch'
	],
	#category : 'PCRE2-Backends',
	#package : 'PCRE2',
	#tag : 'Backends'
}

{ #category : 'instance creation' }
PCRE2CodeFinalizer class >> handle: anInteger [
	^ self new setHandle: anInteger
]

{ #category : 'finalization' }
PCRE2CodeFinalizer >> finalize [
	"Free the code, once, when it belongs to this session and epoch"

	| h |
	h := handle.
	handle := nil.
	h ifNil: [ ^ self ].
	(session == Smalltalk session and: [ epoch = PCRE2Primitives epoch and: [ PCRE2Primitives isAvailable ] ]) ifTrue: [
		PCRE2Primitives primFree: h ]
]

{ #category : 'accessing' }
PCRE2CodeFinalizer >> handle [
	^ handle
]

{ #category : 'initialization' }
PCRE2CodeFinalizer >> setHandle: anInteger [
	handle := anInteger.
	session := Smalltalk session.
	epoch := PCRE2Primitives epoch
]
