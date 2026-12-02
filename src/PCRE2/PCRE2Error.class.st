"
I am the root of the errors of PCRE2: `on: PCRE2Error` catches every one of them.

My `code` is PCRE2's error code when there is one (a compile error 101 to 220, a negative match error), and my `messageText` is then PCRE2's own message for it. `classForCode:` picks the class of a code:

- `PCRE2CompileError`: 101 to 220, and 3 (a character the mode cannot hold);
- `PCRE2LimitExceeded`: -47 match limit, -53 depth limit, -63 heap limit, -46 JIT stack;
- `PCRE2UtfError`: -3 to -23 (UTF-8), -27 and -28 (UTF-32), -36 (a start inside a character);
- `PCRE2SubstituteError`: -35, -49, -55, -57 to -61, -69, -70, -76;
- `PCRE2InternalError`: -56, -71 to -74 and the status 99, which only a bug of the plugin can give;
- `PCRE2MatchError`: every other negative code (-48 no memory, -75 a misplaced `\K`, ...).

The stock `OutOfMemory` (the object memory is full) is a condition of the VM, not of PCRE2, and escapes `on: PCRE2Error`.
"
Class {
	#name : 'PCRE2Error',
	#superclass : 'Error',
	#instVars : [
		'code'
	],
	#category : 'PCRE2-Errors',
	#package : 'PCRE2',
	#tag : 'Errors'
}

{ #category : 'accessing' }
PCRE2Error class >> classForCode: anInteger [
	"The class of the error of PCRE2's code anInteger (see my comment)"

	(#( -47 -53 -63 -46 ) includes: anInteger) ifTrue: [ ^ PCRE2LimitExceeded ].
	((anInteger between: -23 and: -3) or: [ #( -27 -28 -36 ) includes: anInteger ]) ifTrue: [ ^ PCRE2UtfError ].
	((#( -35 -49 -55 -69 -70 -76 ) includes: anInteger) or: [ anInteger between: -61 and: -57 ]) ifTrue: [
		^ PCRE2SubstituteError ].
	((anInteger between: -74 and: -71) or: [ anInteger = -56 or: [ anInteger = 99 ] ]) ifTrue: [ ^ PCRE2InternalError ].
	((anInteger between: 101 and: 220) or: [ anInteger = 3 ]) ifTrue: [ ^ PCRE2CompileError ].
	^ PCRE2MatchError
]

{ #category : 'instance creation' }
PCRE2Error class >> code: anInteger [
	"A new error of the class of PCRE2's code anInteger"

	^ (self classForCode: anInteger) new
		  code: anInteger;
		  yourself
]

{ #category : 'signalling' }
PCRE2Error class >> signalCode: anInteger [
	"Signal the error of PCRE2's code anInteger"

	^ (self code: anInteger) signal
]

{ #category : 'accessing' }
PCRE2Error >> code [
	"PCRE2's error code, or nil"

	^ code
]

{ #category : 'accessing' }
PCRE2Error >> code: anInteger [
	code := anInteger
]

{ #category : 'accessing' }
PCRE2Error >> defaultMessageText [
	"PCRE2's message for my code"

	^ code
		  ifNil: [ 'PCRE2 error' ]
		  ifNotNil: [ :c | (PCRE2Primitives errorMessage: c) ifNil: [ 'PCRE2 error ' , c printString ] ]
]

{ #category : 'accessing' }
PCRE2Error >> messageText [
	^ messageText ifNil: [ messageText := self defaultMessageText ]
]
