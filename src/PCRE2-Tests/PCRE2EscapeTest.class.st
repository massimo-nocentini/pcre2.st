"
I test `PCRE2 escape:`: its rules (they need no plugin), and that the escape of every Latin-1 character and of some wide ones, alone and all together, matches exactly that text, with and without `extended`, in every mode.
"
Class {
	#name : 'PCRE2EscapeTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'building suites' }
PCRE2EscapeTest class >> engines [
	^ #( #any )
]

{ #category : 'helpers' }
PCRE2EscapeTest >> assertEscapeOf: aString matchesItself: anArrayOfOptions [
	| regex filler |
	regex := PCRE2 compile: (PCRE2 escape: aString) options: anArrayOfOptions.
	filler := (aString includes: $~)
		          ifTrue: [ $! ]
		          ifFalse: [ $~ ].
	self assert: (regex matches: aString) description: [ 'the escape of ' , (aString asArray collect: [ :each | each asInteger ]) printString ].
	self assert: (regex matches: (self wide: aString)).
	self assert: (regex matches: (PCRE2Utf8 fromString: aString)).
	self deny: (regex matches: aString , 'x').
	self deny: (regex search: (String new: aString size + 1 withAll: filler)) description: [ (aString asArray collect: [ :each | each asInteger ]) printString ]
]

{ #category : 'tests' }
PCRE2EscapeTest >> testEscapeRules [
	self assert: (PCRE2 escape: 'a.b*c(1)') equals: 'a\.b\*c\(1\)'.
	self assert: (PCRE2 escape: 'a b#c') equals: 'a\ b\#c'.
	self assert: (PCRE2 escape: 'x_9Z') equals: 'x_9Z'.
	self assert: (PCRE2 escape: '\$^|?+{}[]-') equals: '\\\$\^\|\?\+\{\}\[\]\-'.
	self assert: (PCRE2 escape: (String with: (Character value: 0))) equals: '\x{0}'.
	self assert: (PCRE2 escape: (String with: Character tab)) equals: '\' , (String with: Character tab).
	self assert: (PCRE2 escape: (self stringOf: #( 233 255 16r3BB ))) equals: (self stringOf: #( 233 255 16r3BB )).
	self assert: (PCRE2 escape: (self stringOf: #( 16r85 ))) equals: '\x{85}'.
	self assert: (PCRE2 escape: (self stringOf: #( 16r200E 16r200F 16r2028 16r2029 ))) equals: '\x{200e}\x{200f}\x{2028}\x{2029}'.
	self assert: (PCRE2 escape: #'a.b') equals: 'a\.b'.
	self assert: (PCRE2 escape: 'a.b' asText) equals: 'a\.b'.
	self assert: (PCRE2 escape: '') equals: ''.
	self should: [ PCRE2 escape: 42 ] raise: PCRE2ArgumentError.
	"no plugin needed"
	PCRE2Primitives testHook: #pluginMissing value: true.
	self assert: (PCRE2 escape: 'a.b') equals: 'a\.b'
]

{ #category : 'tests' }
PCRE2EscapeTest >> testEveryLatin1Character [
	| all |
	self requirePlugin.
	0 to: 255 do: [ :value |
		| one |
		one := String with: (Character value: value).
		self assertEscapeOf: one matchesItself: #(  ).
		self assertEscapeOf: one matchesItself: #( #extended ).
		self assertEscapeOf: one matchesItself: #( #extendedMore ) ].
	all := String new: 256.
	0 to: 255 do: [ :value | all at: value + 1 put: (Character value: value) ].
	self assertEscapeOf: all matchesItself: #(  ).
	self assertEscapeOf: all matchesItself: #( #extended )
]

{ #category : 'tests' }
PCRE2EscapeTest >> testWideCharacters [
	| wide |
	self requirePlugin.
	wide := self stringOf: #( 16r100 16r3BB 16r200E 16r200F 16r2028 16r2029 16rFEFF 16r1F600 16r10FFFF ).
	wide do: [ :each |
		self assertEscapeOf: (WideString with: each) matchesItself: #(  ).
		self assertEscapeOf: (WideString with: each) matchesItself: #( #extended ) ].
	self assertEscapeOf: wide , '. #' matchesItself: #( #extended )
]
