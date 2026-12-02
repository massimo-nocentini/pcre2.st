"
I am one search of a `PCRE2Regex` in one subject: `primitiveScan` called as many times as it takes, each call into my own buffer (never shared with another operation, process or nested call), resumed from the next start, options and window size the plugin answered.

`collect:do:` turns the records of each call into objects (`PCRE2Match`es or Intervals) before it evaluates the block with any of them, so a block may search with the same regex, or the same pattern, without disturbing me.

Between calls:

- `FULL` (my buffer is full: up to 4096 matches a call, `(subject size + 1) min: 4096`) and `INCOMPLETE` (a time slice is over) continue from where the plugin stopped; after `INCOMPLETE` other processes may run (`Processor yield`), and the `timeout` of the match context is checked;
- on the second call the subject is prepared once: a ByteString matched by a 32-bit code (the plugin widened it for the first call) goes on as a WideString; in mode 3 the subject is made read-only (a copy when it is not), and in the UTF modes every call after the first tells the plugin that the subject was validated;
- `#'not found'` (the plugin freed the code: `PCRE2Primitives primFreeAll`, or another process released the regex) compiles the pattern again and resumes from the same place: no match is delivered twice;
- in mode 3, a subject with values that are not code points (-27, -28) is matched in mode 2 instead;
- a negative code signals its `PCRE2Error`, after the matches found before it were delivered.
"
Class {
	#name : 'PCRE2ScanOperation',
	#superclass : 'Object',
	#instVars : [
		'regex',
		'subject',
		'units',
		'variant',
		'mode',
		'code',
		'max',
		'limit',
		'next',
		'nextOptions',
		'window',
		'limits',
		'buffer',
		'calls',
		'context',
		'startTime'
	],
	#category : 'PCRE2-Backends',
	#package : 'PCRE2',
	#tag : 'Backends'
}

