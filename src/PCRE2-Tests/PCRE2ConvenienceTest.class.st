"
I test the String conveniences (`pcre2Search:`, `pcre2AllRangesOf:`, `pcre2Substitute:with:`... on String, Symbol and Text) and `PCRE2RegexCache`: one regex per pattern and options, whatever the width of the pattern, the least recently used forgotten first, emptied at a new session and by `PCRE2 releaseAll`, a pattern that does not compile not kept (and its error signalled outside the cache's Mutex), and processes sharing the cache.
"
Class {
	#name : 'PCRE2ConvenienceTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'building suites' }
PCRE2ConvenienceTest class >> engines [
	^ #( #any )
]

{ #category : 'running' }
PCRE2ConvenienceTest >> setUp [
	super setUp.
	self requirePlugin
]

{ #category : 'tests' }
PCRE2ConvenienceTest >> testCache [
	| cache regex |
	cache := PCRE2RegexCache default.
	cache empty.
	self assert: cache size equals: 0.
	self assert: ('x1' pcre2Search: '\d+') string equals: '1'.
	self assert: (cache includes: '\d+' options: PCRE2Options default).
	regex := PCRE2 regexFor: '\d+'.
	self assert: (PCRE2 regexFor: '\d+') identicalTo: regex.
	self assert: (PCRE2 regexFor: (self wide: '\d+')) identicalTo: regex.
	self assert: (PCRE2 regexFor: #'\d+') identicalTo: regex.
	self assert: (PCRE2 regexFor: '\d+' asText) identicalTo: regex.
	self assert: cache size equals: 1.
	self deny: (cache regexFor: '\d+' options: PCRE2Options caseless) identicalTo: regex.
	self assert: cache size equals: 2.
	"a regex is used as it is"
	regex := PCRE2 compile: 'z'.
	self assert: (PCRE2 regexFor: regex) identicalTo: regex.
	self assert: cache size equals: 2.
	PCRE2 releaseAll.
	self assert: cache size equals: 0.
	self assert: ('a1b2' pcre2AllRangesOf: '\d') equals: { 2 to: 2. 4 to: 4 }
]

{ #category : 'tests' }
PCRE2ConvenienceTest >> testCacheConcurrency [
	"Processes sharing the cache each get the regex of their pattern"

	| cache done results processes |
	cache := PCRE2RegexCache new.
	cache capacity: 4.
	done := Semaphore new.
	results := Array new: 4.
	processes := (1 to: 4) collect: [ :p |
		             [
		             | ok |
		             ok := true.
		             1 to: 200 do: [ :i |
			             | pattern |
			             pattern := (i \\ 6) printString , '+'.
			             ok := ok and: [ ((cache regexFor: pattern options: PCRE2Options default) pattern) = pattern ].
			             i \\ 10 = 0 ifTrue: [ Processor yield ] ].
		             results at: p put: ok.
		             done signal ] newProcess ].
	processes do: [ :each |
		each priority: Processor activePriority - 1.
		each resume ].
	4 timesRepeat: [ self assert: (done waitTimeoutSeconds: 60) not ].
	self assert: results equals: #( true true true true ).
	self assert: cache size equals: 4
]

{ #category : 'tests' }
PCRE2ConvenienceTest >> testCacheEviction [
	| cache a b |
	cache := PCRE2RegexCache new.
	cache capacity: 3.
	a := cache regexFor: 'a' options: PCRE2Options default.
	b := cache regexFor: 'b' options: PCRE2Options default.
	cache regexFor: 'c' options: PCRE2Options default.
	"a is used again: b is now the least recently used"
	self assert: (cache regexFor: 'a' options: PCRE2Options default) identicalTo: a.
	cache regexFor: 'd' options: PCRE2Options default.
	self assert: cache size equals: 3.
	self assert: (cache includes: 'a' options: PCRE2Options default).
	self deny: (cache includes: 'b' options: PCRE2Options default).
	self deny: (cache regexFor: 'b' options: PCRE2Options default) identicalTo: b.
	self deny: (cache includes: 'c' options: PCRE2Options default).
	cache capacity: 1.
	self assert: cache size equals: 1.
	self assert: (cache includes: 'b' options: PCRE2Options default).
	self assert: PCRE2RegexCache default capacity equals: 64.
	self should: [ cache capacity: 0 ] raise: PCRE2ArgumentError
]

{ #category : 'tests' }
PCRE2ConvenienceTest >> testCacheSession [
	"A new session empties the cache: its codes belong to the old one"

	| cache regex |
	cache := PCRE2RegexCache new.
	regex := cache regexFor: 'a' options: PCRE2Options default.
	self assert: cache size equals: 1.
	PCRE2Primitives testHook: #session value: Object new.
	self assert: cache size equals: 0.
	self deny: (cache regexFor: 'a' options: PCRE2Options default) identicalTo: regex
]

{ #category : 'tests' }
PCRE2ConvenienceTest >> testCompileErrorBlocksNobody [
	"A compile error is signalled outside the cache's Mutex: while a process sits in its handler (or a debugger), another process gets its regex"

	| cache inHandler release result deadline |
	cache := PCRE2RegexCache new.
	inHandler := Semaphore new.
	release := Semaphore new.
	[
	[ cache regexFor: 'a(' options: PCRE2Options default ]
		on: PCRE2CompileError
		do: [ :error |
			inHandler signal.
			release wait.
			error return: nil ] ] forkAt: Processor activePriority.
	[
	self deny: (inHandler waitTimeoutSeconds: 10).
	[ result := cache regexFor: 'b' options: PCRE2Options default ] forkAt: Processor activePriority.
	deadline := Time millisecondClockValue + 5000.
	[ result isNil and: [ Time millisecondClockValue < deadline ] ] whileTrue: [ (Delay forMilliseconds: 5) wait ].
	self assert: result notNil.
	self assert: result pattern equals: 'b' ] ensure: [ release signal ]
]

{ #category : 'tests' }
PCRE2ConvenienceTest >> testCompileErrorNotKept [
	| cache |
	cache := PCRE2RegexCache new.
	self should: [ cache regexFor: 'a(' options: PCRE2Options default ] raise: PCRE2CompileError.
	self assert: cache size equals: 0.
	self should: [ 'x' pcre2Search: 'a(' ] raise: PCRE2CompileError
]

{ #category : 'tests' }
PCRE2ConvenienceTest >> testStringConveniences [
	| seen lambda |
	self assert: ('a1b22' pcre2AllRangesOf: '\d+') equals: { 2 to: 2. 4 to: 5 }.
	self assert: ('a1b22' pcre2Search: '\d+') interval equals: (2 to: 2).
	self assert: ('ab' pcre2Search: '\d+') isNil.
	self assert: ('a1b22' pcre2Matches: '\w+').
	self deny: ('a1 b22' pcre2Matches: '\w+').
	self assert: (('a1b22' pcre2AllMatches: '\d+') collect: [ :each | each string ]) equals: #( '1' '22' ).
	seen := OrderedCollection new.
	'a1b22' pcre2Matches: '\d+' do: [ :each | seen add: each string ].
	self assert: seen asArray equals: #( '1' '22' ).
	self assert: ('a1b22' pcre2Substitute: '(\d+)' with: '<$1>') equals: 'a<1>b<22>'.
	self assert: ('a1b22' pcre2Replace: '\d+' with: '$') equals: 'a$b$'.
	self assert: ('a, b,c' pcre2Split: '\s*,\s*') equals: #( 'a' 'b' 'c' ).
	"Symbols, WideStrings and Texts"
	self assert: (#a1b pcre2Search: '\d') string equals: '1'.
	lambda := self stringOf: #( 16r3BB ).
	self assert: (('a' , lambda , 'b') pcre2AllRangesOf: '\p{Greek}') equals: { 2 to: 2 }.
	self assert: ('a1b22' asText pcre2AllRangesOf: '\d+') equals: { 2 to: 2. 4 to: 5 }.
	self assert: ('a1b22' asText pcre2Search: '\d+') string equals: '1'.
	self assert: ('a1b22' asText pcre2Matches: '\w+').
	self assert: ('a1b22' asText pcre2Substitute: '\d' with: '#') equals: 'a#b##'.
	self assert: ('a1b22' asText pcre2Replace: '\d' with: '$') equals: 'a$b$$'.
	self assert: ('a,b' asText pcre2Split: ',') equals: #( 'a' 'b' ).
	self assert: ('a1' asText pcre2AllMatches: '\d') size equals: 1.
	seen := OrderedCollection new.
	'a1' asText pcre2Matches: '\d' do: [ :each | seen add: each ].
	self assert: seen size equals: 1.
	"the receiver as a pattern: a new regex each time"
	self assert: ('\d+' pcre2Regex matchingRangesIn: 'a12') equals: { 2 to: 3 }.
	self deny: '\d+' pcre2Regex identicalTo: '\d+' pcre2Regex.
	self assert: ('abc' pcre2RegexIgnoringCase search: 'xABCx').
	self assert: ('abc' asText pcre2RegexIgnoringCase search: 'xABCx').
	self assert: ('a.c' asText pcre2Regex search: 'abc').
	"a PCRE2Regex as the pattern"
	self assert: ('aBc' pcre2Search: ('b' pcre2RegexIgnoringCase)) string equals: 'B'
]
