"
I am a pull cursor over the matches of a `PCRE2Regex` in one subject: `aRegex matchCursorIn: aSubject` (`PCRE2Match`es), `matchCursorIn:from:` (from a character index) and `rangeCursorIn:` (Intervals, no match objects). I answer the matches of `matchesIn:` and `matchingRangesIn:`, in the same order, but only as they are asked for.

- `next` (a match, or nil at the end), `atEnd`, `do:` (the rest; closes me at the end, also on an error or a non-local return), `upToEnd` (an Array of the rest), `close`, `isClosed`, `calls` (the calls of the plugin so far), `perCall` (the matches the next call may find);
- `nextBatch`: the matches that follow, a batch at a time: the rest of my current batch, else the matches of the next call of the plugin's `primitiveScan`; a non-empty Array, or nil at the end and once I am closed. It mixes with `next`. With `close`, `isClosed` and `canSkipFailed` (false: a PCRE2 error ends the search) it is the batch source protocol of lazy sequences (lazy.st's `LazySequence opening:`).

My batches grow: the first call may find 16 matches, and each call that fills its buffer (`FULL`) doubles that for the next one, up to 4096, the cap of the eager searches, in a new buffer each time. An early stop costs about the matches it takes (the first 1000 matches take 6 calls), and a walk over all of them costs about what `matchesIn:do:` costs.

I am one `PCRE2ScanOperation` taken one call at a time, so its rules hold between my calls:

- the matches of a call are all made before the first of them is answered; a call that a time slice ended (`INCOMPLETE`) lets other processes run (`Processor yield`) before the next call, and the timeout of the match context (the time spent in the plugin) is checked there; a call that its time slice ended before any match is followed at once by the next, inside the same `nextBatch`, which never answers an empty batch;
- a PCRE2 error that comes after matches (a limit, the timeout) is signalled at the pull after them (`next`, `nextBatch`, `atEnd`, `do:`), and I am closed: every later pull answers nil (or true for `atEnd`); a failure before any match is signalled at once. Errors of the arguments (a subject that is not one, an index outside it, no plugin) come at the first pull;
- after an image restart, or when the plugin freed the code (`PCRE2Primitives primFreeAll`, another process's `release`), the next call compiles the pattern again and goes on from where I was: no match is answered twice or lost;
- a ByteString subject that becomes a WideString between two calls goes on in mode 2 from the same place.

I hold no native handle of my own: `close` forgets my batch and my operation, and the end of the search my operation (its buffer of 32 KB and the subject, or the private copy of it that modes 1 and 3 or a wide pattern over a ByteString make), keeping only the count of `calls`, and a cursor that is dropped needs no `close`. A cursor belongs to one process at a time.
"
Class {
	#name : 'PCRE2MatchCursor',
	#superclass : 'Object',
	#instVars : [
		'operation',
		'convert',
		'batch',
		'position',
		'last',
		'atEnd',
		'closed',
		'failure',
		'perCall',
		'closedCalls'
	],
	#category : 'PCRE2-Core',
	#package : 'PCRE2',
	#tag : 'Core'
}

