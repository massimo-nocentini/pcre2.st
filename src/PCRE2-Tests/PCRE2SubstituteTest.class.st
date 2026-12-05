"
I test substitution (`copy:substituting:` and its variants, done by `primitiveSubstitute`) and translation (`copy:translatingMatchesUsing:`, done in Smalltalk): PCRE2's replacement syntax, the options, the errors and their positions, empty matches, a destination that grows many times, searches cut by time slices, every kind of subject, a replacement that needs the 32-bit code, UTF-8 subjects, a stale handle and the fallback of mode 3.
"
Class {
	#name : 'PCRE2SubstituteTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'running' }
PCRE2SubstituteTest >> setUp [
	super setUp.
	self requirePlugin
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testEmptyMatches [
	self assert: ((PCRE2 compile: 'x*') copy: 'abc' substituting: '-') equals: '-a-b-c-'.
	self assert: ((PCRE2 compile: 'b*') copy: 'abc' substituting: '-') equals: '-a--c-'.
	self assert: ((PCRE2 compile: 'x*') copy: '' substituting: '-') equals: '-'.
	self assert: ((PCRE2 compile: '') copy: 'ab' substituting: '.') equals: '.a.b.'.
	"never between CR and LF (newline ANYCRLF)"
	self assert: ((PCRE2 compile: '') copy: 'a' , String crlf substituting: '.') equals: '.a.' , String crlf , '.'
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testErrors [
	| error |
	error := [ (PCRE2 compile: '(a)|b') copy: 'b' substituting: '<$1>' ]
		         on: PCRE2SubstituteError
		         do: [ :e | e ].
	self assert: error code equals: -55.
	self assert: error messageText equals: 'requested value is not set'.
	error := [ (PCRE2 compile: 'a') copy: 'a' substituting: 'x$2' ]
		         on: PCRE2SubstituteError
		         do: [ :e | e ].
	self assert: error code equals: -49.
	self assert: error position equals: 4.
	error := [ (PCRE2 compile: '(a)') copy: 'a' substituting: 'ab${1' ]
		         on: PCRE2SubstituteError
		         do: [ :e | e ].
	self assert: error code equals: -58.
	self assert: error position equals: 6.
	"the position is a character index in the template, for a UTF-8 subject too"
	#( 'abc' 'utf8' ) do: [ :kind |
		error := [
		         (PCRE2 compile: '(b)')
			         copy: (kind = 'abc'
					          ifTrue: [ 'abc' ]
					          ifFalse: [ PCRE2Utf8 fromString: 'abc' ])
			         substituting: (self stringOf: #( 233 233 36 123 57 125 )) ]
			         on: PCRE2SubstituteError
			         do: [ :e | e ].
		self assert: error code equals: -49.
		self assert: error position equals: 7 ].
	"a raw ByteArray subject takes a template of bytes"
	self assert: ((PCRE2 compile: 'b') copy: #[ 97 98 99 ] substituting: (self wide: 'X')) equals: #[ 97 88 99 ].
	self should: [ (PCRE2 compile: 'b') copy: #[ 97 98 99 ] substituting: (self stringOf: #( 955 )) ] raise: PCRE2ArgumentError.
	self should: [ (PCRE2 compile: 'a') copy: 'a' substituting: 'x' options: #( #global ) ] raise: PCRE2ArgumentError.
	self should: [ (PCRE2 compile: 'a') copy: 'a' substituting: 42 ] raise: PCRE2ArgumentError.
	self should: [ (PCRE2 compile: 'a') copy: 42 substituting: 'x' ] raise: PCRE2SubjectError
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testExamples [
	self
		assert: ((PCRE2 compile: '(\d+)-(\d+)-(\d+)') copy: 'date 2026-12-02' substituting: '$3/$2/$1')
		equals: 'date 02/12/2026'.
	self
		assert: ((PCRE2 compile: '(?<y>\d{4})-(?<m>\d\d)-(?<d>\d\d)') copy: 'due 2026-12-02' substituting: '${d}/${m}/${y}')
		equals: 'due 02/12/2026'.
	self assert: ((PCRE2 compile: '\d') copy: 'a1b2' substituting: '<$0>') equals: 'a<1>b<2>'.
	self assert: ((PCRE2 compile: '\d') copy: 'a1b2' substituting: '<${0}>') equals: 'a<1>b<2>'.
	self assert: ((PCRE2 compile: 'a') copy: 'aba' substituting: '$$') equals: '$b$'.
	self assert: ((PCRE2 compile: 'z') copy: 'abc' substituting: 'x') equals: 'abc'.
	self assert: ((PCRE2 compile: 'b' options: #( #caseless )) copy: 'aBc' substituting: '[$0]') equals: 'a[B]c'
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testExtended [
	| regex |
	regex := PCRE2 compile: '(\w+)'.
	self assert: (regex copy: 'hello world' substituting: '\u$1' options: #( #extended )) equals: 'Hello World'.
	self assert: (regex copy: 'hello world' substituting: '\U$1' options: #( #extended )) equals: 'HELLO WORLD'.
	self assert: (regex copy: 'hello' substituting: '$1\t' options: #( #extended )) equals: 'hello' , (String with: Character tab).
	self assert: (regex copy: 'hello' substituting: '\x{41}' options: #( #extended )) equals: 'A'.
	regex := PCRE2 compile: '(a)|b'.
	self assert: (regex copy: 'ab' substituting: '[${1:-x}]' options: #( #extended )) equals: '[a][x]'.
	self assert: (regex copy: 'ab' substituting: '${1:+set:unset}' options: #( #extended )) equals: 'setunset'.
	"without extended, \u is two characters"
	self assert: ((PCRE2 compile: 'a') copy: 'a' substituting: '\u') equals: '\u'
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testFirstAndLiteral [
	self assert: ((PCRE2 compile: '\d') copy: 'a1b2' substitutingFirst: '#') equals: 'a#b2'.
	self assert: ((PCRE2 compile: '\d') copy: 'a1b2' substituting: '<$0>' options: #( #first )) equals: 'a<1>b2'.
	self assert: ((PCRE2 compile: 'x') copy: 'abc' substitutingFirst: '#') equals: 'abc'.
	self assert: ((PCRE2 compile: '\d+') copy: 'a1b22' replacingMatchesWith: '$1\') equals: 'a$1\b$1\'.
	self assert: ((PCRE2 compile: '\d+') copy: 'a1b22' substituting: '${x}' options: #( #literal #first )) equals: 'a${x}b22'
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testGrowingDestination [
	"A replacement much longer than the subject: the destination grows many times (OVERFLOW), and nothing is lost"

	| subject result |
	subject := String new: 1000 withAll: $a.
	result := (PCRE2 compile: 'a') copy: subject substituting: (String new: 100 withAll: $b).
	self assert: result size equals: 100000.
	self assert: (result allSatisfy: [ :each | each = $b ]).
	result := (PCRE2 compile: '(a)') copy: 'xax' substituting: (String new: 5000 withAll: $c) , '$1'.
	self assert: result size equals: 5003.
	self assert: (result copyFrom: 5001 to: 5003) equals: 'cax'
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testManyCalls [
	"A substitution that takes many time slices gives the same answer as one call"

	| subject regex before result |
	subject := String new: (self size: 2000000) withAll: $a.
	regex := PCRE2 compile: 'a'.
	regex matchContext: (PCRE2MatchContext new
			 timeSlice: 1;
			 yourself).
	before := PCRE2 statistics at: #incompleteAnswers.
	result := regex copy: subject substituting: 'bc'.
	self assert: result size equals: subject size * 2.
	self assert: (result first: 4) equals: 'bcbc'.
	self assert: (result last: 4) equals: 'bcbc'.
	self assert: (PCRE2 statistics at: #incompleteAnswers) > before.
	regex matchContext: (PCRE2MatchContext new
			 timeSlice: 0;
			 yourself).
	self assert: (regex copy: subject substituting: 'bc') equals: result
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testStaleHandle [
	"The plugin freed the code (primFreeAll without telling the image): the substitution compiles again"

	| regex |
	regex := PCRE2 compile: '\d'.
	self assert: (regex copy: 'a1' substituting: '#') equals: 'a#'.
	PCRE2Primitives primFreeAll.
	self assert: (regex copy: 'a1b2' substituting: '#') equals: 'a#b#'
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testSubjects [
	| lambda result |
	lambda := self stringOf: #( 16r3BB ).
	result := (PCRE2 compile: 'b') copy: #abc substituting: 'x'.
	self assert: result equals: 'axc'.
	self assert: result class identicalTo: ByteString.
	"(Pharo's WideString>>copyFrom:to: answers a ByteString when it fits)"
	result := (PCRE2 compile: 'b') copy: (self wide: 'abc') substituting: 'x'.
	self assert: result equals: 'axc'.
	result := (PCRE2 compile: 'b') copy: 'abc' asText substituting: 'x'.
	self assert: result equals: 'axc'.
	self assert: result isString.
	result := (PCRE2 compile: 'b') copy: #[ 97 98 99 ] substituting: #[ 120 0 ].
	self assert: result equals: #[ 97 120 0 99 ].
	"a replacement the 8-bit code cannot hold: the 32-bit code, a WideString answer"
	result := (PCRE2 compile: 'b') copy: 'abc' substituting: lambda.
	self assert: result equals: 'a' , lambda , 'c'.
	"a WideString replacement that fits: narrowed, a ByteString answer"
	result := (PCRE2 compile: 'b') copy: 'abc' substituting: (self wide: 'x').
	self assert: result equals: 'axc'.
	self assert: result class identicalTo: ByteString.
	"a pattern only the 32-bit code holds, on a ByteString: widened, narrowed again"
	result := (PCRE2 compile: '[^' , lambda , ']') copy: 'ab' substituting: '-'.
	self assert: result equals: '--'.
	self assert: result class identicalTo: ByteString
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testSubclasses [
	"Subjects and templates of subclasses of ByteString, WideString or ByteArray (the plugin takes the exact classes only) are substituted as copies of their units: the answers of their classes, a ByteArray for a ByteArray subject"

	| regex lambda answer |
	regex := PCRE2 compile: '(\d)'.
	lambda := self stringOf: #( 955 ).
	self assert: (regex copy: (self subclassInstance: 'a1b2') substituting: (self subclassInstance: '<$1>')) equals: 'a<1>b<2>'.
	self assert: (regex copy: (self subclassInstance: (self wide: 'a1b2')) substituting: '<$1>') equals: 'a<1>b<2>'.
	answer := regex copy: 'a1b2' substituting: (self subclassInstance: lambda).
	self assert: answer equals: (self stringOf: #( 97 955 98 955 )).
	self assert: (regex copy: (self subclassInstance: (self wide: 'a1b2')) substituting: (self subclassInstance: (self wide: '-'))) equals: 'a-b-'.
	answer := regex copy: (self subclassInstance: 'a1b2' asByteArray) substituting: '-'.
	self assert: answer class identicalTo: ByteArray.
	self assert: answer equals: 'a-b-' asByteArray.
	self assert: (regex copy: 'a1b2' asByteArray pcre2Utf8 substituting: (self subclassInstance: lambda)) equals: (self stringOf: #( 97 955 98 955 )) utf8Encoded.
	self assert: ((self subclassInstance: 'a1b2') pcre2Replace: '\d' with: (self subclassInstance: '$')) equals: 'a$b$'
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testTranslate [
	| regex result |
	regex := PCRE2 compile: '\d+'.
	self assert: (regex copy: 'a1b22' translatingMatchesUsing: [ :match | (match string asNumber * 2) printString ]) equals: 'a2b44'.
	self assert: ((PCRE2 compile: 'x*') copy: 'ab' translatingMatchesUsing: [ :match | '-' ]) equals: '-a-b-'.
	self assert: (regex copy: 'abc' translatingMatchesUsing: [ :match | 'never' ]) equals: 'abc'.
	result := regex copy: 'a1' translatingMatchesUsing: [ :match | self stringOf: #( 16r3BB ) ].
	self assert: result equals: 'a' , (self stringOf: #( 16r3BB )).
	self assert: (regex copy: #[ 97 49 ] translatingMatchesUsing: [ :match | 'xy' ]) equals: #[ 97 120 121 ].
	self should: [ regex copy: 'a1' translatingMatchesUsing: [ :match | 42 ] ] raise: PCRE2ArgumentError.
	"the block may use the same regex"
	self assert: (regex copy: 'a1b2' translatingMatchesUsing: [ :match | (regex search: match string) printString ]) equals: 'atruebtrue'
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testUtf32Fallback [
	"Mode 3 with a value that is not a code point goes on in mode 2"

	| regex subject |
	regex := PCRE2 compile: '.' options: (PCRE2Options new
			          utf32: true;
			          yourself).
	subject := self stringOf: #( 97 16rD800 98 ).
	self assert: (regex copy: subject substituting: 'x') equals: 'xxx'.
	self assert: (regex copy: (self stringOf: #( 97 16r3BB )) substituting: '<$0>') equals: '<a><' , (self stringOf: #( 16r3BB )) , '>'
]

{ #category : 'tests' }
PCRE2SubstituteTest >> testUtf8 [
	| subject result |
	subject := PCRE2Utf8 fromString: (self stringOf: #( 97 16r3BB 233 98 )).
	result := (PCRE2 compile: '.') copy: subject substituting: '<$0>'.
	self assert: result class identicalTo: ByteArray.
	self assert: result utf8Decoded equals: '<a><' , (self stringOf: #( 16r3BB )) , '><' , (self stringOf: #( 233 )) , '><b>'.
	"the replacement is encoded to UTF-8"
	result := (PCRE2 compile: 'a') copy: subject substituting: (self stringOf: #( 233 16r3B1 )).
	self assert: result utf8Decoded equals: (self stringOf: #( 233 16r3B1 16r3BB 233 98 )).
	result := (PCRE2 compile: '\w') copy: subject translatingMatchesUsing: [ :match | match string asUppercase ].
	self assert: result utf8Decoded equals: (self stringOf: #( 65 16r39B 201 66 ))
]
