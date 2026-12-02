"
I am the error code of a failed primitive of the `PCRE2Plugin` (`ec`: a Symbol such as `#'bad argument'`, `#'bad index'`, `#'not found'`, `#'no modification'` or `#'bad number of arguments'`). A missing module also fails with `#'not found'` (or no error code): `isUnavailable` tells it apart from a stale handle with `PCRE2Primitives isAvailable`.

A primitive of the plugin fails only on misuse (wrong argument kinds or counts, numbers out of range, a stale handle, a read-only or aliased destination); PCRE2's outcomes are answers. So a failure is a bug of pcre2.st, which `signal` turns into a `PCRE2InternalError`, except:

- `#'not found'`: the handle is stale (`PCRE2 releaseAll`, `PCRE2Primitives primFreeAll`, or another process freed the code); the drivers compile the pattern again and resume;
- `#'insufficient object memory'`: the stock `OutOfMemory`;
- no module: `PCRE2Unavailable`.
"
Class {
	#name : 'PCRE2Failure',
	#superclass : 'Object',
	#instVars : [
		'ec'
	],
	#category : 'PCRE2-Backends',
	#package : 'PCRE2',
	#tag : 'Backends'
}

{ #category : 'instance creation' }
PCRE2Failure class >> on: errorCode [
	"The error code of a failed primitive of the plugin (nil when the module is missing)"

	^ self new
		  ec: errorCode;
		  yourself
]

{ #category : 'accessing' }
PCRE2Failure >> ec [
	^ ec
]

{ #category : 'accessing' }
PCRE2Failure >> ec: errorCode [
	ec := errorCode
]

{ #category : 'testing' }
PCRE2Failure >> isNoMemory [
	"Whether an object allocation of the primitive failed (PrimErrNoMemory, 9)"

	^ ec = #'insufficient object memory' or: [ ec = 9 ]
]

{ #category : 'testing' }
PCRE2Failure >> isNotFound [
	"Whether the handle was stale, freed or forged (PrimErrNotFound, 11)"

	^ ec = #'not found' or: [ ec = 11 ]
]

{ #category : 'testing' }
PCRE2Failure >> isUnavailable [
	"Whether the module could not be loaded: the VM answers #'not found' (or no error code) for a missing module, which pluginInfo tells apart from a stale handle"

	^ ec isNil or: [ self isNotFound and: [ PCRE2Primitives isAvailable not ] ]
]

{ #category : 'testing' }
PCRE2Failure >> pcre2Failed [
	"Whether a primitive call failed: I am a failure"

	^ true
]

{ #category : 'printing' }
PCRE2Failure >> printOn: aStream [
	super printOn: aStream.
	aStream
		nextPut: $(;
		print: ec;
		nextPut: $)
]

{ #category : 'signalling' }
PCRE2Failure >> signal [
	"Signal the error of this failure: PCRE2Unavailable without the module, OutOfMemory, else PCRE2InternalError (a bug of pcre2.st)"

	self isUnavailable ifTrue: [ ^ PCRE2Primitives signalUnavailable ].
	self isNoMemory ifTrue: [ ^ OutOfMemory signal ].
	^ PCRE2InternalError signalFailure: ec
]