{ #category : 'instance creation' }
PCRE2ScanOperation class >> regex: aRegex subject: aSubject variant: aSymbol start: anIndex max: anInteger [
	"A search of aRegex in aSubject from the character index anIndex; anInteger matches at most (nil: all, up to 4096 a call)"

	^ self new
		  setRegex: aRegex
		  subject: aSubject
		  variant: aSymbol
		  start: anIndex
		  max: anInteger
]

{ #category : 'private' }
PCRE2ScanOperation >> call [
	"One call of primitiveScan: its answer, after a stale handle is compiled again once"

	| answer |
	2 timesRepeat: [
		code isLive ifFalse: [ self takeCode ].
		buffer
			at: 7 put: window;
			at: 9 put: 0.
		answer := PCRE2Primitives
			          primScan: code handle
			          subject: units
			          from: next
			          options: nextOptions
			          limits: limits
			          max: max
			          into: buffer.
		answer pcre2Failed ifFalse: [ ^ answer ].
		answer isNotFound ifFalse: [ ^ answer signal ].
		regex invalidate: code ].
	^ answer signal
]

{ #category : 'accessing' }
PCRE2ScanOperation >> calls [
	"The calls of primitiveScan made so far"

	^ calls
]

{ #category : 'running' }
PCRE2ScanOperation >> collect: convertBlock do: aBlock [
	"Evaluate aBlock with convertBlock of the offsets (a WordArray of the start and end of each group, 0-based, 16rFFFFFFFF when unset) of each match, in order; the objects of a call are all made before aBlock sees one of them"

	| delivered answer objects |
	delivered := 0.
	self prepare.
	[
	answer := self call.
	calls := calls + 1.
	objects := self records collect: convertBlock.
	(answer < 0 and: [ self fallsBack: answer ]) ifFalse: [
		objects do: [ :each |
			(limit notNil and: [ delivered >= limit ]) ifFalse: [
				delivered := delivered + 1.
				aBlock value: each ] ].
		answer < 0 ifTrue: [ ^ self signal: answer ].
		answer = 0 ifTrue: [ ^ self ].
		(limit notNil and: [ delivered >= limit ]) ifTrue: [ ^ self ].
		self continueAfter: answer ] ] repeat
]

{ #category : 'private' }
PCRE2ScanOperation >> continueAfter: answer [
	"FULL or INCOMPLETE: resume where the plugin stopped"

	next := buffer at: 2.
	nextOptions := buffer at: 3.
	window := buffer at: 7.
	calls = 1 ifTrue: [ self prepareSecondCall ].
	code isUtf ifTrue: [ limits at: 6 put: ((limits at: 6) bitOr: 4) ].
	context timeout ifNotNil: [ :timeout |
		| elapsed |
		elapsed := (Time millisecondClockValue - startTime) milliSeconds.
		elapsed > timeout ifTrue: [ ^ PCRE2MatchTimeout signalElapsed: elapsed ] ].
	answer = 2 ifTrue: [ Processor yield ]
]

{ #category : 'private' }
PCRE2ScanOperation >> fallsBack: answer [
	"In mode 3, a subject with values that are not code points goes on in mode 2: whether it did"

	((answer = -27 or: [ answer = -28 ]) and: [ mode = 3 ]) ifFalse: [ ^ false ].
	mode := 2.
	units := regex subjectUnits: subject.
	self takeCode.
	limits at: 6 put: ((limits at: 6) bitClear: 4).
	^ true
]

{ #category : 'converting' }
PCRE2ScanOperation >> matchFor: offsets [
	"A PCRE2Match of the offsets of one record"

	^ PCRE2Match subject: (regex subjectUnits: subject) regex: regex offsets: offsets
]

{ #category : 'accessing' }
PCRE2ScanOperation >> mode [
	^ mode
]

{ #category : 'private' }
PCRE2ScanOperation >> prepare [
	"The mode, code, buffer and limits of the first call"

	PCRE2Primitives ensureAvailable.
	mode := regex modeOf: subject.
	units := regex subjectUnits: subject.
	(next between: 0 and: units size) ifFalse: [
		^ PCRE2ArgumentError signal: 'the index ' , (next + 1) printString , ' is outside the subject (1 to ' , (units size + 1) printString , ')' ].
	context := regex matchContext ifNil: [ PCRE2 defaultMatchContext ].
	limits := context limitsWords.
	self takeCode.
	startTime := Time millisecondClockValue.
	calls := 0
]

{ #category : 'private' }
PCRE2ScanOperation >> prepareSecondCall [
	"Once, before the second call: a ByteString matched by a 32-bit code goes on as a WideString (the plugin widened it for the first call only); in mode 3 the subject is made read-only, so that the plugin may skip its UTF check"

	(code width = 32 and: [ (units isString and: [ units isWideString ]) not ]) ifTrue: [ units := self widen: units ].
	(mode = 3 and: [ units isReadOnlyObject not ]) ifTrue: [ units := units copy beReadOnlyObject; yourself ]
]

{ #category : 'private' }
PCRE2ScanOperation >> records [
	"The offsets of each match of the last call"

	| pairs count |
	count := buffer at: 1.
	pairs := buffer at: 4.
	^ (0 to: count - 1) collect: [ :i | buffer copyFrom: 13 + (i * 2 * pairs) to: 12 + ((i + 1) * 2 * pairs) ]
]

{ #category : 'initialization' }
PCRE2ScanOperation >> setRegex: aRegex subject: aSubject variant: aSymbol start: anIndex max: anInteger [
	regex := aRegex.
	subject := aSubject.
	variant := aSymbol.
	limit := anInteger.
	(anIndex isInteger and: [ anIndex >= 1 ]) ifFalse: [ ^ PCRE2ArgumentError signal: 'not an index: ' , anIndex printString ].
	next := anIndex - 1.
	nextOptions := 0.
	window := 0
]

{ #category : 'private' }
PCRE2ScanOperation >> signal: answer [
	"Signal the error of PCRE2's code answer"

	| error |
	error := PCRE2Error code: answer.
	(error isKindOf: PCRE2UtfError) ifTrue: [ error position: (buffer at: 6) + 1 ].
	^ error signal
]

{ #category : 'private' }
PCRE2ScanOperation >> takeCode [
	"The code of my mode and variant (the 32-bit one when mode 0 cannot hold the pattern), and a buffer for its records"

	| pairs |
	code := regex codeFor: mode variant: variant.
	code == #impossible ifTrue: [
		mode := 2.
		code := regex codeFor: 2 variant: variant ].
	max := limit
		       ifNil: [ units size + 1 min: 4096 ]
		       ifNotNil: [ limit min: 4096 ].
	pairs := code pairs.
	(buffer notNil and: [ buffer size >= (12 + (max * 2 * pairs)) ]) ifFalse: [ buffer := WordArray new: 12 + (max * 2 * pairs) ]
]

{ #category : 'accessing' }
PCRE2ScanOperation >> units [
	"What the plugin reads now: the subject, its string, or its wide copy"

	^ units
]

{ #category : 'private' }
PCRE2ScanOperation >> widen: aByteObject [
	"A WideString of the bytes of aByteObject"

	| wide |
	wide := WideString new: aByteObject size.
	1 to: aByteObject size do: [ :i | wide at: i put: (Character value: (aByteObject byteAt: i)) ].
	^ wide
]
