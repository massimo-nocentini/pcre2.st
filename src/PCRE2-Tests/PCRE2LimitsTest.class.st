"
I test the limits of a search (ReDoS): the match limit of `PCRE2MatchContext strict`, the heap limit, the timeout checked between time slices (the time spent in the plugin only, not in the blocks), other processes running during a long search, two processes searching with the same regex at once, and which regexes are cut into windows.

The long search is `(?m)(\w+\s?)*$` over lines of `a` and a `#`: it tries every start position of a line at length (a catastrophic backtrack) and matches once at its end, so it takes many time slices with the JIT and with the interpreter.
"
Class {
	#name : 'PCRE2LimitsTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'helpers' }
PCRE2LimitsTest >> lines: count of: length [
	"count lines of length a, a # and a LF"

	| line |
	line := (String new: length withAll: $a) , '#' , String lf.
	^ String new: count * line size streamContents: [ :stream | count timesRepeat: [ stream nextPutAll: line ] ]
]

{ #category : 'helpers' }
PCRE2LimitsTest >> longRegex [
	^ PCRE2 compile: '(?m)(\w+\s?)*$'
]

{ #category : 'running' }
PCRE2LimitsTest >> setUp [
	super setUp.
	self requirePlugin
]

{ #category : 'tests' }
PCRE2LimitsTest >> testConcurrentSearches [
	"Two processes search with the same regex, interleaved between time slices: each gets its own answers"

	| regex subjects expected answers done order |
	regex := self longRegex.
	regex matchContext: (PCRE2MatchContext new timeSlice: 1; yourself).
	subjects := { self lines: 40 of: 13. self lines: 25 of: 12 }.
	expected := subjects collect: [ :each | regex matchingRangesIn: each ].
	answers := Array new: 2.
	order := OrderedCollection new.
	done := Semaphore new.
	1 to: 2 do: [ :i |
		[
		[ answers at: i put: (regex matchesIn: (subjects at: i) collect: [ :each |
				  order add: i.
				  each interval ]) ] ensure: [ done signal ] ] forkAt: Processor activePriority ].
	2 timesRepeat: [ self assert: (done waitTimeoutSeconds: 60) not ].
	self assert: answers first equals: expected first.
	self assert: answers last equals: expected last.
	self assert: expected first size equals: 41.
	self assert: expected last size equals: 26.
	"they took turns: the second started delivering before the first was done"
	self assert: (order indexOf: 2) < (order lastIndexOf: 1)
]

{ #category : 'tests' }
PCRE2LimitsTest >> testHeapLimit [
	"Deep backtracking over a long subject: the JIT runs out of its stack, the plugin retries with a larger one and then with the interpreter, whose heap limit ends it"

	| regex error |
	regex := PCRE2 compile: '^((a)|b)*\d'.
	regex matchContext: (PCRE2MatchContext new heapLimit: 1024; jitStackLimit: 64; yourself).
	error := [ regex search: (String new: (self size: 200000) withAll: $a) ] on: PCRE2LimitExceeded do: [ :e | e ].
	self assert: error class identicalTo: PCRE2LimitExceeded.
	self assert: error limitName equals: #heap.
	self assert: error code equals: -63
]

{ #category : 'tests' }
PCRE2LimitsTest >> testMatchLimit [
	| regex error |
	regex := PCRE2 compile: '(a+)+$'.
	regex matchContext: PCRE2MatchContext strict.
	error := [ regex search: (String new: 40 withAll: $a) , '!' ] on: PCRE2Error do: [ :e | e ].
	self assert: error class identicalTo: PCRE2LimitExceeded.
	self assert: error limitName equals: #match.
	self assert: error messageText equals: 'match limit exceeded'.
	"anchored at the start: one position, the same answer"
	regex := PCRE2 compile: '^(\w+\s?)*$'.
	regex matchContext: (PCRE2MatchContext new matchLimit: 100000; yourself).
	self should: [ regex search: (String new: 30 withAll: $a) , '!' ] raise: PCRE2LimitExceeded.
	"below the limit, an answer"
	self assert: (regex search: (String new: 30 withAll: $a))
]

{ #category : 'tests' }
PCRE2LimitsTest >> testOtherProcessesRun [
	"During a long search, a process of the same priority runs between time slices"

	| regex counter process ranges |
	regex := self longRegex.
	regex matchContext: (PCRE2MatchContext new timeSlice: 2; yourself).
	counter := 0.
	process := [ [ counter := counter + 1. Processor yield ] repeat ] forkAt: Processor activePriority.
	[ ranges := regex matchingRangesIn: (self lines: 60 of: 14) ] ensure: [ process terminate ].
	self assert: ranges size equals: 61.
	self assert: counter > 0
]

{ #category : 'tests' }
PCRE2LimitsTest >> testSlicesGiveTheSameAnswers [
	| subject regex plain |
	subject := self lines: 30 of: 12.
	regex := self longRegex.
	regex matchContext: (PCRE2MatchContext new timeSlice: 0; yourself).
	plain := regex matchingRangesIn: subject.
	#( 1 5 50 ) do: [ :slice |
		regex matchContext: (PCRE2MatchContext new timeSlice: slice; yourself).
		self assert: (regex matchingRangesIn: subject) equals: plain ].
	regex matchContext: nil.
	self assert: (regex matchingRangesIn: subject) equals: plain
]

{ #category : 'tests' }
PCRE2LimitsTest >> testTimeout [
	| regex error |
	regex := self longRegex.
	regex matchContext: (PCRE2MatchContext new timeSlice: 2; timeout: 20 milliSeconds; yourself).
	error := [ regex countIn: (self lines: 200 of: 16) ] on: PCRE2LimitExceeded do: [ :e | e ].
	self assert: error class identicalTo: PCRE2MatchTimeout.
	self assert: error limitName equals: #time.
	self assert: error elapsed >= 20 milliSeconds
]

{ #category : 'tests' }
PCRE2LimitsTest >> testTimeoutCountsOnlyThePlugin [
	"smalltalk-4: the timeout counts the time spent in the plugin, not the time of the block between two calls: a block that waits 60 ms at each of the 3 calls of 10,000 matches (180 ms) does not time out a search whose calls take a few milliseconds, with a timeout of 100 ms (the old wall clock signalled PCRE2MatchTimeout at the second call)"

	| regex subject count operation |
	regex := PCRE2 compile: '\d+'.
	regex matchContext: (PCRE2MatchContext new
			 timeout: 100 milliSeconds;
			 yourself).
	subject := String new: 30000 streamContents: [ :stream | 10000 timesRepeat: [ stream nextPutAll: '12 ' ] ].
	count := 0.
	regex matchesIn: subject do: [ :each |
		count := count + 1.
		count \\ 4096 = 1 ifTrue: [ (Delay forMilliseconds: 60) wait ] ].
	self assert: count equals: 10000.
	"what the operation counts: its calls only"
	operation := regex
		             operationOn: subject
		             variant: #search
		             from: 1
		             max: nil.
	count := 0.
	operation collect: [ :each | each ] do: [ :each |
		count := count + 1.
		count \\ 4096 = 1 ifTrue: [ (Delay forMilliseconds: 60) wait ] ].
	self assert: operation calls equals: 3.
	self assert: operation spent < 100 milliSeconds
]

{ #category : 'tests' }
PCRE2LimitsTest >> testTimeoutOfASubstitution [
	"A substitution times out like a search: the time of its calls of primitiveSubstitute"

	| regex error |
	regex := self longRegex.
	regex matchContext: (PCRE2MatchContext new timeSlice: 2; timeout: 20 milliSeconds; yourself).
	error := [ regex copy: (self lines: 200 of: 16) substituting: 'x' ] on: PCRE2LimitExceeded do: [ :e | e ].
	self assert: error class identicalTo: PCRE2MatchTimeout.
	self assert: error elapsed >= 20 milliSeconds.
	self assert: (error messageText includesSubstring: 'in the plugin')
]

{ #category : 'tests' }
PCRE2LimitsTest >> testWindowable [
	"Windows of start positions need JIT code and a pattern that allows them"

	self deny: (PCRE2 compile: '\Gx') isWindowable.
	self deny: (PCRE2 compile: '^x') isWindowable.
	self deny: (PCRE2 compile: '(*COMMIT)x') isWindowable.
	self deny: (PCRE2 compile: 'x' options: #( #firstLine )) isWindowable.
	self assert: (PCRE2 compile: '\d+') isWindowable equals: (engine = #jit and: [ PCRE2 jitAvailable ]).
	"the match context counts: no JIT, or no time slices, no windows"
	self deny: ((PCRE2 compile: '\d+')
			 matchContext: (PCRE2MatchContext new useJit: false; yourself);
			 isWindowable).
	self deny: ((PCRE2 compile: '\d+')
			 matchContext: (PCRE2MatchContext new timeSlice: 0; yourself);
			 isWindowable)
]
