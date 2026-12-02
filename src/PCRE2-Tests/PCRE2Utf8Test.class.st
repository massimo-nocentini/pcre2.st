"
I test UTF-8 subjects (`PCRE2Utf8`, mode 1): the wrapper and its read-only bytes, UTF-8 semantics, byte and character intervals, decoded strings, start indices in characters, invalid UTF-8 (an error with the byte position, or skipped with `invalidUtf: #skip`), and that a walk over every match of a large subject, with its groups, stays linear; with `#skip` the character intervals index the decoded String.
"
Class {
	#name : 'PCRE2Utf8Test',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'tests' }
PCRE2Utf8Test >> testInvalidUtf8 [
	| subject error regex |
	self requirePlugin.
	subject := #[ 97 16rFF 98 ] pcre2Utf8.
	error := [ (PCRE2 compile: '.') matchesIn: subject ]
		         on: PCRE2UtfError
		         do: [ :e | e ].
	self assert: error class identicalTo: PCRE2UtfError.
	self assert: error position equals: 2.
	self assert: (error code between: -23 and: -3).
	error := [ (PCRE2 compile: 'b') search: #[ 97 16rC3 ] pcre2Utf8 ]
		         on: PCRE2UtfError
		         do: [ :e | e ].
	self assert: error position equals: 2.
	regex := PCRE2 compile: '.' options: (PCRE2Options new
			          invalidUtf: #skip;
			          yourself).
	self assert: ((regex matchesIn: subject) collect: [ :each | each byteInterval ]) equals: { 1 to: 1. 3 to: 3 }.
	self assert: ((regex matchesIn: subject) collect: [ :each | each string ]) equals: #( 'a' 'b' )
]

{ #category : 'tests' }
PCRE2Utf8Test >> testByteArrayPattern [
	"A ByteArray pattern is Latin-1 for a ByteString, UTF-8 for a PCRE2Utf8 (as documented)"

	| e |
	self requirePlugin.
	e := self stringOf: #( 233 ).
	self deny: ((PCRE2 compile: #[ 195 169 ]) search: e).
	self assert: ((PCRE2 compile: #[ 195 169 ]) search: (PCRE2Utf8 fromString: e)).
	self assert: ((PCRE2 compile: #[ 233 ]) search: e).
	self should: [ (PCRE2 compile: #[ 233 ]) search: (PCRE2Utf8 fromString: e) ] raise: PCRE2CompileError
]

{ #category : 'tests' }
PCRE2Utf8Test >> testIntervals [
	| subject match lambdaBeta |
	self requirePlugin.
	lambdaBeta := self stringOf: #( 16r3BB 16r3B2 ).
	subject := PCRE2Utf8 fromString: 'a' , lambdaBeta , 'c'.
	match := (PCRE2 compile: '\p{Greek}+') firstMatchIn: subject.
	self assert: match interval equals: (2 to: 3).
	self assert: match byteInterval equals: (2 to: 5).
	self assert: match start equals: 2.
	self assert: match stop equals: 3.
	self assert: match string equals: lambdaBeta.
	self assert: match byteString equals: lambdaBeta utf8Encoded.
	self assert: match printString equals: 'a PCRE2Match(' , lambdaBeta printString , ' at 2 to: 3)'.
	match := (PCRE2 compile: '(.)(.)$') firstMatchIn: subject.
	self assert: (match at: 1) equals: (lambdaBeta last: 1).
	self assert: (match intervalAt: 1) equals: (3 to: 3).
	self assert: (match byteIntervalAt: 1) equals: (4 to: 5).
	self assert: (match at: 2) equals: 'c'.
	self assert: ((PCRE2 compile: '.') matchingRangesIn: subject) equals: { 1 to: 1. 2 to: 2. 3 to: 3. 4 to: 4 }.
	self assert: ((PCRE2 compile: '') matchingRangesIn: subject) equals: { 1 to: 0. 2 to: 1. 3 to: 2. 4 to: 3. 5 to: 4 }.
	self assert: ((PCRE2 compile: '.') countIn: subject) equals: 4.
	"a ByteString or a WideString pattern is encoded to UTF-8 by the plugin"
	self assert: ((PCRE2 compile: lambdaBeta) firstMatchIn: subject) interval equals: (2 to: 3).
	self assert: ((PCRE2 compile: (self stringOf: #( 233 ))) search: (PCRE2Utf8 fromString: (self stringOf: #( 120 233 )))).
	"a raw ByteArray is bytes: four of them for two Greek letters"
	self assert: ((PCRE2 compile: '.') countIn: subject bytes copy) equals: 6
]

{ #category : 'tests' }
PCRE2Utf8Test >> testLinearWalk [
	"Every match of a large subject, its character interval asked in order: each byte is counted once; the intervals of its groups too, and its start after its stop: each byte a few times, never from the start again"

	| text subject matches index stops groups |
	self requirePlugin.
	text := String new: (self size: 1000000) streamContents: [ :stream |
		        [ stream position < (self size: 1000000) ] whileTrue: [
			        stream
				        nextPutAll: (self stringOf: #( 16r3BB 16r3B1 98 ));
				        space ] ].
	subject := PCRE2Utf8 fromString: text.
	matches := (PCRE2 compile: '\S+') matchesIn: subject.
	self assert: matches size equals: (text count: [ :each | each = Character space ]).
	stops := matches collect: [ :each | each interval last ].
	self assert: stops last equals: text size - 1.
	index := matches first utf8Index.
	self assert: (matches allSatisfy: [ :each | each utf8Index == index ]).
	self assert: index scanned <= subject size.
	matches := (PCRE2 compile: '\S(\S)(\S)') matchesIn: subject.
	groups := matches collect: [ :each | { each interval. each intervalAt: 2. each intervalAt: 1. each stop. each start } ].
	self assert: groups last equals: { text size - 3 to: text size - 1. text size - 1 to: text size - 1. text size - 2 to: text size - 2. text size - 1. text size - 3 }.
	self assert: matches first utf8Index scanned <= (8 * subject size)
]

{ #category : 'tests' }
PCRE2Utf8Test >> testSkipIndexesTheString [
	"With invalidUtf: #skip, a byte that does not start a valid sequence is one character, as the decoded String has it (U+FFFD): the intervals index that String, and start indices count it"

	| subject regex match |
	self requirePlugin.
	regex := PCRE2 compile: 'ab' options: (PCRE2Options new
			          invalidUtf: #skip;
			          yourself).
	subject := #[ 16r80 16r80 97 98 ] pcre2Utf8.
	match := regex firstMatchIn: subject.
	self assert: match byteInterval equals: (3 to: 4).
	self assert: match interval equals: (3 to: 4).
	self assert: (subject string copyFrom: match start to: match stop) equals: match string.
	self assert: subject string equals: (self stringOf: #( 16rFFFD 16rFFFD 97 98 )).
	self assert: (regex firstMatchIn: subject startingAt: 3) interval equals: (3 to: 4).
	self assert: (regex firstMatchIn: subject startingAt: 4) isNil.
	regex := PCRE2 compile: '.' options: (PCRE2Options new
			          invalidUtf: #skip;
			          yourself).
	subject := #[ 97 16rE2 16r82 98 16rE0 16r80 16r80 99 ] pcre2Utf8.
	self assert: subject string equals: (self stringOf: #( 97 16rFFFD 16rFFFD 98 16rFFFD 16rFFFD 16rFFFD 99 )).
	self assert: ((regex matchesIn: subject) collect: [ :each | each interval ]) equals: { 1 to: 1. 4 to: 4. 8 to: 8 }.
	self assert: ((regex matchesIn: subject) collect: [ :each | subject string at: each start ]) equals: 'abc' asArray
]

{ #category : 'tests' }
PCRE2Utf8Test >> testSemantics [
	| subject lambda |
	self requirePlugin.
	lambda := self stringOf: #( 16r3BB ).
	subject := PCRE2Utf8 fromString: 'x' , lambda , 'y'.
	self assert: ((PCRE2 compile: '^x.y$') matches: subject).
	self assert: ((PCRE2 compile: '\x{3bb}') search: subject).
	self assert: ((PCRE2 compile: (self stringOf: #( 16r39B )) options: #( #caseless )) search: subject).
	self assert: ((PCRE2 compile: 'x\w+') matches: subject).
	self deny: ((PCRE2 compile: 'x\w+' options: (PCRE2Options new
			            ucp: false;
			            yourself)) matches: subject).
	"the same pattern in a raw ByteArray: bytes"
	self deny: ((PCRE2 compile: '^x.y$') matches: subject bytes copy)
]

{ #category : 'tests' }
PCRE2Utf8Test >> testStartingAt [
	| subject regex |
	self requirePlugin.
	subject := PCRE2Utf8 fromString: (self stringOf: #( 16r3BB 16r3B2 97 16r3B2 )).
	regex := PCRE2 compile: (self stringOf: #( 16r3B2 )).
	self assert: (regex firstMatchIn: subject startingAt: 1) interval equals: (2 to: 2).
	self assert: (regex firstMatchIn: subject startingAt: 3) interval equals: (4 to: 4).
	self assert: (regex firstMatchIn: subject startingAt: 3) byteInterval equals: (6 to: 7).
	self assert: (regex firstMatchIn: subject startingAt: 5) isNil.
	self should: [ regex firstMatchIn: subject startingAt: 6 ] raise: PCRE2ArgumentError.
	self should: [ regex firstMatchIn: subject startingAt: 0 ] raise: PCRE2ArgumentError
]

{ #category : 'tests' }
PCRE2Utf8Test >> testWrapper [
	| bytes subject |
	bytes := #[ 97 98 ] copy.
	subject := PCRE2Utf8 on: bytes.
	self deny: subject bytes identicalTo: bytes.
	self assert: subject bytes isReadOnlyObject.
	self deny: bytes isReadOnlyObject.
	self assert: subject bytes equals: bytes.
	bytes beReadOnlyObject.
	self assert: (PCRE2Utf8 on: bytes) bytes identicalTo: bytes.
	self assert: bytes pcre2Utf8 bytes identicalTo: bytes.
	self assert: bytes pcre2Utf8 equals: subject.
	self assert: bytes pcre2Utf8 pcre2SubjectMode equals: 1.
	self assert: (PCRE2Utf8 fromString: (self stringOf: #( 16r3BB ))) bytes equals: #[ 16rCE 16rBB ].
	self assert: (PCRE2Utf8 fromString: (self stringOf: #( 16r3BB ))) string equals: (self stringOf: #( 16r3BB )).
	self assert: subject size equals: 2.
	self assert: subject printString equals: 'a PCRE2Utf8(2 bytes)'.
	self should: [ PCRE2Utf8 on: 'ab' ] raise: PCRE2ArgumentError.
	self should: [ PCRE2Utf8 fromString: #[ 1 ] ] raise: PCRE2ArgumentError
]
