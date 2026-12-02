"
I test `PCRE2Options` and `PCRE2MatchContext`: the bits and words they give the plugin, their checks, equality. I need no plugin.
"
Class {
	#name : 'PCRE2OptionsTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'building suites' }
PCRE2OptionsTest class >> engines [
	^ #( #any )
]

{ #category : 'tests' }
PCRE2OptionsTest >> testCompileBits [
	| expected |
	expected := Dictionary new.
	#( #caseless 16r8 #multiline 16r400 #dotAll 16r20 #extended 16r80 #extendedMore 16r1000000 #ungreedy 16r40000
	   #anchored 16r80000000 #endAnchored 16r20000000 #dupNames 16r40 #noAutoCapture 16r2000 #literal 16r2000000
	   #dollarEndOnly 16r10 #firstLine 16r100 #allowEmptyClass 16r1 #altBsux 16r2 #altCircumflex 16r200000
	   #altVerbNames 16r400000 #altExtendedClass 16r8000000 #matchUnsetBackref 16r200 #noAutoPossess 16r4000
	   #noDotstarAnchor 16r8000 #noStartOptimize 16r10000 #neverUcp 16r800 ) pairsDo: [ :selector :bit |
		expected at: selector put: bit ].
	expected keysAndValuesDo: [ :selector :bit |
		| options |
		options := PCRE2Options new perform: selector; yourself.
		self assert: options compileBits equals: bit.
		self assert: options extraBits equals: 0.
		self assert: (PCRE2Options fromArray: { selector }) equals: options ].
	"every compile option the plugin allows, but UCP (ucp:) and MATCH_INVALID_UTF (invalidUtf:), once"
	self assert: expected size equals: 23.
	self assert: (expected values inject: 0 into: [ :sum :each | sum bitOr: each ]) equals: 16rAB65EFFB.
	self assert: (expected values inject: 0 into: [ :sum :each | sum + each ]) equals: 16rAB65EFFB
]

{ #category : 'tests' }
PCRE2OptionsTest >> testContextWords [
	| options words |
	options := PCRE2Options new.
	words := options contextWordsFor: 0.
	self assert: words class identicalTo: WordArray.
	self assert: words size equals: 8.
	self assert: words asArray equals: #( 5 0 0 0 0 1 0 0 ).
	options
		newline: #lf;
		bsr: #anycrlf;
		maxPatternLength: 1000;
		parensNestLimit: 16r7FFFFFFF;
		jit: false;
		matchWord;
		allowSurrogateEscapes.
	self assert: (options contextWordsFor: 0) asArray equals: #( 2 2 1000 16r7FFFFFFF 4 0 0 0 ).
	self assert: (options contextWordsFor: 1) asArray equals: #( 2 2 1000 16r7FFFFFFF 5 0 0 0 ).
	self assert: (options contextWordsFor: 2) asArray equals: #( 2 2 1000 16r7FFFFFFF 4 0 0 0 ).
	self assert: (options contextWordsFor: 3) asArray equals: #( 2 2 1000 16r7FFFFFFF 5 0 0 0 ).
	#( #cr 1 #lf 2 #crlf 3 #any 4 #anycrlf 5 #nul 6 ) pairsDo: [ :name :code |
		self assert: ((PCRE2Options new newline: name; contextWordsFor: 2) at: 1) equals: code ].
	#( #unicode 1 #anycrlf 2 nil 0 ) pairsDo: [ :name :code |
		self assert: ((PCRE2Options new bsr: name; contextWordsFor: 2) at: 2) equals: code ]
]

