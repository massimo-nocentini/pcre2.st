"
I test `PCRE2MatchCursor`, the pull form of a search (`matchCursorIn:`, `matchCursorIn:from:`, `rangeCursorIn:`):

- it answers what `matchesIn:` and `matchingRangesIn:` answer, pulled by `next`, by `nextBatch`, by both in turn and by `do:`: on the patterns and subjects of `PCRE2EngineEquivalenceTest` as ByteStrings, WideStrings and `PCRE2Utf8`, and on PCRE2's own test data (`testoutput1` in modes 0 and 2, the UTF blocks of `testoutput4` in modes 1 and 3; skipped without `PCRE2_TESTDATA_DIR`);
- its batches grow from 16 to 4096 matches a call, so the first 1000 matches take 6 calls, and only after a call that filled its buffer;
- a search in mode 3 (`utf32: true`) over a subject with surrogates goes on in mode 2, whether the first call or a later one finds them;
- a call that its time slice ended (`INCOMPLETE`) lets other processes run, and the cursor goes on with the same answers and never answers an empty batch;
- a PCRE2 error after matches comes after them, at the next pull, and closes it before a handler runs; one before any match at once; the timeout too; an error in any pull (`next`, `nextBatch`, `atEnd`) closes it;
- after a new session (an image restart) or `primFreeAll` in the middle, it compiles again and goes on from where it was;
- a ByteString subject that becomes a WideString between two calls, and a pattern wider than its subject;
- `close`, `do:` (closes at the end and on a non-local return), the end, the start index, bad arguments at the first pull.
"
Class {
	#name : 'PCRE2MatchCursorTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'helpers' }
PCRE2MatchCursorTest >> answersOf: aBlock [
	"{ the offsets and interval of each match that aBlock gives to the block it is given, in order. the class of the PCRE2Error after them, or nil }"

	| answers error |
	answers := OrderedCollection new.
	error := [
	         aBlock value: [ :match |
		         answers add: {
				         match offsets asArray.
				         match interval } ].
	         nil ]
		         on: PCRE2Error
		         do: [ :e | e return: e class ].
	^ {
		  answers asArray.
		  error }
]

{ #category : 'helpers' }
PCRE2MatchCursorTest >> assertCursorsOf: regex in: subject by: pulls [
	"The cursors of regex in subject answer what matchesIn: and matchingRangesIn: answer, pulled in each way of pulls (#next #nextBatch #mixed #do)"

	| expected |
	expected := self answersOf: [ :add | regex matchesIn: subject do: add ].
	expected second ifNil: [
		self
			assert: ((regex matchesIn: subject) collect: [ :match |
					 {
						 match offsets asArray.
						 match interval } ])
			equals: expected first.
		self assert: (regex rangeCursorIn: subject) upToEnd equals: (regex matchingRangesIn: subject) ].
	pulls do: [ :pull |
		self
			assert: (self answersOf: [ :add | self pull: (regex matchCursorIn: subject) by: pull into: add ])
			equals: expected ]
]

{ #category : 'helpers' }
PCRE2MatchCursorTest >> firstStringOf: aCursor [
	"The string of the first match of aCursor, by a non-local return from do:"

	aCursor do: [ :match | ^ match string ].
	^ nil
]

{ #category : 'helpers' }
PCRE2MatchCursorTest >> kindsOf: aString [
	"aString as the subjects of the three kinds: a ByteString (when it is one), a WideString and a PCRE2Utf8"

	| kinds |
	kinds := OrderedCollection new.
	aString isWideString ifFalse: [ kinds add: aString ].
	kinds
		add: (self wide: aString);
		add: (PCRE2Utf8 fromString: aString).
	^ kinds
]

{ #category : 'helpers' }
PCRE2MatchCursorTest >> lines: count of: length [
	"count lines of length a, a # and a LF (the catastrophic subject of PCRE2LimitsTest)"

	| line |
	line := (String new: length withAll: $a) , '#' , String lf.
	^ String new: count * line size streamContents: [ :stream | count timesRepeat: [ stream nextPutAll: line ] ]
]

{ #category : 'helpers' }
PCRE2MatchCursorTest >> numbers: anInteger [
	"'1 2 3 ... anInteger '"

	^ String new: anInteger * 7 streamContents: [ :stream |
		  1 to: anInteger do: [ :i |
			  stream
				  print: i;
				  space ] ]
]

{ #category : 'helpers' }
PCRE2MatchCursorTest >> pull: aCursor by: aSymbol into: aBlock [
	"Evaluate aBlock with every match of aCursor, pulled by #next, #nextBatch, #mixed (one then the other) or #do; every batch is non-empty"

	| batchTurn |
	aSymbol = #do ifTrue: [ ^ aCursor do: aBlock ].
	batchTurn := aSymbol = #nextBatch.
	[
	aSymbol = #mixed ifTrue: [ batchTurn := batchTurn not ].
	batchTurn
		ifTrue: [
			| batch |
			batch := aCursor nextBatch ifNil: [ ^ self ].
			self deny: batch isEmpty.
			batch do: aBlock ]
		ifFalse: [ aBlock value: (aCursor next ifNil: [ ^ self ]) ] ] repeat
]

{ #category : 'running' }
PCRE2MatchCursorTest >> setUp [
	super setUp.
	self requirePlugin
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testArguments [
	"Errors of the arguments come at the first pull, as the eager search signals them; an index that is not one at once"

	| regex |
	regex := PCRE2 compile: '\w+'.
	self should: [ (regex matchCursorIn: 42) next ] raise: PCRE2SubjectError.
	self should: [ (regex matchCursorIn: 'abc' from: 5) next ] raise: PCRE2ArgumentError.
	self should: [ regex matchCursorIn: 'abc' from: 0 ] raise: PCRE2ArgumentError.
	self should: [ (regex matchCursorIn: (PCRE2Utf8 fromString: 'ab') from: 4) next ] raise: PCRE2ArgumentError
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testBatchesGrow [
	"16, 32, ... 4096 matches a call: the batches of nextBatch, with no time slice"

	| regex cursor sizes batch |
	regex := PCRE2 compile: 'a'.
	regex matchContext: (PCRE2MatchContext new timeSlice: 0; yourself).
	cursor := regex matchCursorIn: (String new: 10000 withAll: $a).
	self assert: cursor perCall equals: 16.
	self assert: cursor calls equals: 0.
	sizes := OrderedCollection new.
	[ (batch := cursor nextBatch) notNil ] whileTrue: [ sizes add: batch size ].
	self assert: sizes asArray equals: #( 16 32 64 128 256 512 1024 2048 4096 1824 ).
	self assert: cursor calls equals: 10.
	self assert: cursor perCall equals: 4096.
	self deny: cursor isClosed.
	self assert: cursor atEnd
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testCloseAndDo [
	| regex cursor |
	regex := PCRE2 compile: '\d+'.
	cursor := regex matchCursorIn: 'a1b22c333'.
	self deny: cursor isClosed.
	self deny: cursor atEnd.
	self assert: cursor next string equals: '1'.
	self assert: (cursor printString includesSubstring: '1 calls').
	cursor close.
	cursor close.
	self assert: cursor isClosed.
	self assert: cursor next isNil.
	self assert: cursor nextBatch isNil.
	self assert: cursor atEnd.
	self assert: cursor upToEnd isEmpty.
	"do: closes at the end and on a non-local return"
	cursor := regex matchCursorIn: 'a1b22c333'.
	self assert: (Array streamContents: [ :stream | cursor do: [ :match | stream nextPut: match string ] ]) equals: #( '1' '22' '333' ).
	self assert: cursor isClosed.
	cursor := regex matchCursorIn: 'a1b22c333'.
	self assert: (self firstStringOf: cursor) equals: '1'.
	self assert: cursor isClosed.
	"the end: nil, atEnd and a nil batch, again and again"
	cursor := regex matchCursorIn: 'a1'.
	self assert: cursor next string equals: '1'.
	self assert: cursor next isNil.
	self assert: cursor next isNil.
	self assert: cursor atEnd.
	self assert: cursor nextBatch isNil.
	self assert: cursor calls equals: 1.
	self assert: (regex matchCursorIn: 'abc') next isNil.
	self assert: (regex matchCursorIn: '') atEnd.
	self assert: (regex rangeCursorIn: 'a1b22') upToEnd equals: { 2 to: 2. 4 to: 5 }
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testCloseLetsGoOfTheSubject [
	"A closed cursor holds neither its operation's buffer nor the subject (nor the private copy that mode 3 and a wide pattern over a ByteString make): close, the end (reached by next, nextBatch, upToEnd or do:), an error and do: forget the operation; calls keeps its count"

	| subject cursor |
	subject := String new: 100000 withAll: $a.
	{
		[ :regex | (regex matchCursorIn: subject) next; yourself ].
		[ :regex | (regex rangeCursorIn: subject) next; yourself ].
		[ :regex | (regex matchCursorIn: subject asWideString) nextBatch; yourself ] } do: [ :make |
		{
			(PCRE2 compile: 'a').
			(PCRE2 compile: 'a' options: (PCRE2Options new utf32: true; yourself)).
			(PCRE2 compile: (self stringOf: #( 16r3BB )) , '|a') } do: [ :regex |
			cursor := make value: regex.
			self assert: (cursor instVarNamed: #operation) notNil.
			cursor close.
			self assert: (cursor instVarNamed: #operation) isNil.
			self assert: cursor calls equals: 1.
			self assert: cursor next isNil.
			self assert: cursor nextBatch isNil.
			self assert: cursor atEnd.
			self assert: cursor calls equals: 1.
			self assert: (cursor printString includesSubstring: '1 calls, closed') ] ].
	"the end, do:, and an error close too"
	cursor := (PCRE2 compile: '\d+') matchCursorIn: 'a1b22'.
	cursor upToEnd.
	self assert: (cursor instVarNamed: #operation) isNil.
	self assert: cursor calls equals: 1.
	"the end reached by next or nextBatch forgets the operation too, without a close"
	cursor := (PCRE2 compile: '\d+') matchCursorIn: 'a1b22'.
	[ cursor next notNil ] whileTrue.
	self assert: (cursor instVarNamed: #operation) isNil.
	self assert: cursor calls equals: 1.
	self assert: cursor next isNil.
	self assert: cursor atEnd.
	cursor := (PCRE2 compile: '\d+') matchCursorIn: 'a1b22'.
	[ cursor nextBatch notNil ] whileTrue.
	self assert: (cursor instVarNamed: #operation) isNil.
	self assert: cursor calls equals: 1.
	self assert: cursor nextBatch isNil.
	cursor := (PCRE2 compile: '\w+') matchCursorIn: 42.
	self should: [ cursor next ] raise: PCRE2SubjectError.
	self assert: cursor isClosed.
	self assert: (cursor instVarNamed: #operation) isNil
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testCorpus [
	"The 20 patterns and 10 subjects of PCRE2EngineEquivalenceTest, as ByteStrings (when they are), WideStrings and PCRE2Utf8: the cursors answer what matchesIn: and matchingRangesIn: answer, by next, nextBatch, both in turn and do:"

	| equivalence subjects pairs |
	equivalence := PCRE2EngineEquivalenceTest new.
	subjects := equivalence subjects flatCollect: [ :each | self kindsOf: each ].
	pairs := 0.
	equivalence patterns do: [ :pattern |
		| regex |
		regex := PCRE2 compile: pattern.
		subjects do: [ :subject |
			self assertCursorsOf: regex in: subject by: #( #next #nextBatch #mixed #do ).
			pairs := pairs + 1 ] ].
	self assert: pairs equals: 20 * 29
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testEarlyStop [
	"The first 1000 matches take 6 calls (16 + 32 + ... + 512 = 1008 matches)"

	| regex subject cursor first |
	regex := PCRE2 compile: '\d+'.
	regex matchContext: (PCRE2MatchContext new timeSlice: 0; yourself).
	subject := self numbers: (self size: 100000).
	cursor := regex matchCursorIn: subject.
	first := (1 to: 1000) collect: [ :i | cursor next string ].
	self assert: first equals: ((1 to: 1000) collect: [ :i | i printString ]).
	self assert: cursor calls equals: 6.
	"the next call, when there is one, may find 1024"
	self assert: cursor perCall equals: 512.
	self assert: cursor next string equals: '1001'.
	self assert: cursor calls equals: 6.
	cursor close.
	self assert: cursor next isNil
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testErrorInAPullCloses [
	"An error in a pull by next, nextBatch or atEnd (not only in do:) closes the cursor: every later pull answers nil, atEnd true"

	| regex cursor |
	regex := PCRE2 compile: '\w+'.
	cursor := regex matchCursorIn: 42.
	self should: [ cursor next ] raise: PCRE2SubjectError.
	self assert: cursor isClosed.
	self assert: cursor next isNil.
	cursor := regex matchCursorIn: 'abc' from: 5.
	self should: [ cursor nextBatch ] raise: PCRE2ArgumentError.
	self assert: cursor isClosed.
	self assert: cursor nextBatch isNil.
	cursor := regex matchCursorIn: 42.
	self should: [ cursor atEnd ] raise: PCRE2SubjectError.
	self assert: cursor isClosed.
	self assert: cursor atEnd.
	"the timeout, checked between two calls, by nextBatch"
	regex := PCRE2 compile: '(?m)(\w+\s?)*$'.
	regex matchContext: (PCRE2MatchContext new timeSlice: 2; timeout: 20 milliSeconds; yourself).
	cursor := regex rangeCursorIn: (self lines: 200 of: 16).
	self should: [ [ cursor nextBatch notNil ] whileTrue ] raise: PCRE2MatchTimeout.
	self assert: cursor isClosed.
	self assert: cursor nextBatch isNil
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testFailureAfterMatches [
	"The match limit is exceeded after 100 matches: they come first, then the error at the next pull, and the cursor is closed; with nextBatch too; before any match the error comes at once"

	| regex subject expected cursor got error sizes closedInHandler |
	regex := PCRE2 compile: '\d|(a+)+$'.
	regex matchContext: PCRE2MatchContext strict.
	subject := (String new: 200 streamContents: [ :stream | 100 timesRepeat: [ stream nextPutAll: '1 ' ] ]) , (String new: 40 withAll: $a) , '!'.
	expected := self answersOf: [ :add | regex matchesIn: subject do: add ].
	self assert: expected first size equals: 100.
	self assert: expected second identicalTo: PCRE2LimitExceeded.
	cursor := regex matchCursorIn: subject.
	got := OrderedCollection new.
	error := [
	         | each |
	         [ (each := cursor next) notNil ] whileTrue: [ got add: each ].
	         nil ]
		         on: PCRE2LimitExceeded
		         do: [ :e |
			         closedInHandler := cursor isClosed.
			         e return: e ].
	self assert: got size equals: 100.
	"closed before the error is signalled: a handler sees it closed"
	self assert: closedInHandler.
	self assert: error class identicalTo: PCRE2LimitExceeded.
	self assert: error limitName equals: #match.
	self assert: cursor isClosed.
	self assert: cursor next isNil.
	self assert: cursor nextBatch isNil.
	self assert: cursor atEnd.
	"by nextBatch"
	cursor := regex matchCursorIn: subject.
	sizes := OrderedCollection new.
	error := [ [ sizes add: cursor nextBatch size ] repeat ]
		         on: PCRE2LimitExceeded
		         do: [ :e | e return: e ].
	self assert: (sizes inject: 0 into: [ :sum :each | sum + each ]) equals: 100.
	self assert: error class identicalTo: PCRE2LimitExceeded.
	self assert: cursor isClosed.
	"through the other pulls"
	self assertCursorsOf: regex in: subject by: #( #mixed #do ).
	"before any match: at once"
	cursor := regex matchCursorIn: (String new: 40 withAll: $a) , '!'.
	self should: [ cursor next ] raise: PCRE2LimitExceeded.
	self assert: cursor isClosed
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testFreeAllInTheMiddle [
	"primFreeAll between two pulls: the next call compiles again and goes on; every match once"

	| regex cursor starts |
	regex := PCRE2 compile: 'a'.
	cursor := regex matchCursorIn: (String new: 10000 withAll: $a).
	starts := OrderedCollection new.
	cursor do: [ :each |
		starts add: each start.
		(starts size = 10 or: [ starts size = 5000 ]) ifTrue: [ self assert: PCRE2Primitives primFreeAll >= 1 ] ].
	self assert: starts asArray equals: (1 to: 10000) asArray
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testFrom [
	| regex |
	regex := PCRE2 compile: '\w+'.
	self assert: ((regex matchCursorIn: 'abc def ghi' from: 5) upToEnd collect: [ :each | each string ]) equals: #( 'def' 'ghi' ).
	self assert: ((regex matchCursorIn: 'abc def ghi' from: 6) upToEnd collect: [ :each | each string ]) equals: #( 'ef' 'ghi' ).
	self assert: (regex matchCursorIn: 'abc def ghi' from: 12) upToEnd isEmpty.
	self assert: (regex matchCursorIn: (self wide: 'abc def') from: 5) next interval equals: (5 to: 7).
	"a character index in a UTF-8 subject"
	self
		assert: (regex matchCursorIn: (PCRE2Utf8 fromString: (self stringOf: #( 955 955 32 97 98 99 ))) from: 3) next interval
		equals: (4 to: 6)
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testIncompleteYieldsAndContinues [
	"With slices of 1 ms the catastrophic search takes many calls that end at their slice: another process runs between them, the cursor answers what the search without slices answers, and no batch is empty"

	| regex subject expected counter process cursor ranges batch before previous |
	regex := PCRE2 compile: '(?m)(\w+\s?)*$'.
	subject := self lines: 60 of: 14.
	regex matchContext: (PCRE2MatchContext new timeSlice: 0; yourself).
	expected := regex matchingRangesIn: subject.
	self assert: expected size equals: 61.
	regex matchContext: (PCRE2MatchContext new timeSlice: 1; yourself).
	counter := 0.
	process := [
	           [
	           counter := counter + 1.
	           Processor yield ] repeat ] forkAt: Processor activePriority.
	ranges := OrderedCollection new.
	[
	cursor := regex rangeCursorIn: subject.
	[
	before := cursor perCall.
	(batch := cursor nextBatch) notNil ] whileTrue: [
		self deny: batch isEmpty.
		"only a call that filled its buffer (FULL) doubles the next one, never one that its slice ended"
		cursor perCall > before ifTrue: [ self assert: previous equals: before ].
		previous := batch size.
		ranges addAll: batch ] ] ensure: [ process terminate ].
	self assert: ranges asArray equals: expected.
	self assert: counter > 0.
	"without slices: 3 calls (16, 32 and 13 matches)"
	self assert: cursor calls > 3
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testModeThreeFallsBack [
	"Mode 3 (utf32: true) over a WideString that holds surrogates: the first call answers that the subject is not UTF-32 and the cursor goes on in mode 2, as matchesIn: does, by every pull. A surrogate put in a read-only subject after the first call (as in PCRE2Utf8Test>>testModeThreeCopiesTheSubject) makes a later call fall back: the cursor goes on from where it was"

	| regex subject cursor count |
	subject := WideString new: 600.
	1 to: 600 do: [ :i | subject at: i put: (i \\ 7 = 0
				 ifTrue: [ Character value: 16rD800 + (i \\ 5) ]
				 ifFalse: [ $a ]) ].
	regex := PCRE2 compile: 'a+' asWideString options: (PCRE2Options new
			          utf32: true;
			          yourself).
	self assert: (regex matchesIn: subject) size equals: 86.
	self assertCursorsOf: regex in: subject by: #( #next #nextBatch #mixed #do ).
	"a later call"
	subject := (self stringOf: #( 16r3BB )) , (String new: 6000 withAll: $a).
	subject beReadOnlyObject.
	regex := PCRE2 compile: '.' options: (PCRE2Options new
			          utf32: true;
			          yourself).
	cursor := regex rangeCursorIn: subject.
	self assert: cursor next equals: (1 to: 1).
	subject beWritableObject.
	subject at: subject size put: (Character value: 16rD800).
	subject beReadOnlyObject.
	count := 1.
	cursor do: [ :each |
		count := count + 1.
		self assert: each equals: (count to: count) ].
	self assert: count equals: 6001
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testNewSessionInTheMiddle [
	"After a new session (an image restart) the next call compiles the pattern again and goes on from where the cursor was: no match twice, none lost"

	| regex cursor starts compiles |
	regex := PCRE2 compile: 'a'.
	cursor := regex matchCursorIn: (String new: 10000 withAll: $a).
	starts := OrderedCollection new.
	100 timesRepeat: [ starts add: cursor next start ].
	compiles := PCRE2 statistics at: #compiles.
	PCRE2Primitives testHook: #session value: Object new.
	cursor do: [ :each | starts add: each start ].
	self assert: starts asArray equals: (1 to: 10000) asArray.
	self assert: (PCRE2 statistics at: #compiles) equals: compiles + 1
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testTestdata [
	"PCRE2's own test data: testoutput1 in modes 0 and 2, the UTF blocks of testoutput4 in modes 1 and 3; for every subject the cursor answers what matchesIn: answers (skipped without PCRE2_TESTDATA_DIR)"

	| data subjects |
	data := PCRE2TestdataTest new.
	data engine: engine.
	subjects := 0.
	{
		{ 'testoutput1'. #( 0 2 ). false }.
		{ 'testoutput4'. #( 1 3 ). true } } do: [ :file |
		(data blocksOf: file first) do: [ :block |
			| utf |
			utf := ((block at: 2) substrings: ',') anySatisfy: [ :each | each trimBoth = 'utf' ].
			(utf = file third and: [ (block at: 4) isNil ]) ifTrue: [
				file second do: [ :mode | subjects := subjects + (self testdataBlock: block utf: utf mode: mode with: data) ] ] ] ].
	self assert: subjects > 3000
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testTimeout [
	"The timeout is checked between two calls: at a pull, which closes the cursor"

	| regex cursor |
	regex := PCRE2 compile: '(?m)(\w+\s?)*$'.
	regex matchContext: (PCRE2MatchContext new timeSlice: 2; timeout: 20 milliSeconds; yourself).
	cursor := regex rangeCursorIn: (self lines: 200 of: 16).
	self should: [ cursor upToEnd ] raise: PCRE2MatchTimeout.
	self assert: cursor isClosed
]

{ #category : 'tests' }
PCRE2MatchCursorTest >> testWidening [
	"A ByteString subject that a pull made a WideString goes on in mode 2 from the same place; a pattern wider than its ByteString subject goes on as a WideString after the first call"

	| regex subject cursor ranges |
	regex := PCRE2 compile: 'a'.
	subject := String new: 100 withAll: $a.
	cursor := regex rangeCursorIn: subject.
	ranges := OrderedCollection new.
	20 timesRepeat: [ ranges add: cursor next ].
	self assert: cursor calls equals: 2.
	subject at: 100 put: (Character value: 955).
	self assert: subject isWideString.
	cursor do: [ :each | ranges add: each ].
	self assert: ranges asArray equals: ((1 to: 99) collect: [ :i | i to: i ]).
	regex := PCRE2 compile: (self stringOf: #( 91 94 955 32 93 43 )).
	subject := String new: 30000 streamContents: [ :stream | 10000 timesRepeat: [ stream nextPutAll: 'ab ' ] ].
	self assertCursorsOf: regex in: subject by: #( #next #nextBatch #do )
]

{ #category : 'helpers' }
PCRE2MatchCursorTest >> testdataBlock: block utf: utf mode: mode with: data [
	"Compare the cursors with matchesIn: on the subjects of one block in a mode; answer the subjects compared"

	| options pattern regex count |
	options := data optionsOf: (block at: 2) mode: mode.
	options ifNil: [ ^ 0 ].
	pattern := utf
		           ifTrue: [ PCRE2Utf8 decode: (block at: 1) asByteArray ]
		           ifFalse: [ block at: 1 ].
	pattern ifNil: [ ^ 0 ].
	regex := PCRE2Regex new setPattern: (mode = 0
			          ifTrue: [ pattern ]
			          ifFalse: [ self wide: pattern ]) options: options.
	[ regex codeFor: mode variant: #search ]
		on: PCRE2CompileError
		do: [ :e | ^ 0 ].
	count := 0.
	(block at: 3) do: [ :case |
		((case at: 1) includesSubstring: '\=') ifFalse: [
			(data decode: (case at: 1) trimBoth utf: utf) ifNotNil: [ :subject |
				(mode = 0 and: [ subject isOctetString not ]) ifFalse: [
					self assertCursorsOf: regex in: (data subject: subject mode: mode) by: #( #mixed ).
					count := count + 1 ] ] ] ].
	^ count
]
