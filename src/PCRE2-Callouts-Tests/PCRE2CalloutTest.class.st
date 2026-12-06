"
I test PCRE2's callouts answered by a Smalltalk block (the group `Callouts`, `PCRE2MatchContext>>#callout:`), through the VM's callback kit: numbered, string and automatic callouts, their values (positions, captures, mark), the answers (go on, fail, abort, a bad answer), an error in the block, a search inside a callout, the JIT and the interpreter giving the same callouts, and the refusal where the kit has no backend.
"
Class {
	#name : 'PCRE2CalloutTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Callouts-Tests',
	#package : 'PCRE2-Callouts-Tests'
}

{ #category : 'helpers' }
PCRE2CalloutTest >> live [

	^ CallbackKit liveOperationsFor: PCRE2Primitives
]

{ #category : 'helpers' }
PCRE2CalloutTest >> regex: aPattern callout: aBlock [

	^ self regex: aPattern options: #(  ) callout: aBlock
]

{ #category : 'helpers' }
PCRE2CalloutTest >> regex: aPattern options: options callout: aBlock [

	^ (PCRE2 compile: aPattern options: options)
		  matchContext: (PCRE2MatchContext new
				   callout: aBlock;
				   yourself);
		  yourself
]

{ #category : 'helpers' }
PCRE2CalloutTest >> requireBackend [

	self requirePlugin.
	(CallbackKit isAvailableFor: PCRE2Primitives) ifFalse: [ self skip: 'the PCRE2Plugin cannot call back on this VM' ]
]

{ #category : 'tests' }
PCRE2CalloutTest >> testAbortAndBadAnswers [
	"#abort ends the search with PCRE2's -37; a negative Integer with that code; an answer of another kind is an error of the block"

	| seen error |
	self requireBackend.
	seen := 0.
	error := [ (self regex: '\w+(?C1)' callout: [ :c | (seen := seen + 1) = 2 ifTrue: [ #abort ] ifFalse: [ 0 ] ]) matchesIn: 'ab cd ef' ]
		         on: PCRE2MatchError
		         do: [ :e | e ].
	self assert: (error isKindOf: PCRE2MatchError).
	self assert: error code equals: -37.
	self assert: seen equals: 2.
	error := [ (self regex: '\w+(?C1)' callout: [ :c | Object new ]) matchesIn: 'ab' ] on: PCRE2ArgumentError do: [ :e | e ].
	self assert: (error isKindOf: PCRE2ArgumentError).
	self assert: self live equals: 0
]

{ #category : 'tests' }
PCRE2CalloutTest >> testAutoCalloutAndCallouts [
	"autoCallout: a callout before every item (number 255); callouts lists a pattern's callouts"

	| regex positions infos |
	self requireBackend.
	positions := OrderedCollection new.
	regex := (PCRE2 compile: 'ab' options: (PCRE2Options new
				   autoCallout: true;
				   yourself))
		         matchContext: (PCRE2MatchContext new
				          callout: [ :c |
					          self assert: c number equals: 255.
					          positions add: c patternPosition.
					          0 ];
				          yourself);
		         yourself.
	self assert: (regex matchesIn: 'xab') size equals: 1.
	self assert: positions asArray equals: #( 0 1 2 ).
	infos := (PCRE2 compile: 'a(?C7)b(?C"tag")') callouts.
	self assert: (infos collect: [ :each | each number ]) asArray equals: #( 7 0 ).
	self assert: infos last string equals: 'tag'.
	self assert: infos first string isNil.
	self assert: infos first patternPosition equals: 6
]

{ #category : 'tests' }
PCRE2CalloutTest >> testErrorInTheBlockReachesTheCaller [
	"An error that the block does not handle reaches the searching process unchanged, with the block on the stack; the search's operation is closed"

	| error |
	self requireBackend.
	error := [ (self regex: '\w+(?C1)' callout: [ :c | 1 / 0 ]) matchesIn: 'ab cd' ] on: ZeroDivide do: [ :e | e ].
	self assert: (error isKindOf: ZeroDivide).
	self assert: self live equals: 0.
	"the regex works afterwards"
	self assert: ((self regex: '\w+(?C1)' callout: [ :c | 0 ]) matchesIn: 'ab cd') size equals: 2
]

{ #category : 'tests' }
PCRE2CalloutTest >> testFailBacktracks [
	"#fail (or a positive Integer) fails the match at this point: no match starts where the block said so"

	| matches |
	self requireBackend.
	matches := (self regex: '\w(?C1)' callout: [ :c | c startMatch = 0 ifTrue: [ #fail ] ifFalse: [ #continue ] ]) matchesIn: 'abc'.
	self assert: (matches collect: [ :m | m string ]) asArray equals: #( 'b' 'c' ).
	matches := (self regex: '\w(?C1)' callout: [ :c | c startMatch = 1 ifTrue: [ 3 ] ifFalse: [ nil ] ]) matchesIn: 'abc'.
	self assert: (matches collect: [ :m | m string ]) asArray equals: #( 'a' 'c' )
]

{ #category : 'tests' }
PCRE2CalloutTest >> testJitAndInterpreterGiveTheSameCallouts [

	| run |
	self requireBackend.
	run := [ :jit |
	       | seen regex |
	       seen := OrderedCollection new.
	       regex := self regex: '(\w+)(?C1)\s(?C2)' callout: [ :c |
		                seen add: {
				                c number.
				                c startMatch.
				                c position }.
		                0 ].
	       regex matchContext useJit: jit.
	       regex matchesIn: 'one two three four'.
	       seen asArray ].
	self assert: (run value: true) equals: (run value: false).
	"(each word's C1 and C2; the last word's C1 once for each length \w+ backtracks to)"
	self assert: (run value: true) size equals: 9
]

{ #category : 'tests' }
PCRE2CalloutTest >> testManyCalloutsAndBatches [
	"A search with more callouts than one call's matches (its buffer fills up): every callout and every match, in order"

	| count matches subject |
	self requireBackend.
	subject := String new: 30000 withAll: $a.
	count := 0.
	matches := (self regex: 'a(?C1)' callout: [ :c |
		            count := count + 1.
		            0 ]) matchesIn: subject.
	self assert: matches size equals: 30000.
	self assert: count equals: 30000.
	self assert: self live equals: 0
]

{ #category : 'tests' }
PCRE2CalloutTest >> testNumberedCallouts [

	| seen matches |
	self requireBackend.
	seen := OrderedCollection new.
	matches := (self regex: '\w+(?C1)' callout: [ :c |
		            seen add: c.
		            0 ]) matchesIn: 'ab cd'.
	self assert: (matches collect: [ :m | m string ]) asArray equals: #( 'ab' 'cd' ).
	self assert: seen size equals: 2.
	self assert: (seen collect: [ :c | c number ]) asArray equals: #( 1 1 ).
	self assert: (seen collect: [ :c | c position ]) asArray equals: #( 2 5 ).
	self assert: (seen collect: [ :c | c startMatch ]) asArray equals: #( 0 3 ).
	self assert: seen first string isNil.
	self deny: seen first isBacktrack
]

{ #category : 'tests' }
PCRE2CalloutTest >> testSearchInsideACallout [
	"A block may search with another regex, or the same one, while its search waits"

	| inner outer counts depth |
	self requireBackend.
	inner := PCRE2 compile: '\d'.
	counts := OrderedCollection new.
	outer := self regex: '\w+(?C1)' callout: [ :c |
		         counts add: (inner matchesIn: 'a1b2c3') size.
		         0 ].
	self assert: (outer matchesIn: 'ab cd ef') size equals: 3.
	self assert: counts asArray equals: #( 3 3 3 ).
	counts := OrderedCollection new.
	depth := 0.
	outer := self regex: '\w+(?C1)' callout: [ :c |
		         depth < 2 ifTrue: [
			         depth := depth + 1.
			         counts add: (outer matchesIn: 'x y') size.
			         depth := depth - 1 ].
		         0 ].
	self assert: (outer matchesIn: 'ab cd') size equals: 2.
	self assert: counts asArray equals: #( 2 2 2 2 2 2 ).
	"the same regex, nested in its own callout: two levels, each of two words"
	self assert: self live equals: 0
]

{ #category : 'tests' }
PCRE2CalloutTest >> testStringCalloutCapturesAndMark [

	| seen |
	self requireBackend.
	(self regex: '(*MARK:mk)(a)(b)(?C"tag")c' callout: [ :c |
		 seen := c.
		 0 ]) matchesIn: 'xabc'.
	self assert: seen number equals: 0.
	self assert: seen string equals: 'tag'.
	self assert: seen captureTop equals: 3.
	self assert: seen captureLast equals: 2.
	self assert: seen captures asArray equals: {
			(2 to: 2).
			(3 to: 3) }.
	self assert: seen mark equals: 'mk'.
	self assert: seen position equals: 3
]

{ #category : 'tests' }
PCRE2CalloutTest >> testUnavailable [
	"Where the kit has no backend (WebAssembly) callout: signals CallbackKitUnavailable"

	self requirePlugin.
	(CallbackKit isAvailableFor: PCRE2Primitives) ifTrue: [ ^ self skip: 'the kit has a backend here' ].
	self should: [ PCRE2MatchContext new callout: [ :c | 0 ] ] raise: CallbackKitUnavailable
]

{ #category : 'tests' }
PCRE2CalloutTest >> testWideSubject [

	| seen |
	self requireBackend.
	seen := OrderedCollection new.
	self
		assert: ((self regex: '\w+(?C1)' callout: [ :c |
				  seen add: c position.
				  0 ]) matchesIn: 'αβ γδ' asWideString) size
		equals: 2.
	self assert: seen asArray equals: #( 2 5 )
]

{ #category : 'helpers' }
PCRE2CalloutTest >> regex: aPattern jit: aBoolean callout: aBlock [

	^ (PCRE2 compile: aPattern)
		  matchContext: (PCRE2MatchContext new
				   useJit: aBoolean;
				   callout: aBlock;
				   yourself);
		  yourself
]

{ #category : 'tests' }
PCRE2CalloutTest >> testAnswersThatMeanSomethingElseAbort [
	"-1 and -2 (PCRE2's no match and partial match) and -1001 .. -1006 (the plugin's own failures) end the search as #abort does: a PCRE2MatchError -37, the block asked once, never an empty answer nor a failure of the plugin (agy's review of workflow 5, cbkit A5)"

	self requireBackend.
	#( true false ) do: [ :jit |
		#( -1 -2 -1001 -1004 -1005 -1006 ) do: [ :answer |
			| calls error |
			calls := 0.
			error := [ (self regex: '\w+(?C1)' jit: jit callout: [ :c | calls := calls + 1. answer ]) matchesIn: 'ab cd' ]
				         on: Error
				         do: [ :e | e ].
			self assert: (error isKindOf: PCRE2MatchError) description: answer printString , ' jit ' , jit printString.
			self assert: error code equals: -37.
			self assert: calls equals: 1 ] ].
	self assert: self live equals: 0
]

{ #category : 'tests' }
PCRE2CalloutTest >> testCalloutsAfterTheCodesWereFreed [
	"callouts compiles the code again when the plugin freed it, as a search does (agy's review of workflow 5, cbkit A7)"

	| regex |
	self requireBackend.
	regex := PCRE2 compile: 'a(?C7)b'.
	self assert: (regex callouts collect: [ :each | each number ]) asArray equals: #( 7 ).
	PCRE2Primitives primFreeAll.
	self assert: (regex callouts collect: [ :each | each number ]) asArray equals: #( 7 )
]

{ #category : 'tests' }
PCRE2CalloutTest >> testCalloutsStringsAsTheBlockSeesThem [
	"callouts answers the strings of the callouts as PCRE2Callout>>#string does: a doubled delimiter stands for one (each of PCRE2's delimiters, testinput2's), and a ByteArray pattern's string is a String (agy's review of workflow 5, cbkit A7)"

	| pattern seen infos |
	self requireBackend.
	pattern := '(?C`a``b`)(?C''a''''b'')(?C"a""b")(?C^a^^b^)(?C%a%%b%)(?C#a##b#)(?C$a$$b$)(?C{a}}b})x'.
	seen := OrderedCollection new.
	(self regex: pattern callout: [ :c | seen add: c string. 0 ]) matchesIn: 'x'.
	infos := (PCRE2 compile: pattern) callouts.
	self assert: (infos collect: [ :each | each string ]) asArray equals: seen asArray.
	self assert: seen asArray equals: #( 'a`b' 'a''b' 'a"b' 'a^b' 'a%b' 'a#b' 'a$b' 'a}b' ).
	infos := (PCRE2 compile: 'a(?C"tag")b' asByteArray) callouts.
	self assert: infos first string equals: 'tag'.
	self assert: infos first string isString.
	infos := (PCRE2 compile: '€(?C"t€g")x') callouts.
	self assert: infos first string equals: 't€g'
]

{ #category : 'tests' }
PCRE2CalloutTest >> testCodesCompiledAndFreedInsideACallout [
	"A block may compile any number of regexes (the plugin's table grows: its array moves), release the searching regex, or free every code: the search goes on with its code, which the plugin frees when the search ends (agy's review of workflow 5, cbkit A1: these crashed the VM)"

	self requireBackend.
	#( true false ) do: [ :jit |
		| compiled regex matches |
		compiled := OrderedCollection new.
		regex := self regex: '(\w+)(?C1)\s+(\w+)' jit: jit callout: [ :c |
			         compiled isEmpty ifTrue: [ 1 to: 300 do: [ :i | compiled add: (PCRE2 compile: 'pat' , i printString) ] ].
			         0 ].
		matches := regex matchesIn: 'one two three four five'.
		self assert: (matches collect: [ :m | m string ]) asArray equals: #( 'one two' 'three four' ).
		self assert: compiled size equals: 300.
		self assert: (((compiled at: 7) matchesIn: 'x pat7 y') collect: [ :m | m string ]) asArray equals: #( 'pat7' ).
		self assert: (((compiled at: 300) matchesIn: 'x pat300 y') collect: [ :m | m string ]) asArray equals: #( 'pat300' ).
		compiled do: [ :each | each release ].
		regex := self regex: '(\w+)(?C1)\s+(\w+)' jit: jit callout: [ :c |
			         regex release.
			         1 to: 20 do: [ :i | PCRE2 compile: 'zz(z)' , i printString ].
			         0 ].
		matches := regex matchesIn: 'one two three four five'.
		self assert: (matches collect: [ :m | m string ]) asArray equals: #( 'one two' 'three four' ).
		regex := self regex: '(\w+)(?C1)\s+(\w+)' jit: jit callout: [ :c |
			         PCRE2Primitives primFreeAll.
			         1 to: 20 do: [ :i | PCRE2 compile: 'yy(y)' , i printString ].
			         0 ].
		matches := regex matchesIn: 'one two three four five'.
		self assert: (matches collect: [ :m | m string ]) asArray equals: #( 'one two' 'three four' ).
		"the regexes work afterwards"
		self assert: ((self regex: '(\w+)(?C1)\s+(\w+)' jit: jit callout: [ :c | 0 ]) matchesIn: 'a b') size equals: 1 ].
	self assert: self live equals: 0
]

{ #category : 'tests' }
PCRE2CalloutTest >> testMatchContextsDifferByTheirCallout [
	"Two match contexts with and without a callout block are not equal (agy's review of workflow 5, cbkit A9)"

	| block |
	self requireBackend.
	block := [ :c | 0 ].
	self deny: (PCRE2MatchContext new callout: block; yourself) equals: PCRE2MatchContext new.
	self assert: (PCRE2MatchContext new callout: block; yourself) equals: (PCRE2MatchContext new callout: block; yourself).
	self assert: (PCRE2MatchContext new callout: block; yourself) hash equals: (PCRE2MatchContext new callout: block; yourself) hash
]

{ #category : 'tests' }
PCRE2CalloutTest >> testQuitClosesTheLiveScans [
	"A scan whose block waits in another process is live until the quit closes it (PCRE2Callouts, registered with the SessionManager; SPEC 4.4, DC-36; agy's review of workflow 5, cbkit A8)"

	| waiting release process result |
	self requireBackend.
	self assert: (SessionManager default hasRegistered: PCRE2Callouts name).
	waiting := Semaphore new.
	release := Semaphore new.
	process := [
	           result := [ (self regex: '\w+(?C1)' callout: [ :c | waiting signal. release wait. 0 ]) matchesIn: 'ab cd' ]
		                     on: Error
		                     do: [ :e | e ] ] forkAt: Processor activePriority + 1.
	waiting wait.
	self assert: self live equals: 1.
	self assert: PCRE2Callouts operations size equals: 1.
	PCRE2Callouts closeAll.
	self assert: self live equals: 0.
	release signal.
	Processor yield.
	self assert: (result isKindOf: CallbackKitAborted).
	self assert: PCRE2Callouts operations isEmpty
]

{ #category : 'tests' }
PCRE2CalloutTest >> testTheCopyCountsAgainstTheTransientBudget [
	"A scan with callouts copies its subject out of object memory: the copy and the records count against the plugin's transient budget, as a scan's widened copy does; over it the search signals PCRE2MatchError -48 and delivers nothing (agy's review of workflow 5, cbkit A8)"

	| calls error |
	self requireBackend.
	calls := 0.
	[
	PCRE2 budgetCompiled: 0 transient: 64 * 1024.
	error := [ (self regex: '\w+(?C1)' callout: [ :c | calls := calls + 1. 0 ]) matchesIn: (String new: 100000 withAll: $a) ]
		         on: PCRE2MatchError
		         do: [ :e | e ].
	self assert: (error isKindOf: PCRE2MatchError).
	self assert: error code equals: -48.
	self assert: calls equals: 0.
	self assert: ((self regex: '\w+(?C1)' callout: [ :c | calls := calls + 1. 0 ]) matchesIn: 'ab cd') size equals: 2 ]
		ensure: [ PCRE2 budgetCompiled: 0 transient: 0 ].
	self assert: calls equals: 2.
	self assert: self live equals: 0
]

{ #category : 'tests' }
PCRE2CalloutTest >> testResumeOfANonOperationIsRefused [
	"The kit's resume sent by hand with something that is not a CallbackKitOperation signals CallbackKitError (agy's review of workflow 5, cbkit A9)"

	self requireBackend.
	#( nil 42 ) do: [ :each |
		self should: [ PCRE2Primitives primCallbackResume: each answer: 1 ] raise: CallbackKitError ]
]
