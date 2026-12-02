"
I test Unicode: UCP on and off, caseless matching of Latin-1 and Greek letters, Unicode properties, `\x{...}`, grapheme clusters, and the 32-bit values that are not code points (surrogates, values above 16r10FFFF, 16rFFFFFFFF), which mode 2 matches as ordinary characters and mode 3 (`utf32: true`) hands back to mode 2.
"
Class {
	#name : 'PCRE2UnicodeTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'running' }
PCRE2UnicodeTest >> setUp [
	super setUp.
	self requirePlugin
]

{ #category : 'tests' }
PCRE2UnicodeTest >> testUtfOnlySyntax [
	"\N{U+hhhh} and group names that are not ASCII: only in the UTF modes, and a ByteString pattern is compiled in mode 0 at once, whatever utf32: says; a WideString pattern with utf32: true compiles mode 3"

	| utf32 regex |
	utf32 := PCRE2Options new
		         utf32: true;
		         yourself.
	self should: [ PCRE2 compile: '\N{U+3BB}' options: utf32 ] raise: PCRE2CompileError.
	regex := PCRE2 compile: '\N{U+3BB}' asWideString options: utf32.
	self assert: (regex search: (self stringOf: #( 97 16r3BB ))).
	regex := PCRE2 compile: (self wide: '(?<' , (self stringOf: #( 233 )) , '>a)') options: utf32.
	self assert: regex captureNames equals: { self stringOf: #( 233 ) }.
	self assert: ((PCRE2 compile: '\x{3BB}') search: (self stringOf: #( 16r3BB )))
]

{ #category : 'tests' }
PCRE2UnicodeTest >> testLiteralCaseless [
	"literal and caseless fold beyond ASCII too, in every mode (the pattern is compiled escaped, with UCP)"

	| options regex |
	options := PCRE2Options literal.
	options caseless.
	regex := PCRE2 compile: (self stringOf: #( 233 )) options: options.
	self assert: (regex search: (self stringOf: #( 201 ))).
	self assert: (regex search: (self wide: (self stringOf: #( 201 )))).
	self assert: (regex search: (PCRE2Utf8 fromString: (self stringOf: #( 201 )))).
	regex := PCRE2 compile: (self stringOf: #( 99 97 102 233 )) options: options.
	self assert: (regex search: (self stringOf: #( 67 65 70 201 ))).
	"still literal: metacharacters are text"
	regex := PCRE2 compile: 'a.b(\d' options: options.
	self assert: (regex firstMatchIn: 'xA.B(\D') interval equals: (2 to: 7).
	self deny: (regex search: 'axb(1').
	"without UCP, LITERAL itself: ASCII only above 127 in mode 0"
	options ucp: false.
	self deny: ((PCRE2 compile: (self stringOf: #( 233 )) options: options) search: (self stringOf: #( 201 ))).
	self assert: ((PCRE2 compile: 'abc' options: options) search: 'xABC')
]

{ #category : 'tests' }
PCRE2UnicodeTest >> testCaseless [
	| regex |
	regex := PCRE2 compile: (self stringOf: #( 201 )) options: #( #caseless ).
	self assert: (regex search: (self stringOf: #( 97 233 ))).
	self assert: (regex search: (self wide: (self stringOf: #( 97 233 )))).
	regex := PCRE2 compile: 'caf\w' options: #( #caseless ).
	self assert: (regex search: (self stringOf: #( 67 65 70 201 ))).
	"Greek: sigma in its three forms"
	regex := PCRE2 compile: (self stringOf: #( 963 )) options: #( #caseless ).
	self assert: (regex matchingRangesIn: (self stringOf: #( 931 963 962 97 ))) size equals: 3.
	"without UCP, caseless is ASCII only above 127 in mode 0"
	regex := PCRE2 compile: (self stringOf: #( 201 )) options: (PCRE2Options new caseless; ucp: false; yourself).
	self deny: (regex search: (self stringOf: #( 233 )))
]

{ #category : 'tests' }
PCRE2UnicodeTest >> testNonCodePoints [
	"Mode 2 matches every 32-bit value as a character; mode 3 falls back to mode 2"

	| subject regex |
	subject := WideString new: 4.
	subject at: 1 put: $a.
	subject at: 2 put: (Character value: 16rD800).
	subject at: 3 put: (Character value: 16r3FFFFF).
	subject at: 4 put: (Character value: 16r110000).
	regex := PCRE2 compile: '.'.
	self assert: (regex matchingRangesIn: subject) equals: { 1 to: 1. 2 to: 2. 3 to: 3. 4 to: 4 }.
	self assert: (regex firstMatchIn: subject startingAt: 3) string first asInteger equals: 16r3FFFFF.
	regex := PCRE2 compile: '.' options: (PCRE2Options new utf32: true; yourself).
	self assert: (regex matchingRangesIn: subject) equals: { 1 to: 1. 2 to: 2. 3 to: 3. 4 to: 4 }.
	self assert: ((PCRE2 compile: '\x{3fffff}') search: subject).
	"a raw 16rFFFFFFFF word"
	subject := WideString new: 3.
	subject at: 1 put: $a; at: 3 put: $b.
	subject wordAt: 2 put: 16rFFFFFFFF.
	self assert: ((PCRE2 compile: '.') countIn: subject) equals: 3.
	self assert: ((PCRE2 compile: 'a.b') matchingRangesIn: subject) equals: { 1 to: 3 }.
	self assert: ((PCRE2 compile: 'a.b' options: (PCRE2Options new utf32: true; yourself)) matchingRangesIn: subject) equals: { 1 to: 3 }
]

{ #category : 'tests' }
PCRE2UnicodeTest >> testProperties [
	| greek |
	greek := 'abc ' , (self stringOf: #( 945 946 947 )).
	self assert: ((PCRE2 compile: '\p{Greek}+') firstMatchIn: greek) interval equals: (5 to: 7).
	self assert: ((PCRE2 compile: '\x{3b1}') firstMatchIn: greek) interval equals: (5 to: 5).
	self assert: ((PCRE2 compile: '\p{Lu}') firstMatchIn: (self stringOf: #( 97 201 98 ))) interval equals: (2 to: 2).
	self assert: ((PCRE2 compile: '\w+') firstMatchIn: greek , ' ') interval equals: (1 to: 3).
	self assert: ((PCRE2 compile: '\w+') matchingRangesIn: greek) equals: { 1 to: 3. 5 to: 7 }.
	"a grapheme cluster: e and a combining acute accent"
	self assert: ((PCRE2 compile: '\X') matchingRangesIn: (self stringOf: #( 101 769 120 ))) equals: { 1 to: 2. 3 to: 3 }
]

{ #category : 'tests' }
PCRE2UnicodeTest >> testUcp [
	| subject |
	subject := self stringOf: #( 120 233 223 181 160 255 ).
	"UCP (the default): Latin-1 letters are word characters, NBSP is a space"
	self assert: ((PCRE2 compile: '\w+') firstMatchIn: subject) interval equals: (1 to: 4).
	self assert: ((PCRE2 compile: '\s') firstMatchIn: subject) interval equals: (5 to: 5).
	"no UCP: ASCII semantics"
	self assert: ((PCRE2 compile: '\w+' options: (PCRE2Options new ucp: false; yourself)) firstMatchIn: subject) interval equals: (1 to: 1).
	self assert: ((PCRE2 compile: '\w+' options: (PCRE2Options new asciiWords; yourself)) firstMatchIn: subject) interval equals: (1 to: 1).
	self assert: ((PCRE2 compile: '\d' options: (PCRE2Options new asciiDigits; yourself)) search: (self stringOf: #( 1633 ))) not.
	self assert: ((PCRE2 compile: '\d') search: (self stringOf: #( 1633 )))
]
