"
I test the two widths: the same pattern gives the same answers on a Latin-1 ByteString (PCRE2's 8-bit library, mode 0) and on the same characters as a WideString (its 32-bit library, mode 2), and a pattern that mode 0 cannot hold matches ByteStrings through widening, the plugin widening the first call only and the search going on with a WideString.
"
Class {
	#name : 'PCRE2WidthTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'helpers' }
PCRE2WidthTest >> answersOf: aRegex in: aSubject [
	^ aRegex matchesIn: aSubject collect: [ :each | each offsets asArray ]
]

{ #category : 'helpers' }
PCRE2WidthTest >> latin1Subject [
	"Latin-1 text with letters, digits, spaces, punctuation and the characters above 127"

	^ self stringOf: #( 67 97 102 233 32 49 50 46 53 44 32 120 201 233 223 181 160 255 10 13 10 97 98 99 45 100 101 102 32 65 66 67 9 49 50 51 )
]

{ #category : 'running' }
PCRE2WidthTest >> setUp [
	super setUp.
	self requirePlugin
]

{ #category : 'tests' }
PCRE2WidthTest >> testSameAnswers [
	| subject wide |
	subject := self latin1Subject.
	self assert: subject isByteString.
	wide := self wide: subject.
	#( '\w+' '\d+' '\s+' '[[:alpha:]]+' '\b\w' '(?i)caf\x{c9}' '\p{Lu}' '.' '(\w)(\d)?' '$' '^' '(?m)^\w+' '[^\w\s]' 'x*' '\x{e9}+' '(?i)\x{c9}' ) do: [ :pattern |
		#( true false ) do: [ :ucp |
			| regex |
			regex := PCRE2 compile: pattern options: (PCRE2Options new ucp: ucp; yourself).
			self assert: (self answersOf: regex in: wide) equals: (self answersOf: regex in: subject).
			self assert: ((regex codeAt: 0 variant: #search) isKindOf: PCRE2Code).
			self assert: ((regex codeAt: 2 variant: #search) isKindOf: PCRE2Code) ] ]
]

{ #category : 'tests' }
PCRE2WidthTest >> testWidening [
	"A pattern with a character above 255 against a ByteString: the plugin widens it for the first call only; a search of many calls goes on with a WideString"

	| regex subject before after ranges |
	regex := PCRE2 compile: (self stringOf: #( 91 94 955 32 93 43 )).
	self assert: (regex matchingRangesIn: 'abc def') equals: { 1 to: 3. 5 to: 7 }.
	subject := String new: 30000 streamContents: [ :stream | 10000 timesRepeat: [ stream nextPutAll: 'ab ' ] ].
	before := PCRE2 statistics.
	ranges := regex matchingRangesIn: subject.
	after := PCRE2 statistics.
	self assert: ranges size equals: 10000.
	self assert: ranges last equals: (29998 to: 29999).
	self assert: (after at: #calls) - (before at: #calls) equals: 3.
	self assert: (after at: #widenedSubjects) - (before at: #widenedSubjects) equals: 1.
	"the matches answer substrings of the ByteString"
	self assert: (regex firstMatchIn: 'xyz') string class identicalTo: ByteString.
	"an 8-bit pattern and a WideString"
	regex := PCRE2 compile: 'b+'.
	self assert: (regex matchingRangesIn: (self stringOf: #( 955 98 98 955 98 ))) equals: { 2 to: 3. 5 to: 5 }
]

{ #category : 'tests' }
PCRE2WidthTest >> testWideSymbolsAndBytes [
	| regex |
	regex := PCRE2 compile: '\xe9+'.
	self assert: (regex firstMatchIn: #[ 97 233 233 98 ]) interval equals: (2 to: 3).
	self assert: (regex firstMatchIn: (self stringOf: #( 97 233 233 98 ))) interval equals: (2 to: 3).
	self assert: (regex firstMatchIn: (self wide: (self stringOf: #( 97 233 233 98 )))) interval equals: (2 to: 3).
	self assert: (regex firstMatchIn: (self stringOf: #( 955 233 233 98 )) asSymbol) interval equals: (2 to: 3)
]
