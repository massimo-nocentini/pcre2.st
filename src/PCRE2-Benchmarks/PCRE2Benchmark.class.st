"
I measure PCRE2 against itself and Pharo's own regular expressions (Rx), on my class side: `run` (1 MB subjects) or `runSize:` answers a table as text and shows it on the Transcript.

The subjects are made from a fixed seed: a ByteString of words, numbers, e-mail addresses and punctuation; a WideString of the same text with a Greek word now and then; and that WideString as UTF-8 (`PCRE2Utf8`). The searches are find-all (`matchingRangesIn:`) of `\d+`, `[A-Za-z]+@[a-z]+\.com`, an alternation of 100 words, and the caseless literal `pharo`; each is timed with PCRE2's JIT, with its interpreter, and with Rx (`allRangesOfRegexMatches:`, or a caseless `RxMatcher`; not on UTF-8 bytes), and every engine must find the same number of matches. The compile times are the mean of 100 compiles, in microseconds.

The numbers depend on the machine and the VM: the README and docs/PCRE2.md give them with the date, the machine and the VM.
"
Class {
	#name : 'PCRE2Benchmark',
	#superclass : 'Object',
	#category : 'PCRE2-Benchmarks',
	#package : 'PCRE2-Benchmarks'
}

{ #category : 'data' }
PCRE2Benchmark class >> alternation [
	"100 words of the vocabulary, as alternatives"

	^ (self vocabulary first: 100) inject: '' into: [ :all :each |
		  all isEmpty
			  ifTrue: [ each ]
			  ifFalse: [ all , '|' , each ] ]
]

{ #category : 'measuring' }
PCRE2Benchmark class >> bestOf: anInteger milliseconds: aBlock [
	"The fastest of anInteger runs of aBlock, in milliseconds, and its value: { ms. value }"

	| best value |
	best := nil.
	anInteger timesRepeat: [
		| start ms |
		Smalltalk garbageCollect.
		start := Time microsecondClockValue.
		value := aBlock value.
		ms := (Time microsecondClockValue - start) / 1000.0.
		best := best
			        ifNil: [ ms ]
			        ifNotNil: [ best min: ms ] ].
	^ {
		  best.
		  value }
]

{ #category : 'measuring' }
PCRE2Benchmark class >> compileMicroseconds: aPattern options: aPCRE2Options [
	"The mean time of compiling aPattern, in microseconds"

	| start |
	Smalltalk garbageCollect.
	start := Time microsecondClockValue.
	100 timesRepeat: [ (PCRE2 compile: aPattern options: aPCRE2Options) release ].
	^ (Time microsecondClockValue - start) / 100.0
]

{ #category : 'data' }
PCRE2Benchmark class >> greek [
	^ String withAll: (#( 16r3B1 16r3BB 16r3C6 16r3B1 ) collect: [ :each | Character value: each ])
]

{ #category : 'data' }
PCRE2Benchmark class >> options: anArray jit: aBoolean [
	^ (PCRE2Options fromArray: anArray)
		  jit: aBoolean;
		  yourself
]

{ #category : 'printing' }
PCRE2Benchmark class >> print: aNumber on: aStream width: anInteger [
	| text |
	text := aNumber isString
		        ifTrue: [ aNumber ]
		        ifFalse: [ aNumber printShowingDecimalPlaces: 1 ].
	aStream
		nextPutAll: (String new: (anInteger - text size max: 1) withAll: $ );
		nextPutAll: text
]

{ #category : 'running' }
PCRE2Benchmark class >> run [
	"The table for 1 MB subjects"

	^ self runSize: 1000000
]

{ #category : 'running' }
PCRE2Benchmark class >> runSize: anInteger [
	"The table for subjects of about anInteger characters (bytes for UTF-8)"

	| text wide utf8 searches report |
	text := self textOfSize: anInteger wide: false.
	wide := self textOfSize: anInteger wide: true.
	utf8 := PCRE2Utf8 fromString: wide.
	searches := {
		            { '\d+'. '\d+'. #(  ) }.
		            { '[A-Za-z]+@[a-z]+\.com'. '[A-Za-z]+@[a-z]+\.com'. #(  ) }.
		            { '(?:' , self alternation , ')'. '(' , self alternation , ')'. #(  ) }.
		            { 'pharo'. 'pharo'. #( #caseless ) } }.
	report := String streamContents: [ :stream |
		          stream
			          nextPutAll: 'PCRE2 ';
			          nextPutAll: PCRE2 version;
			          nextPutAll: ' (';
			          nextPutAll: (PCRE2 pluginInfo at: #platform);
			          nextPutAll: ', JIT state ';
			          print: (PCRE2 pluginInfo at: #jitState);
			          nextPutAll: '), ';
			          nextPutAll: SystemVersion current version;
			          nextPutAll: ', ';
			          print: anInteger;
			          nextPutAll: ' characters: find-all in ms (best of 3; Rx once), matches';
			          nextPut: Character lf.
		          stream nextPutAll: 'subject     pattern                       JIT   interp       Rx  matches'; nextPut: Character lf.
		          searches do: [ :search |
			          { 'ByteString'. text. 'WideString'. wide. 'UTF-8'. utf8 } pairsDo: [ :name :subject |
				          self search: search in: subject named: name on: stream ] ].
		          stream nextPutAll: 'compile in microseconds (mean of 100)  JIT   interp       Rx'; nextPut: Character lf.
		          searches do: [ :search |
			          stream nextPutAll: (String new: 12 withAll: $ ).
			          stream nextPutAll: ((search first size > 28)
					           ifTrue: [ (search first first: 25) , '...' ]
					           ifFalse: [ search first , (String new: 28 - search first size withAll: $ ) ]).
			          self print: (self compileMicroseconds: search first options: (self options: search third jit: true)) on: stream width: 6.
			          self print: (self compileMicroseconds: search first options: (self options: search third jit: false)) on: stream width: 9.
			          self print: (self rxCompileMicroseconds: search second caseless: search third notEmpty) on: stream width: 9.
			          stream nextPut: Character lf ] ].
	Transcript show: report; flush.
	^ report
]

{ #category : 'measuring' }
PCRE2Benchmark class >> rxCompileMicroseconds: aPattern caseless: aBoolean [
	| start |
	start := Time microsecondClockValue.
	100 timesRepeat: [ RxMatcher forString: aPattern ignoreCase: aBoolean ].
	^ (Time microsecondClockValue - start) / 100.0
]

{ #category : 'measuring' }
PCRE2Benchmark class >> search: search in: aSubject named: aName on: aStream [
	"One line of the table: the times of the JIT, the interpreter and Rx, and the number of matches"

	| jit interpreter rx regex slow |
	regex := PCRE2 compile: search first options: (self options: search third jit: true).
	jit := self bestOf: 3 milliseconds: [ (regex matchingRangesIn: aSubject) size ].
	slow := PCRE2 compile: search first options: (self options: search third jit: false).
	slow matchContext: (PCRE2MatchContext new
			 useJit: false;
			 yourself).
	interpreter := self bestOf: 3 milliseconds: [ (slow matchingRangesIn: aSubject) size ].
	rx := aSubject isString
		      ifTrue: [
			      self bestOf: 1 milliseconds: [
				      (search third notEmpty
					       ifTrue: [ search second asRegexIgnoringCase matchingRangesIn: aSubject ]
					       ifFalse: [ aSubject allRangesOfRegexMatches: search second ]) size ] ]
		      ifFalse: [ { '-'. jit last } ].
	(jit last = interpreter last and: [ jit last = rx last ]) ifFalse: [
		^ self error: 'the engines found ' , { jit last. interpreter last. rx last } printString , ' matches of ' , search first ].
	aStream nextPutAll: aName , (String new: 12 - aName size withAll: $ ).
	aStream nextPutAll: ((search first size > 28)
			 ifTrue: [ (search first first: 25) , '...' ]
			 ifFalse: [ search first , (String new: 28 - search first size withAll: $ ) ]).
	self print: jit first on: aStream width: 6.
	self print: interpreter first on: aStream width: 9.
	self print: rx first on: aStream width: 9.
	self print: jit last printString on: aStream width: 9.
	aStream nextPut: Character lf
]

{ #category : 'data' }
PCRE2Benchmark class >> textOfSize: anInteger wide: aBoolean [
	"About anInteger characters of words, numbers, e-mail addresses and punctuation (a Greek word now and then when aBoolean), from a fixed seed"

	| random words |
	random := Random seed: 20261202.
	words := self vocabulary.
	^ String new: anInteger + 64 streamContents: [ :stream |
		  [ stream position < anInteger ] whileTrue: [
			  | r |
			  r := random nextInteger: 100.
			  r <= 70 ifTrue: [ stream nextPutAll: (words at: (random nextInteger: words size)) ].
			  (r between: 71 and: 80) ifTrue: [ stream print: (random nextInteger: 100000) ].
			  (r between: 81 and: 83) ifTrue: [
				  stream
					  nextPutAll: (words at: (random nextInteger: words size));
					  nextPut: $@;
					  nextPutAll: (words at: (random nextInteger: words size));
					  nextPutAll: '.com' ].
			  (r between: 84 and: 86) ifTrue: [ stream nextPutAll: 'Pharo' ].
			  (r between: 87 and: 95) ifTrue: [ stream nextPutAll: ((words at: (random nextInteger: words size)) capitalized) ].
			  r >= 96 ifTrue: [
				  aBoolean
					  ifTrue: [ stream nextPutAll: self greek ]
					  ifFalse: [ stream nextPutAll: 'PHARO' ] ].
			  stream nextPutAll: ((random nextInteger: 10) = 1
					   ifTrue: [ '. ' ]
					   ifFalse: [ ' ' ]) ] ]
]

{ #category : 'data' }
PCRE2Benchmark class >> vocabulary [
	"200 words"

	^ (1 to: 200) collect: [ :i |
		  | n word |
		  n := i.
		  word := String new: 8 streamContents: [ :stream |
			          [
			          stream nextPut: ('bcdfghklmnprstvz' at: n \\ 16 + 1).
			          n := n // 16.
			          stream nextPut: ('aeiou' at: n \\ 5 + 1).
			          n := n // 5.
			          n > 0 ] whileTrue ].
		  word , 'x' ]
]
