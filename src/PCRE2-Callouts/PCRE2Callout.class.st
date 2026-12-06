"
I am one callout of PCRE2 during a search (`(?C1)`, `(?C""text"")`, or before every item with `PCRE2Options>>#autoCallout:`), what the block of `PCRE2MatchContext>>#callout:` gets (in the process that searches: its handlers, its debugger and its `terminate` are that process's). PCRE2's callout block, its offsets as character positions of the subject (0-based, as PCRE2 counts them: in the UTF-8 bytes of a `PCRE2Utf8` subject they are converted to characters):

- `number`: n of `(?Cn)`, 255 for an automatic callout, 0 for a string callout; `string`: the text of `(?C""text"")` (nil for a numbered one);
- `position`: the current position in the subject; `startMatch`: where this match attempt started;
- `captureTop`, `captureLast`, `captures`: the groups set so far (an Array of Intervals, nil for an unset group; group 0 is not there);
- `mark`: the name of the latest `(*MARK:name)`, or nil;
- `patternPosition`, `nextItemLength`: where the callout is in the pattern, and the length of the item after it;
- `isStartMatch`, `isBacktrack`: PCRE2's callout flags (JIT code never sets them).

The block answers `0`, `#continue` or nil (go on), a positive Integer or `#fail` (fail at this point: PCRE2 backtracks), a negative Integer or `#abort` (the search ends with that error code; `#abort` is PCRE2's -37, `PCRE2MatchError` 'callout error'; -1 and -2, PCRE2's no match and partial match, which are not errors, and -1001 .. -1006, the plugin's own failures, end it as `#abort` does). An error that the block does not handle reaches the searching process unchanged and ends the search.
"
Class {
	#name : 'PCRE2Callout',
	#superclass : 'Object',
	#instVars : [
		'operation',
		'number',
		'string',
		'position',
		'startMatch',
		'captureTop',
		'captureLast',
		'offsets',
		'mark',
		'patternPosition',
		'nextItemLength',
		'flags'
	],
	#category : 'PCRE2-Callouts',
	#package : 'PCRE2-Callouts'
}

{ #category : 'answers' }
PCRE2Callout class >> answerFor: anObject [
	"What PCRE2 gets for the answer of a callout block: 0 go on, 1 fail here, a negative Integer end the search"

	(anObject isNil or: [ anObject == #continue ]) ifTrue: [ ^ 0 ].
	anObject == #fail ifTrue: [ ^ 1 ].
	anObject == #abort ifTrue: [ ^ -37 ].
	anObject isInteger ifTrue: [ ^ (anObject max: -2147483648) min: 2147483647 ].
	^ PCRE2ArgumentError signal: 'a callout answers an Integer, #continue, #fail or #abort, not ' , anObject printString
]

{ #category : 'instance creation' }
PCRE2Callout class >> operation: aScanOperation request: anArray [
	"A callout of aScanOperation from the plugin's request {number. string or nil. position. start of the match. capture top. capture last. offsets. mark or nil. pattern position. next item length. flags} (offsets in code units)"

	^ self new setOperation: aScanOperation request: anArray
]

{ #category : 'accessing' }
PCRE2Callout >> captureLast [

	^ captureLast
]

{ #category : 'accessing' }
PCRE2Callout >> captureTop [

	^ captureTop
]

{ #category : 'accessing' }
PCRE2Callout >> captures [
	"The groups 1 .. captureTop - 1 set so far: an Interval of character indexes (1-based, as a PCRE2Match's) or nil for an unset group"

	^ (1 to: captureTop - 1) collect: [ :group |
		  | start end |
		  start := offsets at: 2 * group + 1.
		  end := offsets at: 2 * group + 2.
		  start < 0
			  ifTrue: [ nil ]
			  ifFalse: [ (operation characterOffset: start) + 1 to: (operation characterOffset: end) ] ]
]

{ #category : 'accessing' }
PCRE2Callout >> flags [

	^ flags
]

{ #category : 'testing' }
PCRE2Callout >> isBacktrack [

	^ (flags bitAnd: 2) ~= 0
]

{ #category : 'testing' }
PCRE2Callout >> isStartMatch [

	^ (flags bitAnd: 1) ~= 0
]

{ #category : 'accessing' }
PCRE2Callout >> mark [

	^ mark
]

{ #category : 'accessing' }
PCRE2Callout >> nextItemLength [

	^ nextItemLength
]

{ #category : 'accessing' }
PCRE2Callout >> number [

	^ number
]

{ #category : 'accessing' }
PCRE2Callout >> patternPosition [

	^ patternPosition
]

{ #category : 'accessing' }
PCRE2Callout >> position [
	"The current position, a 0-based character offset of the subject"

	^ operation characterOffset: position
]

{ #category : 'printing' }
PCRE2Callout >> printOn: aStream [

	super printOn: aStream.
	aStream nextPut: $(.
	string
		ifNil: [ aStream print: number ]
		ifNotNil: [ aStream print: string ].
	aStream
		nextPutAll: ' at ';
		print: self position;
		nextPut: $)
]

{ #category : 'initialization' }
PCRE2Callout >> setOperation: aScanOperation request: anArray [

	operation := aScanOperation.
	number := anArray at: 1.
	string := anArray at: 2.
	position := anArray at: 3.
	startMatch := anArray at: 4.
	captureTop := anArray at: 5.
	captureLast := anArray at: 6.
	offsets := anArray at: 7.
	mark := anArray at: 8.
	patternPosition := anArray at: 9.
	nextItemLength := anArray at: 10.
	flags := anArray at: 11
]

{ #category : 'accessing' }
PCRE2Callout >> startMatch [
	"Where this match attempt started, a 0-based character offset of the subject"

	^ operation characterOffset: startMatch
]

{ #category : 'accessing' }
PCRE2Callout >> string [

	^ string
]
