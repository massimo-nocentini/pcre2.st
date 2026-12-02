"
I am the compile options of a pattern: PCRE2's option bits, its extra option bits, and the settings of its compile context. A `PCRE2Regex` keeps a read-only copy of me, so changing me afterwards changes no regex.

## Compile options

Each of these unary messages sets one of PCRE2's compile options: `caseless`, `multiline`, `dotAll`, `extended`, `extendedMore`, `ungreedy`, `anchored`, `endAnchored`, `dupNames`, `noAutoCapture`, `literal`, `dollarEndOnly`, `firstLine`, `allowEmptyClass`, `altBsux`, `altCircumflex`, `altVerbNames`, `altExtendedClass`, `matchUnsetBackref`, `noAutoPossess`, `noDotstarAnchor`, `noStartOptimize`, `neverUcp`.

## Extra options

Each of these sets one of PCRE2's extra options: `matchWord`, `matchLine`, `badEscapeIsLiteral`, `escapedCrIsLf`, `asciiDigits` (ASCII_BSD), `asciiSpaces` (ASCII_BSS), `asciiWords` (ASCII_BSW), `asciiPosix`, `asciiDigitsInPosix` (ASCII_DIGIT), `caselessRestrict`, `turkishCasing`, `pythonOctal`, `noBackslashZero` (NO_BS0), `neverCallout`, `allowSurrogateEscapes` (UTF modes only).

## Settings

