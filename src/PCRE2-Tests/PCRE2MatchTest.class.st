"
I test matching: every kind of subject (ByteString, ByteSymbol, WideString, WideSymbol, Text, raw ByteArray), intervals and groups, empty matches and the newline rules, `startingAt:`, `matches:`, `matchesPrefix:`, `search:` and `matchAt:in:`, searches over many calls, a ByteString that becomes a WideString between two searches, and re-entrancy: a block that searches with the same regex does not disturb the outer search.
"
Class {
	#name : 'PCRE2MatchTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'running' }
PCRE2MatchTest >> setUp [
	super setUp.
	self requirePlugin
]

{ #category : 'tests' }
PCRE2MatchTest >> testEmptyMatches [
	| regex crlf |
	regex := PCRE2 compile: 'a*'.
	self assert: (regex matchingRangesIn: 'baaac') equals: { 1 to: 0. 2 to: 4. 5 to: 4. 6 to: 5 }.
	self assert: ((regex matchesIn: 'baaac') collect: [ :each | each string ]) equals: #( '' 'aaa' '' '' ).
	self assert: (regex firstMatchIn: 'b') isEmpty.
	self assert: (regex firstMatchIn: 'b') stop equals: 0.
	"an empty match never starts between CR and LF (newline ANYCRLF)"
	crlf := 'a' , String crlf , 'b'.
	self assert: ((PCRE2 compile: '') matchingRangesIn: crlf) equals: { 1 to: 0. 2 to: 1. 4 to: 3. 5 to: 4 }.
	self assert: ((PCRE2 compile: '^' options: #( #multiline )) matchingRangesIn: crlf) equals: { 1 to: 0. 4 to: 3 }.
	self assert: ((PCRE2 compile: '^b' options: #( #multiline )) firstMatchIn: 'a' , String cr , 'b') interval equals: (3 to: 3)
]

{ #category : 'tests' }
PCRE2MatchTest >> testGroups [
	| match |
	match := (PCRE2 compile: '(a)|(b)') firstMatchIn: 'xb'.
	self assert: match groupCount equals: 2.
	self assert: (match at: 0) equals: 'b'.
	self assert: (match at: 1) isNil.
	self assert: (match at: 2) equals: 'b'.
	self deny: (match isSet: 1).
	self assert: (match isSet: 2).
	self assert: match groups equals: #( nil 'b' ).
	self assert: (match intervalAt: 1) isNil.
	self assert: (match intervalAt: 2) equals: (2 to: 2).
	self assert: (match startAt: 2) equals: 2.
	self assert: (match stopAt: 2) equals: 2.
	self assert: (match startAt: 1) isNil.
	self assert: match offsets asArray equals: #( 1 2 16rFFFFFFFF 16rFFFFFFFF 1 2 ).
	self should: [ match at: 3 ] raise: SubscriptOutOfBounds.
	self should: [ match at: -1 ] raise: SubscriptOutOfBounds.
	self should: [ match at: 1.5 ] raise: Error.
	match := (PCRE2 compile: '(?<y>\d{4})-(?<m>\d\d)-(?<d>\d\d)') firstMatchIn: 'due 2026-12-02, paid 2026-12-24'.
	self assert: match string equals: '2026-12-02'.
	self assert: (match at: 1) equals: '2026'.
	self assert: (match at: 'm') equals: '12'.
	self assert: match interval equals: (5 to: 14).
	self assert: match start equals: 5.
	self assert: match stop equals: 14.
	self assert: (match namedGroups at: 'd') equals: '02'.
	self assert: match printString equals: 'a PCRE2Match(''2026-12-02'' at 5 to: 14)'.
	self assert: ((match regex matchesIn: 'due 2026-12-02, paid 2026-12-24') collect: [ :each | each at: 'd' ]) equals: #( '02' '24' )
]

{ #category : 'tests' }
PCRE2MatchTest >> testManyCalls [
	"More matches than one call delivers (4096): every one, once, in order"

	| regex subject ranges count |
	regex := PCRE2 compile: 'a'.
	subject := String new: 10000 withAll: $a.
	ranges := regex matchingRangesIn: subject.
	self assert: ranges size equals: 10000.
	self assert: ranges equals: ((1 to: 10000) collect: [ :i | i to: i ]) asArray.
	self assert: (regex countIn: subject) equals: 10000.
	self assert: (regex countIn: (self wide: subject)) equals: 10000.
	count := 0.
	regex matchesIn: subject do: [ :each |
		count := count + 1.
		self assert: each start equals: count ].
	self assert: count equals: 10000.
	self assert: (regex matchesIn: subject collect: [ :each | each start ]) last equals: 10000
]

{ #category : 'tests' }
PCRE2MatchTest >> testPromotion [
	"The width of a subject is looked at every time: a ByteString that becomes a WideString"

	| regex subject |
	regex := PCRE2 compile: '\w+'.
	subject := 'abc def' copy.
	self assert: (regex firstMatchIn: subject) string equals: 'abc'.
	subject at: 1 put: (Character value: 955).
	self assert: subject isWideString.
	self assert: (regex firstMatchIn: subject) string equals: (self stringOf: #( 955 98 99 )).
	self assert: (regex matchingRangesIn: subject) equals: { 1 to: 3. 5 to: 7 }
]

{ #category : 'tests' }
PCRE2MatchTest >> testPromotionDuringSearch [
	"A ByteString that becomes a WideString between two primitive calls of one search (more than 4096 matches, so more than one call) goes on in mode 2"

	| regex subject count |
	regex := PCRE2 compile: 'a'.
	subject := String new: 10000 withAll: $a.
	count := 0.
	regex matchesIn: subject do: [ :each |
		count := count + 1.
		each start = 1 ifTrue: [ subject at: 1 put: (Character value: 955) ] ].
	self assert: subject isWideString.
	self assert: count equals: 10000.
	"the matches found after the promotion are those of the WideString"
	subject := String new: 10000 withAll: $a.
	count := 0.
	regex matchesIn: subject do: [ :each |
		each start = 1 ifTrue: [ subject at: 9000 put: (Character value: 955) ].
		count := count + 1 ].
	self assert: count equals: 9999
]

{ #category : 'tests' }
PCRE2MatchTest >> testReentrancy [
	"A block that searches with the same regex, or with the same pattern through PCRE2RegexCache, does not disturb the outer search"

	| regex subject plain nested |
	regex := PCRE2 compile: '\d+'.
	subject := String new: 6000 streamContents: [ :stream | 1 to: 1000 do: [ :i | stream print: i; space ] ].
	plain := regex matchesIn: subject collect: [ :each | each interval ].
	nested := OrderedCollection new.
	regex matchesIn: subject do: [ :each |
		self assert: (regex search: 'x1y').
		self assert: (regex matchesIn: '1 2 3') size equals: 3.
		self assert: ((PCRE2 compile: '\d+') firstMatchIn: subject) interval equals: (1 to: 1).
		self assert: (subject pcre2Search: '\d+') interval equals: (1 to: 1).
		self assert: ('x12' pcre2AllRangesOf: '\d+') equals: { 2 to: 3 }.
		nested add: each interval ].
	self assert: nested asArray equals: plain.
	self assert: plain size equals: 1000
]

{ #category : 'tests' }
PCRE2MatchTest >> testStartingAt [
	| regex |
	regex := PCRE2 compile: '\d'.
	self assert: (regex firstMatchIn: 'a1b2' startingAt: 3) interval equals: (4 to: 4).
	self assert: (regex firstMatchIn: 'a1b2' startingAt: 2) interval equals: (2 to: 2).
	self assert: (regex firstMatchIn: 'a1b2' startingAt: 5) isNil.
	self should: [ regex firstMatchIn: 'a1b2' startingAt: 6 ] raise: PCRE2ArgumentError.
	self should: [ regex firstMatchIn: 'a1b2' startingAt: 0 ] raise: PCRE2ArgumentError.
	self should: [ regex firstMatchIn: 'a1b2' startingAt: nil ] raise: PCRE2ArgumentError.
	"a lookbehind sees the characters before the start"
	self assert: ((PCRE2 compile: '(?<=a)b') firstMatchIn: 'ab' startingAt: 2) interval equals: (2 to: 2).
	self assert: ((PCRE2 compile: '\bb') firstMatchIn: 'ab' startingAt: 2) isNil
]

{ #category : 'tests' }
PCRE2MatchTest >> testSubjects [
	| regex match wide |
	regex := PCRE2 compile: '\d+'.
	wide := self stringOf: #( 955 49 50 ).
	{
		('a12' -> '12').
		(#a12 -> '12').
		((self wide: 'a12') -> '12').
		(wide -> '12').
		(wide asSymbol -> '12').
		('a12' asText -> '12').
		((self stringOf: #( 955 49 50 )) asText -> '12') } do: [ :each |
		match := regex firstMatchIn: each key.
		self assert: match interval equals: (2 to: 3).
		self assert: match string equals: each value.
		self assert: match string isSymbol not ].
	"raw bytes: the substrings are ByteArrays"
	match := regex firstMatchIn: #[ 97 49 50 255 ].
	self assert: match interval equals: (2 to: 3).
	self assert: match string equals: #[ 49 50 ].
	"what is not a subject"
	{ 42. nil. #( 1 2 ). WordArray new: 2. Object new } do: [ :each |
		self should: [ regex search: each ] raise: PCRE2SubjectError ].
	self assert: ([ regex search: 42 ] on: PCRE2SubjectError do: [ :e | e subject ]) equals: 42
]

{ #category : 'tests' }
PCRE2MatchTest >> testSubclassSubjects [
	"A subject of a subclass of ByteString, WideString or ByteArray (the plugin takes the exact classes only) is matched as a copy of its units, in the mode of its width: the matches of its class, the subject itself in them"

	| regex utf32 |
	regex := PCRE2 compile: '\d+'.
	utf32 := PCRE2 compile: '\d+' options: (PCRE2Options new utf32: true; yourself).
	{ 'a12b3'. self wide: 'a12b3'. self stringOf: #( 955 49 50 98 51 ). 'a12b3' asByteArray } do: [ :each |
		| subject expected |
		subject := self subclassInstance: each.
		self deny: subject class identicalTo: each class.
		expected := regex matchingRangesIn: each.
		self assert: expected equals: { 2 to: 3. 5 to: 5 }.
		self assert: (regex matchingRangesIn: subject) equals: expected.
		self assert: ((regex matchesIn: subject) collect: [ :match | match interval ]) equals: expected.
		self assert: (regex firstMatchIn: subject) subject identicalTo: subject.
		self assert: (regex countIn: subject) equals: 2.
		self assert: ((regex split: subject) collect: [ :piece | piece asArray ]) equals: ((regex split: each) collect: [ :piece | piece asArray ]).
		each isString ifTrue: [
			self assert: (utf32 matchingRangesIn: subject) equals: expected.
			self assert: (subject pcre2AllRangesOf: '\d+') equals: expected ] ]
]

{ #category : 'tests' }
PCRE2MatchTest >> testTesting [
	| regex |
	regex := PCRE2 compile: '\d+'.
	self assert: (regex matches: '123').
	self deny: (regex matches: '123a').
	self deny: (regex matches: 'a123').
	self assert: (regex matchesPrefix: '123a').
	self deny: (regex matchesPrefix: 'a123').
	self assert: (regex search: 'a123').
	self deny: (regex search: 'abc').
	self deny: (regex search: '').
	self assert: (regex matchAt: 2 in: 'a12') string equals: '12'.
	self assert: (regex matchAt: 1 in: 'a12') isNil.
	self assert: (regex matchAt: 3 in: 'a12') string equals: '2'.
	self assert: (regex matches: (self wide: '123')).
	self assert: ((PCRE2 compile: 'a|ab') matches: 'ab').
	self assert: ((PCRE2 compile: '') matches: '').
	self assert: (regex countIn: 'a1b22c333') equals: 3.
	self assert: (regex matchesIn: 'abc') isEmpty
]
