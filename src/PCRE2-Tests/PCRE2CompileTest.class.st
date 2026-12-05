"
I test compiling: options from Symbols, errors with PCRE2's messages and 1-based positions, names and duplicate names, the lazy codes per mode and variant, patterns that mode 0 cannot hold, `utf32`, the read-only copy of the pattern, the kinds of patterns, and the nesting limits.
"
Class {
	#name : 'PCRE2CompileTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'running' }
PCRE2CompileTest >> setUp [
	super setUp.
	self requirePlugin
]

{ #category : 'tests' }
PCRE2CompileTest >> testDeepNesting [
	"A nesting limit above the plugin's cap is clamped: a very deep pattern is refused (119 nesting limit, or 133 stack check), never a crash"

	| depth source error |
	depth := self size: 100000.
	source := (String new: depth withAll: $() , 'a' , (String new: depth withAll: $)).
	error := [ PCRE2 compile: source options: (PCRE2Options new parensNestLimit: 16r7FFFFFFF; yourself) ]
		         on: PCRE2CompileError
		         do: [ :e | e ].
	self assert: (#( 119 133 ) includes: error code).
	"within the cap"
	source := (String new: 200 withAll: $() , 'a' , (String new: 200 withAll: $)).
	self assert: ((PCRE2 compile: source options: (PCRE2Options new parensNestLimit: 250; yourself)) search: 'a').
	"PCRE2's default limit, 250"
	source := (String new: 260 withAll: $() , 'a' , (String new: 260 withAll: $)).
	self assert: ([ PCRE2 compile: source ] on: PCRE2CompileError do: [ :e | e code ]) equals: 119
]

{ #category : 'tests' }
PCRE2CompileTest >> testErrors [
	| error |
	error := [ PCRE2 compile: 'a(b' ] on: PCRE2CompileError do: [ :e | e ].
	self assert: error code equals: 114.
	self assert: error messageText equals: 'missing closing parenthesis'.
	self assert: error position equals: 4.
	self assert: error pattern equals: 'a(b'.
	self assert: error mode equals: 0.
	error := [ PCRE2 compile: 'ab[' ] on: PCRE2Error do: [ :e | e ].
	self assert: error class identicalTo: PCRE2CompileError.
	self assert: error code equals: 106.
	"positions are character indices in a WideString too"
	error := [ PCRE2 compile: (self stringOf: #( 955 955 40 )) ] on: PCRE2CompileError do: [ :e | e ].
	self assert: error code equals: 114.
	self assert: error mode equals: 2.
	self assert: error position equals: 4.
	"(*UTF) and \C are refused"
	self assert: ([ PCRE2 compile: '(*UTF)a' ] on: PCRE2CompileError do: [ :e | e code ]) equals: 174.
	self assert: ([ PCRE2 compile: 'a\C' ] on: PCRE2CompileError do: [ :e | e code ]) equals: 183.
	"a pattern that is not one"
	self should: [ PCRE2 compile: 42 ] raise: PCRE2ArgumentError.
	self should: [ PCRE2 compile: #( 1 2 ) ] raise: PCRE2ArgumentError.
	self should: [ PCRE2 compile: 'a' options: 3 ] raise: PCRE2ArgumentError
]

{ #category : 'tests' }
PCRE2CompileTest >> testImpossibleInMode0 [
	"A pattern mode 0 cannot hold is compiled for 32 bits, and ByteStrings are widened"

	| regex |
	regex := PCRE2 compile: '[^\x{3bb}]+'.
	self assert: (regex codeAt: 0 variant: #search) identicalTo: #impossible.
	self assert: ((regex firstMatchIn: 'abc') string) equals: 'abc'.
	regex := PCRE2 compile: (self stringOf: #( 91 94 955 93 43 )).
	self assert: (regex codeAt: 2 variant: #search) class identicalTo: PCRE2Code.
	self assert: ((regex firstMatchIn: 'abc') string) equals: 'abc'.
	self assert: (regex codeAt: 0 variant: #search) identicalTo: #impossible.
	"a WideString pattern of Latin-1 characters has a mode 0 code"
	regex := PCRE2 compile: (self wide: 'b+').
	self assert: ((regex firstMatchIn: 'abbc') string) equals: 'bb'.
	self assert: (regex codeAt: 0 variant: #search) class identicalTo: PCRE2Code
]

{ #category : 'tests' }
PCRE2CompileTest >> testKindsOfPattern [
	self assert: ((PCRE2 compile: #'b+') firstMatchIn: 'abbc') string equals: 'bb'.
	self assert: ((PCRE2 compile: 'b+' asText) firstMatchIn: 'abbc') string equals: 'bb'.
	self assert: ((PCRE2 compile: 'b+' asByteArray) firstMatchIn: 'abbc') string equals: 'bb'.
	self assert: ((PCRE2 compile: 'b+' asByteArray) firstMatchIn: (self wide: 'abbc')) string equals: 'bb'.
	self assert: (PCRE2 compile: 'b+' asText) pattern class identicalTo: ByteString
]

{ #category : 'tests' }
PCRE2CompileTest >> testLazyCodes [
	| regex |
	regex := PCRE2 compile: '\d+'.
	self assert: (regex codes select: [ :each | each notNil ]) size equals: 1.
	self assert: (regex codeAt: 0 variant: #search) class identicalTo: PCRE2Code.
	self assert: (regex search: (self wide: 'a1')).
	self assert: (regex codeAt: 2 variant: #search) class identicalTo: PCRE2Code.
	self assert: (regex matches: '12').
	self assert: (regex codeAt: 0 variant: #full) variant equals: #full.
	self assert: (regex matchesPrefix: '12a').
	self assert: (regex codeAt: 0 variant: #anchored) variant equals: #anchored.
	self assert: (regex codes select: [ :each | each notNil ]) size equals: 4.
	self assert: (regex jitStatus keys asSortedCollection asArray) equals: #( 0 2 ).
	self assert: (regex jitStatus at: 0) equals: (engine = #jit
			 ifTrue: [ #jit ]
			 ifFalse: [
				 PCRE2Primitives jitState = 2
					 ifTrue: [ #none ]
					 ifFalse: [ #interpreter ] ])
]

{ #category : 'tests' }
PCRE2CompileTest >> testLiteralAndOptions [
	self assert: ((PCRE2 compile: 'a.b' options: #( #literal )) search: 'xa.by').
	self deny: ((PCRE2 compile: 'a.b' options: #( #literal )) search: 'axb').
	self assert: ((PCRE2 compile: 'abc' options: #( #caseless )) matches: 'ABC').
	self assert: ((PCRE2 compile: 'a b c' options: #( #extended )) matches: 'abc').
	self assert: ((PCRE2 compile: '^b' options: #( #multiline )) search: 'a' , String cr , 'b').
	self assert: ((PCRE2 compile: 'a.c' options: #( #dotAll )) matches: 'a' , String lf , 'c').
	self deny: ((PCRE2 compile: 'a.c') matches: 'a' , String lf , 'c').
	self assert: ((PCRE2 compile: 'a+' options: #( #ungreedy )) firstMatchIn: 'aaa') string equals: 'a'.
	self assert: ((PCRE2 compile: 'cat' options: (PCRE2Options new matchWord; yourself)) search: 'a cat.').
	self deny: ((PCRE2 compile: 'cat' options: (PCRE2Options new matchWord; yourself)) search: 'concatenate').
	self should: [ PCRE2 compile: 'a' options: #( #nonsense ) ] raise: PCRE2ArgumentError
]

{ #category : 'tests' }
PCRE2CompileTest >> testNames [
	| regex match |
	regex := PCRE2 compile: '(?<y>\d{4})-(?<m>\d\d)|(?<y>x)' options: #( #dupNames ).
	self assert: regex captureCount equals: 3.
	self assert: regex captureNames equals: #( 'y' 'm' 'y' ).
	self assert: (regex namedGroups at: 'y') equals: #( 1 3 ).
	self assert: (regex namedGroups at: 'm') equals: #( 2 ).
	match := regex firstMatchIn: 'x'.
	self assert: (match at: 'y') equals: 'x'.
	self assert: (match at: #y) equals: 'x'.
	self assert: (match at: 'm') isNil.
	match := regex firstMatchIn: '2026-12'.
	self assert: (match at: 'y') equals: '2026'.
	self should: [ match at: 'nope' ] raise: PCRE2ArgumentError.
	"names in a WideString pattern (the 32-bit name table)"
	regex := PCRE2 compile: (self wide: '(a)(?<second>b)').
	self assert: regex captureNames equals: #( nil 'second' ).
	self assert: ((regex firstMatchIn: 'ab') at: 'second') equals: 'b'.
	self assert: (PCRE2 compile: 'abc') captureNames equals: #(  )
]

{ #category : 'tests' }
PCRE2CompileTest >> testPatternIsCopied [
	| source regex |
	source := 'abc' copy.
	regex := PCRE2 compile: source.
	source at: 1 put: $x.
	self assert: regex pattern equals: 'abc'.
	self assert: regex pattern isReadOnlyObject.
	self assert: regex options isReadOnlyObject.
	self assert: (regex search: (self wide: 'abc')).
	self deny: (regex search: 'xbc')
]

{ #category : 'tests' }
PCRE2CompileTest >> testSubclassPatterns [
	"A pattern of a subclass of ByteString or WideString is compiled from a read-only copy of its characters in its class's (the plugin takes the exact classes only), of the same width"

	{ '\d+'. self wide: '\d+' } do: [ :each |
		| pattern regex |
		pattern := self subclassInstance: each.
		regex := PCRE2 compile: pattern.
		self assert: regex pattern class identicalTo: each class.
		self assert: regex pattern isReadOnlyObject.
		self assert: regex pattern asArray equals: each asArray.
		self assert: (regex matchingRangesIn: 'a12b3') equals: { 2 to: 3. 5 to: 5 }.
		self assert: ('a12b3' pcre2AllRangesOf: pattern) equals: { 2 to: 3. 5 to: 5 } ]
]

{ #category : 'tests' }
PCRE2CompileTest >> testUtf32 [
	| regex |
	regex := PCRE2 compile: '\w+' options: (PCRE2Options new utf32: true; yourself).
	self assert: (regex firstMatchIn: (self stringOf: #( 32 955 956 32 ))) interval equals: (2 to: 3).
	self assert: ((regex jitStatus includesKey: 3) and: [ (regex jitStatus includesKey: 2) not ]).
	self assert: (regex codeAt: 3 variant: #search) isUtf
]