{ #category : 'accessing' }
PCRE2MatchCursor class >> firstPerCall [
	"The matches the first call may find"

	^ 16
]

{ #category : 'accessing' }
PCRE2MatchCursor class >> maxPerCall [
	"The matches a call may find at most: the cap of the eager searches"

	^ 4096
]

{ #category : 'instance creation' }
PCRE2MatchCursor class >> on: aScanOperation converting: aBlock [
	"A cursor over the matches of aScanOperation (not started), each answered as the value of aBlock with its offsets"

	^ self new setOperation: aScanOperation converting: aBlock
]

{ #category : 'testing' }
PCRE2MatchCursor >> atEnd [
	"Whether no match follows (calling the plugin when needed)"

	[ position < batch size ] whileFalse: [
		atEnd ifTrue: [ ^ true ].
		self fetchBatch ].
	^ false
]

{ #category : 'accessing' }
PCRE2MatchCursor >> calls [
	"The calls of the plugin made so far"

	operation ifNil: [ ^ closedCalls ifNil: [ 0 ] ].
	^ operation calls ifNil: [ 0 ]
]

{ #category : 'testing' }
PCRE2MatchCursor >> canSkipFailed [
	"No: a PCRE2 error ends the search (the batch source protocol of lazy sequences)"

	^ false
]

{ #category : 'lifecycle' }
PCRE2MatchCursor >> close [
	"Stop: forget my batch, my operation (its buffer and the subject; calls answers the count so far) and any failure still to be signalled; every later pull answers nil"

	closed ifTrue: [ ^ self ].
	closed := true.
	closedCalls := self calls.
	operation := nil.
	atEnd := true.
	batch := #(  ).
	position := 0.
	failure := nil
]

{ #category : 'enumerating' }
PCRE2MatchCursor >> do: aBlock [
	"Evaluate aBlock with each match that follows; close me at the end, also on an error or a non-local return"

	| each |
	[ [ (each := self next) notNil ] whileTrue: [ aBlock value: each ] ] ensure: [ self close ]
]

{ #category : 'private' }
PCRE2MatchCursor >> fetchBatch [
	"The next batch: the matches of the next call of the plugin, which may be none (next, nextBatch and atEnd call me again until a match comes or the search ends); the failure that came after the matches of the last batch is signalled here, after I closed, so that a handler sees me closed. Any error or unwinding in here closes me"

	[
	failure ifNotNil: [ :code |
		| scan |
		scan := operation.
		self close.
		^ scan signal: code ].
	last ifNotNil: [ :previous |
		operation pullAfter: previous.
		previous = 1 ifTrue: [ self grow ] ].
	last := operation pull.
	batch := operation records collect: convert.
	position := 0.
	last = 0 ifTrue: [
		"the search ended: no call follows, so its buffer and the subject go now, as at a close (calls keeps its count)"
		atEnd := true.
		closedCalls := self calls.
		operation := nil ].
	last < 0 ifTrue: [ failure := last ] ] ifCurtailed: [ self close ]
]

{ #category : 'private' }
PCRE2MatchCursor >> grow [
	"After a call that filled its buffer: twice the matches for the next one, up to maxPerCall"

	perCall < self class maxPerCall ifFalse: [ ^ self ].
	perCall := perCall * 2 min: self class maxPerCall.
	operation perCall: perCall
]

{ #category : 'testing' }
PCRE2MatchCursor >> isClosed [
	^ closed
]

{ #category : 'accessing' }
PCRE2MatchCursor >> next [
	"The next match, or nil at the end"

	[ position < batch size ] whileFalse: [
		atEnd ifTrue: [ ^ nil ].
		self fetchBatch ].
	position := position + 1.
	^ batch at: position
]

{ #category : 'accessing' }
PCRE2MatchCursor >> nextBatch [
	"The matches that follow, as a non-empty Array: the rest of my current batch, else the matches of the next call of the plugin. Nil at the end, and once I am closed. A failure that came after the matches of the last batch is signalled here, after I closed, as by next"

	| answer |
	[ position < batch size ] whileFalse: [
		atEnd ifTrue: [ ^ nil ].
		self fetchBatch ].
	answer := position = 0
		          ifTrue: [ batch ]
		          ifFalse: [ batch copyFrom: position + 1 to: batch size ].
	position := batch size.
	^ answer
]

{ #category : 'accessing' }
PCRE2MatchCursor >> perCall [
	"The matches the next call of the plugin may find"

	^ perCall
]

{ #category : 'printing' }
PCRE2MatchCursor >> printOn: aStream [

	super printOn: aStream.
	aStream
		nextPut: $(;
		print: self calls;
		nextPutAll: ' calls';
		nextPutAll: (closed
				 ifTrue: [ ', closed' ]
				 ifFalse: [ '' ]);
		nextPut: $)
]

{ #category : 'initialization' }
PCRE2MatchCursor >> setOperation: aScanOperation converting: aBlock [

	operation := aScanOperation.
	convert := aBlock.
	batch := #(  ).
	position := 0.
	atEnd := false.
	closed := false.
	perCall := self class firstPerCall.
	operation perCall: perCall
]

{ #category : 'enumerating' }
PCRE2MatchCursor >> upToEnd [
	"An Array of the matches that follow; close me"

	^ Array streamContents: [ :stream | self do: [ :each | stream nextPut: each ] ]
]