- `ucp:` (true by default): Unicode properties for `\w`, `\d`, `\s`, `\b`, POSIX classes and caseless matching, in every mode (`é` is a word character, `É` and `é` match caselessly). PCRE2 refuses UCP with `literal`, so a `literal` and `caseless` String pattern is compiled as `PCRE2 escape:` of it, without LITERAL and with UCP (`escapesLiteral`): it matches the same text, caselessly beyond ASCII too; a ByteArray pattern stays LITERAL, without UCP (ASCII caseless in modes 0 and 2);
- `newline:` `#anycrlf` by default (Pharo's text uses CR), or `#lf`, `#cr`, `#crlf`, `#any`, `#nul`;
- `bsr:` what `\R` matches, `#unicode` (PCRE2's default) or `#anycrlf`;
- `utf32:` (false by default): WideString subjects are matched in mode 3 (UTF-32, valid code points only) instead of mode 2 (every 32-bit value is a character);
- `invalidUtf:` `#error` (default) or `#skip` (PCRE2's MATCH_INVALID_UTF, UTF modes only: invalid sequences never match; without the JIT a search over them costs time proportional to the subject times the matches);
- `jit:` whether to ask for JIT code (by default `PCRE2 useJit`);
- `maxPatternLength:` and `parensNestLimit:` (0: the plugin's defaults; the plugin clamps the nesting limit to its cap, `PCRE2 pluginInfo at: #parensCap`).

## Class side

`default`, `caseless`, `literal`, and `fromArray:` (`#(#caseless #multiline)`: each Symbol one of the unary messages above; any other signals `PCRE2ArgumentError`).
"
Class {
	#name : 'PCRE2Options',
	#superclass : 'Object',
	#instVars : [
		'compileBits',
		'extraBits',
		'ucp',
		'newline',
		'bsr',
		'utf32',
		'invalidUtf',
		'jit',
		'maxPatternLength',
		'parensNestLimit'
	],
	#category : 'PCRE2-Core',
	#package : 'PCRE2',
	#tag : 'Core'
}

{ #category : 'instance creation' }
PCRE2Options class >> caseless [
	^ self new
		  caseless;
		  yourself
]

{ #category : 'instance creation' }
PCRE2Options class >> default [
	"New options: UCP, newline ANYCRLF, the JIT as PCRE2 useJit says"

	^ self new
]

{ #category : 'instance creation' }
PCRE2Options class >> fromArray: anArray [
	"New options with the unary messages named by the Symbols of anArray sent"

	| options |
	options := self new.
	anArray do: [ :each |
		(self unarySelectors includes: each) ifFalse: [ ^ PCRE2ArgumentError signal: 'no PCRE2 option ' , each printString ].
		options perform: each ].
	^ options
]

{ #category : 'instance creation' }
PCRE2Options class >> literal [
	^ self new
		  literal;
		  yourself
]

{ #category : 'accessing' }
PCRE2Options class >> unarySelectors [
	"The unary messages of the options, which fromArray: accepts"

	^ #( #caseless #multiline #dotAll #extended #extendedMore #ungreedy #anchored #endAnchored #dupNames #noAutoCapture #literal
	     #dollarEndOnly #firstLine #allowEmptyClass #altBsux #altCircumflex #altVerbNames #altExtendedClass #matchUnsetBackref
	     #noAutoPossess #noDotstarAnchor #noStartOptimize #neverUcp #matchWord #matchLine #badEscapeIsLiteral #escapedCrIsLf
	     #asciiDigits #asciiSpaces #asciiWords #asciiPosix #asciiDigitsInPosix #caselessRestrict #turkishCasing #pythonOctal
	     #noBackslashZero #neverCallout #allowSurrogateEscapes )
]

{ #category : 'comparing' }
PCRE2Options >> = anObject [
	self == anObject ifTrue: [ ^ true ].
	self class = anObject class ifFalse: [ ^ false ].
	^ self fields = anObject fields
]

{ #category : 'compile options' }
PCRE2Options >> allowEmptyClass [
	self setCompile: 16r1
]

{ #category : 'extra options' }
PCRE2Options >> allowSurrogateEscapes [
	self setExtra: 16r1
]

{ #category : 'compile options' }
PCRE2Options >> altBsux [
	self setCompile: 16r2
]

{ #category : 'compile options' }
PCRE2Options >> altCircumflex [
	self setCompile: 16r200000
]

{ #category : 'compile options' }
PCRE2Options >> altExtendedClass [
	self setCompile: 16r8000000
]

{ #category : 'compile options' }
PCRE2Options >> altVerbNames [
	self setCompile: 16r400000
]

{ #category : 'compile options' }
PCRE2Options >> anchored [
	self setCompile: 16r80000000
]

{ #category : 'extra options' }
PCRE2Options >> asciiDigits [
	"\d matches ASCII digits only (ASCII_BSD)"

	self setExtra: 16r100
]

{ #category : 'extra options' }
PCRE2Options >> asciiDigitsInPosix [
	"[:digit:] and [:xdigit:] match ASCII digits only (ASCII_DIGIT)"

	self setExtra: 16r1000
]

{ #category : 'extra options' }
PCRE2Options >> asciiPosix [
	self setExtra: 16r800
]

{ #category : 'extra options' }
PCRE2Options >> asciiSpaces [
	"\s matches ASCII spaces only (ASCII_BSS)"

	self setExtra: 16r200
]

{ #category : 'extra options' }
PCRE2Options >> asciiWords [
	"\w matches ASCII word characters only (ASCII_BSW)"

	self setExtra: 16r400
]

{ #category : 'extra options' }
PCRE2Options >> badEscapeIsLiteral [
	self setExtra: 16r2
]

{ #category : 'settings' }
PCRE2Options >> bsr [
	"#unicode, #anycrlf, or nil (PCRE2's default, #unicode)"

	^ bsr
]

{ #category : 'settings' }
PCRE2Options >> bsr: aSymbol [
	(#( #unicode #anycrlf nil ) includes: aSymbol) ifFalse: [ ^ PCRE2ArgumentError signal: 'bsr is #unicode or #anycrlf, not ' , aSymbol printString ].
	bsr := aSymbol
]

{ #category : 'private' }
PCRE2Options >> bsrCode [
	bsr = #unicode ifTrue: [ ^ 1 ].
	bsr = #anycrlf ifTrue: [ ^ 2 ].
	^ 0
]

{ #category : 'compile options' }
PCRE2Options >> caseless [
	self setCompile: 16r8
]

{ #category : 'extra options' }
PCRE2Options >> caselessRestrict [
	self setExtra: 16r80
]

{ #category : 'accessing' }
PCRE2Options >> compileBits [
	"PCRE2's compile option bits set by the unary messages"

	^ compileBits
]

{ #category : 'private' }
PCRE2Options >> contextWordsFor: mode [
	"The 8 context words of primitiveCompile for mode: newline, bsr, maximum pattern length, parentheses nesting limit, extra options, JIT, 0, 0"

	^ (WordArray new: 8)
		  at: 1 put: self newlineCode;
		  at: 2 put: self bsrCode;
		  at: 3 put: maxPatternLength;
		  at: 4 put: parensNestLimit;
		  at: 5 put: (self extraWordFor: mode);
		  at: 6 put: (self usesJit
				   ifTrue: [ 1 ]
				   ifFalse: [ 0 ]);
		  yourself
]

{ #category : 'compile options' }
PCRE2Options >> dollarEndOnly [
	self setCompile: 16r10
]

{ #category : 'compile options' }
PCRE2Options >> dotAll [
	self setCompile: 16r20
]

{ #category : 'compile options' }
PCRE2Options >> dupNames [
	self setCompile: 16r40
]

{ #category : 'compile options' }
PCRE2Options >> endAnchored [
	self setCompile: 16r20000000
]

{ #category : 'extra options' }
PCRE2Options >> escapedCrIsLf [
	self setExtra: 16r10
]

{ #category : 'compile options' }
PCRE2Options >> extended [
	self setCompile: 16r80
]

{ #category : 'compile options' }
PCRE2Options >> extendedMore [
	self setCompile: 16r1000000
]

{ #category : 'accessing' }
PCRE2Options >> extraBits [
	"PCRE2's extra option bits set by the unary messages"

	^ extraBits
]

{ #category : 'private' }
PCRE2Options >> extraWordFor: mode [
	"The extra option word for mode: ALLOW_SURROGATE_ESCAPES only in the UTF modes (1 and 3), where it means something"

	^ (mode = 1 or: [ mode = 3 ])
		  ifTrue: [ extraBits ]
		  ifFalse: [ extraBits bitClear: 16r1 ]
]

{ #category : 'private' }
PCRE2Options >> fields [
	^ {
		  compileBits.
		  extraBits.
		  ucp.
		  newline.
		  bsr.
		  utf32.
		  invalidUtf.
		  jit.
		  maxPatternLength.
		  parensNestLimit }
]

{ #category : 'compile options' }
PCRE2Options >> firstLine [
	self setCompile: 16r100
]

{ #category : 'comparing' }
PCRE2Options >> hash [
	^ self fields hash
]

{ #category : 'initialization' }
PCRE2Options >> initialize [
	super initialize.
	compileBits := 0.
	extraBits := 0.
	ucp := true.
	newline := #anycrlf.
	utf32 := false.
	invalidUtf := #error.
	maxPatternLength := 0.
	parensNestLimit := 0
]

{ #category : 'settings' }
PCRE2Options >> invalidUtf [
	"#error or #skip"

	^ invalidUtf
]

{ #category : 'settings' }
PCRE2Options >> invalidUtf: aSymbol [
	(#( #error #skip ) includes: aSymbol) ifFalse: [ ^ PCRE2ArgumentError signal: 'invalidUtf is #error or #skip, not ' , aSymbol printString ].
	invalidUtf := aSymbol
]

{ #category : 'testing' }
PCRE2Options >> isCaseless [
	^ (compileBits bitAnd: 16r8) ~= 0
]

{ #category : 'testing' }
PCRE2Options >> escapesLiteral [
	"Whether a literal String pattern is compiled as PCRE2 escape: of it, without LITERAL and with UCP: when it is caseless and ucp is true, since PCRE2 refuses UCP with LITERAL and caseless matching would then fold only ASCII in modes 0 and 2"

	^ ucp and: [ self isLiteral and: [ self isCaseless ] ]
]

{ #category : 'testing' }
PCRE2Options >> isLiteral [
	^ (compileBits bitAnd: 16r2000000) ~= 0
]

{ #category : 'settings' }
PCRE2Options >> jit [
	"true, false, or nil (PCRE2 useJit)"

	^ jit
]

{ #category : 'settings' }
PCRE2Options >> jit: aBoolean [
	(#( true false nil ) includes: aBoolean) ifFalse: [ ^ PCRE2ArgumentError signal: 'jit is a Boolean' ].
	jit := aBoolean
]

{ #category : 'compile options' }
PCRE2Options >> literal [
	self setCompile: 16r2000000
]

{ #category : 'extra options' }
PCRE2Options >> matchLine [
	self setExtra: 16r8
]

{ #category : 'compile options' }
PCRE2Options >> matchUnsetBackref [
	self setCompile: 16r200
]

{ #category : 'extra options' }
PCRE2Options >> matchWord [
	self setExtra: 16r4
]

{ #category : 'settings' }
PCRE2Options >> maxPatternLength [
	"The longest pattern accepted, in code units (0: the plugin's default)"

	^ maxPatternLength
]

{ #category : 'settings' }
PCRE2Options >> maxPatternLength: anInteger [
	maxPatternLength := self word: anInteger named: 'maxPatternLength'
]

{ #category : 'extra options' }
PCRE2Options >> neverCallout [
	self setExtra: 16r8000
]

{ #category : 'compile options' }
PCRE2Options >> neverUcp [
	"PCRE2's NEVER_UCP; ucp: is then false"

	self setCompile: 16r800.
	ucp := false
]

{ #category : 'compile options' }
PCRE2Options >> multiline [
	self setCompile: 16r400
]

{ #category : 'settings' }
PCRE2Options >> newline [
	"#anycrlf (the default), #lf, #cr, #crlf, #any or #nul"

	^ newline
]

{ #category : 'settings' }
PCRE2Options >> newline: aSymbol [
	(#( #cr #lf #crlf #any #anycrlf #nul ) includes: aSymbol) ifFalse: [
		^ PCRE2ArgumentError signal: 'newline is #lf, #cr, #crlf, #any, #anycrlf or #nul, not ' , aSymbol printString ].
	newline := aSymbol
]

{ #category : 'private' }
PCRE2Options >> newlineCode [
	^ #( #cr #lf #crlf #any #anycrlf #nul ) indexOf: newline
]

{ #category : 'compile options' }
PCRE2Options >> noAutoCapture [
	self setCompile: 16r2000
]

{ #category : 'compile options' }
PCRE2Options >> noAutoPossess [
	self setCompile: 16r4000
]

{ #category : 'extra options' }
PCRE2Options >> noBackslashZero [
	"\0 is refused (NO_BS0)"

	self setExtra: 16r4000
]

{ #category : 'compile options' }
PCRE2Options >> noDotstarAnchor [
	self setCompile: 16r8000
]

{ #category : 'compile options' }
PCRE2Options >> noStartOptimize [
	self setCompile: 16r10000
]

{ #category : 'private' }
PCRE2Options >> optionWordFor: mode [
	"The compile option word for mode, for a String pattern"

	^ self optionWordFor: mode escaped: self escapesLiteral
]

{ #category : 'private' }
PCRE2Options >> optionWordFor: mode escaped: aBoolean [
	"The compile option word for mode: the bits set, UCP when ucp (but for a literal pattern, which PCRE2 compiles without it, unless aBoolean: the pattern is then compiled escaped, without LITERAL), MATCH_INVALID_UTF when invalidUtf is #skip in a UTF mode (1 or 3)"

	| word |
	word := compileBits.
	aBoolean ifTrue: [ word := word bitClear: 16r2000000 ].
	(ucp and: [ aBoolean or: [ self isLiteral not ] ]) ifTrue: [ word := word bitOr: 16r20000 ].
	(invalidUtf = #skip and: [ mode = 1 or: [ mode = 3 ] ]) ifTrue: [ word := word bitOr: 16r4000000 ].
	^ word
]

{ #category : 'settings' }
PCRE2Options >> parensNestLimit [
	"The deepest nesting of parentheses accepted (0: PCRE2's default, 250)"

	^ parensNestLimit
]

{ #category : 'settings' }
PCRE2Options >> parensNestLimit: anInteger [
	parensNestLimit := self word: anInteger named: 'parensNestLimit'
]

{ #category : 'printing' }
PCRE2Options >> printOn: aStream [
	super printOn: aStream.
	aStream
		nextPutAll: '(compile 16r';
		nextPutAll: (compileBits printStringBase: 16);
		nextPutAll: ' extra 16r';
		nextPutAll: (extraBits printStringBase: 16);
		nextPutAll: ' ucp ';
		print: ucp;
		nextPutAll: ' newline ';
		print: newline.
	utf32 ifTrue: [ aStream nextPutAll: ' utf32' ].
	aStream nextPut: $)
]

{ #category : 'extra options' }
PCRE2Options >> pythonOctal [
	self setExtra: 16r2000
]

{ #category : 'private' }
PCRE2Options >> setCompile: bits [
	compileBits := compileBits bitOr: bits
]

{ #category : 'private' }
PCRE2Options >> setExtra: bits [
	extraBits := extraBits bitOr: bits
]

{ #category : 'extra options' }
PCRE2Options >> turkishCasing [
	self setExtra: 16r10000
]

{ #category : 'settings' }
PCRE2Options >> ucp [
	"Whether \w, \d, \s, \b, the POSIX classes and caseless matching use Unicode properties"

	^ ucp
]

{ #category : 'settings' }
PCRE2Options >> ucp: aBoolean [
	(#( true false ) includes: aBoolean) ifFalse: [ ^ PCRE2ArgumentError signal: 'ucp is a Boolean' ].
	ucp := aBoolean
]

{ #category : 'compile options' }
PCRE2Options >> ungreedy [
	self setCompile: 16r40000
]

{ #category : 'testing' }
PCRE2Options >> usesJit [
	"Whether a compile asks for JIT code: jit (PCRE2 useJit when nil), unless the test hook #noJit is set"

	PCRE2Primitives noJit ifTrue: [ ^ false ].
	^ jit ifNil: [ PCRE2 useJit ]
]

{ #category : 'settings' }
PCRE2Options >> utf32 [
	"Whether WideString subjects are matched in mode 3 (UTF-32) rather than mode 2"

	^ utf32
]

{ #category : 'settings' }
PCRE2Options >> utf32: aBoolean [
	(#( true false ) includes: aBoolean) ifFalse: [ ^ PCRE2ArgumentError signal: 'utf32 is a Boolean' ].
	utf32 := aBoolean
]

{ #category : 'private' }
PCRE2Options >> word: anInteger named: aString [
	"anInteger when it fits in 32 bits, unsigned"

	(anInteger isInteger and: [ anInteger between: 0 and: 16rFFFFFFFF ]) ifFalse: [
		^ PCRE2ArgumentError signal: aString , ' is an Integer from 0 to 16rFFFFFFFF, not ' , anInteger printString ].
	^ anInteger
]