{ #category : 'tests' }
PCRE2OptionsTest >> testEquality [
	| a b |
	a := PCRE2Options fromArray: #( #caseless #multiline ).
	b := PCRE2Options new multiline; caseless; yourself.
	self assert: a equals: b.
	self assert: a hash equals: b hash.
	b ucp: false.
	self deny: a equals: b.
	self deny: PCRE2Options new equals: (PCRE2Options new utf32: true; yourself).
	self assert: PCRE2MatchContext strict equals: PCRE2MatchContext strict.
	self assert: PCRE2MatchContext strict hash equals: PCRE2MatchContext strict hash.
	self deny: PCRE2MatchContext strict equals: PCRE2MatchContext default.
	self assert: (PCRE2Options new printString includesSubstring: 'anycrlf').
	self assert: (PCRE2MatchContext strict printString includesSubstring: 'matchLimit: 100000')
]

{ #category : 'tests' }
PCRE2OptionsTest >> testExtraBits [
	#( #matchWord 16r4 #matchLine 16r8 #badEscapeIsLiteral 16r2 #escapedCrIsLf 16r10 #asciiDigits 16r100 #asciiSpaces 16r200
	   #asciiWords 16r400 #asciiPosix 16r800 #asciiDigitsInPosix 16r1000 #caselessRestrict 16r80 #turkishCasing 16r10000
	   #pythonOctal 16r2000 #noBackslashZero 16r4000 #neverCallout 16r8000 #allowSurrogateEscapes 16r1 ) pairsDo: [ :selector :bit |
		| options |
		options := PCRE2Options new perform: selector; yourself.
		self assert: options extraBits equals: bit.
		self assert: options compileBits equals: 0.
		self assert: ((options contextWordsFor: 3) at: 5) equals: bit ]
]

{ #category : 'tests' }
PCRE2OptionsTest >> testFromArray [
	self assert: (PCRE2Options fromArray: #(  )) equals: PCRE2Options default.
	self assert: PCRE2Options caseless isCaseless.
	self assert: PCRE2Options literal isLiteral.
	self should: [ PCRE2Options fromArray: #( #caseless #nonsense ) ] raise: PCRE2ArgumentError.
	"only the unary options, never any message"
	self should: [ PCRE2Options fromArray: #( #initialize ) ] raise: PCRE2ArgumentError.
	self should: [ PCRE2Options fromArray: #( #ucp: ) ] raise: PCRE2ArgumentError
]

{ #category : 'tests' }
PCRE2OptionsTest >> testJitSetting [
	| useJit |
	useJit := PCRE2 useJit.
	[
	self assert: PCRE2Options new usesJit equals: useJit.
	PCRE2 useJit: false.
	self deny: PCRE2Options new usesJit.
	self assert: (PCRE2Options new jit: true; usesJit).
	PCRE2 useJit: true.
	self assert: PCRE2Options new usesJit.
	self deny: (PCRE2Options new jit: false; usesJit).
	PCRE2Primitives testHook: #noJit value: true.
	self deny: (PCRE2Options new jit: true; usesJit).
	self deny: PCRE2MatchContext new usesJit.
	self assert: (PCRE2MatchContext new limitsWords at: 6) equals: 1 ] ensure: [ PCRE2 useJit: useJit ].
	self should: [ PCRE2 useJit: nil ] raise: PCRE2ArgumentError
]

{ #category : 'tests' }
PCRE2OptionsTest >> testMatchContext [
	| context |
	context := PCRE2MatchContext new.
	self assert: context limitsWords asArray equals: #( 0 0 0 16rFFFFFFFF 0 0 0 0 ).
	context
		matchLimit: 1000;
		depthLimit: 2000;
		heapLimit: 64;
		jitStackLimit: 128;
		timeSlice: 0;
		useJit: false.
	self assert: context limitsWords asArray equals: #( 1000 2000 64 0 128 1 0 0 ).
	self deny: context limitsWords identicalTo: context limitsWords.
	context timeSlice: nil.
	self assert: (context limitsWords at: 4) equals: 16rFFFFFFFF.
	context := PCRE2MatchContext strict.
	self assert: context matchLimit equals: 100000.
	self assert: context heapLimit equals: 4096.
	self assert: context timeout equals: 1 second.
	self assert: context usesJit.
	#( #matchLimit: #depthLimit: #heapLimit: #jitStackLimit: ) do: [ :each |
		self should: [ PCRE2MatchContext new perform: each with: 0 ] raise: PCRE2ArgumentError.
		self should: [ PCRE2MatchContext new perform: each with: 16r100000000 ] raise: PCRE2ArgumentError.
		self should: [ PCRE2MatchContext new perform: each with: 'x' ] raise: PCRE2ArgumentError ].
	self should: [ PCRE2MatchContext new timeSlice: -1 ] raise: PCRE2ArgumentError.
	self should: [ PCRE2MatchContext new timeSlice: 16rFFFFFFFF ] raise: PCRE2ArgumentError.
	self should: [ PCRE2MatchContext new timeout: 5 ] raise: PCRE2ArgumentError.
	self should: [ PCRE2MatchContext new useJit: 1 ] raise: PCRE2ArgumentError.
	self should: [ PCRE2 defaultMatchContext: 3 ] raise: PCRE2ArgumentError
]

{ #category : 'tests' }
PCRE2OptionsTest >> testOptionWord [
	| options |
	options := PCRE2Options new.
	"UCP by default, in every mode"
	0 to: 3 do: [ :mode | self assert: (options optionWordFor: mode) equals: 16r20000 ].
	options ucp: false.
	self assert: (options optionWordFor: 0) equals: 0.
	options invalidUtf: #skip.
	"MATCH_INVALID_UTF only in the UTF modes"
	self assert: (options optionWordFor: 0) equals: 0.
	self assert: (options optionWordFor: 1) equals: 16r4000000.
	self assert: (options optionWordFor: 2) equals: 0.
	self assert: (options optionWordFor: 3) equals: 16r4000000.
	options := PCRE2Options new neverUcp.
	self deny: options ucp.
	self assert: (options optionWordFor: 0) equals: 16r800.
	"literal: no UCP (PCRE2 refuses it), unless caseless: escaped, without LITERAL, with UCP"
	options := PCRE2Options literal.
	self deny: options escapesLiteral.
	self assert: (options optionWordFor: 0) equals: 16r2000000.
	options caseless.
	self assert: options escapesLiteral.
	self assert: (options optionWordFor: 0) equals: 16r20008.
	self assert: (options optionWordFor: 0 escaped: false) equals: 16r2000008
]

{ #category : 'tests' }
PCRE2OptionsTest >> testSettingsAreChecked [
	self should: [ PCRE2Options new newline: #unix ] raise: PCRE2ArgumentError.
	self should: [ PCRE2Options new bsr: #any ] raise: PCRE2ArgumentError.
	self should: [ PCRE2Options new invalidUtf: #ignore ] raise: PCRE2ArgumentError.
	self should: [ PCRE2Options new ucp: nil ] raise: PCRE2ArgumentError.
	self should: [ PCRE2Options new utf32: 1 ] raise: PCRE2ArgumentError.
	self should: [ PCRE2Options new jit: 'yes' ] raise: PCRE2ArgumentError.
	self should: [ PCRE2Options new maxPatternLength: -1 ] raise: PCRE2ArgumentError.
	self should: [ PCRE2Options new parensNestLimit: 16r100000000 ] raise: PCRE2ArgumentError.
	self assert: (PCRE2Options new parensNestLimit: 16rFFFFFFFF; parensNestLimit) equals: 16rFFFFFFFF
]
