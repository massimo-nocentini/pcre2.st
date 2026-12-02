"
I run PCRE2's own test data through pcre2.st: `testoutput1` (non-UTF, Perl-compatible) and `testoutput4` (UTF), read from the directory of the environment variable `PCRE2_TESTDATA_DIR` (the `testdata` directory of PCRE2 10.49's sources; I skip when it is not set). An output file holds pcre2test's input and its answers, so it is the only file I read.

The options follow pcre2test's, not the defaults of `PCRE2Options`: no UCP unless a block says `ucp`, newline LF (`#newline_default lf any anycrlf` resolves to LF in this build). I keep the blocks whose modifiers are within `i m s x xx n ucp utf` and the subjects without `\=` modifiers, decode pcre2test's subject escapes (`\n \t \r \f \a \e \v \\`, `\xhh`, `\x{h...}`, `\ddd`, `\o{...}`, `\N{U+h...}`, `\[...]{n}`), skip the blocks after a `#pattern` or `#subject` directive until it is reset, and compare the groups pcre2test printed (`0: ...`, `1: <unset>`, `No match`; a character outside 32 to 126 printed as `\xhh` or `\x{hh}`).

- `testoutput1` runs in mode 0 (ByteStrings) and mode 2 (WideStrings): no difference is allowed;
- `testoutput4` runs its UTF blocks in mode 3 (UTF-32), mode 1 (UTF-8, `PCRE2Utf8`) and mode 2 (every value a character), its other blocks in modes 0 and 2. A difference is allowed only where `allowed:mode:` (compile errors) or `allowedDifference:...` says why: in mode 2, which is not UTF, a caseless block without UCP does not fold the characters above 127, and it must give pcre2test's answer once UCP is on (the default of `PCRE2Options`).

`report` prints the counts of the last run (blocks, subjects run and skipped, differences, allowed differences), which go into the README.
"
Class {
	#name : 'PCRE2TestdataTest',
	#superclass : 'PCRE2TestCase',
	#classVars : [
		'Counts'
	],
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'accessing' }
PCRE2TestdataTest class >> counts [
	"The counts of the last runs, by file, mode and engine"

	^ Counts ifNil: [ Counts := Dictionary new ]
]

{ #category : 'accessing' }
PCRE2TestdataTest class >> report [
	"The counts of the last runs, one line each"

	^ String streamContents: [ :stream |
		  (self counts keys asSortedCollection: [ :a :b | a <= b ]) do: [ :key |
			  | c |
			  c := self counts at: key.
			  stream
				  nextPutAll: key;
				  nextPutAll: ': ';
				  print: (c at: #blocks);
				  nextPutAll: ' blocks (';
				  print: (c at: #blocksSkipped);
				  nextPutAll: ' skipped), ';
				  print: (c at: #run);
				  nextPutAll: ' subjects run, ';
				  print: (c at: #subjectsSkipped);
				  nextPutAll: ' skipped, ';
				  print: (c at: #differences);
				  nextPutAll: ' differences, ';
				  print: (c at: #allowed);
				  nextPutAll: ' allowed';
				  nextPut: Character lf.
			  (c at: #reasons) asSet asSortedCollection do: [ :reason |
				  stream
					  nextPutAll: '    ';
					  print: ((c at: #reasons) occurrencesOf: reason);
					  nextPutAll: ' x ';
					  nextPutAll: reason;
					  nextPut: Character lf ] ] ]
]

{ #category : 'helpers' }
PCRE2TestdataTest >> allowed: anInteger mode: mode [
	"Why a compile error of the code anInteger is allowed where pcre2test compiled, or nil"

	anInteger = 183 ifTrue: [ ^ '\C is disabled in the PCRE2Plugin (NEVER_BACKSLASH_C)' ].
	mode = 2 ifFalse: [ ^ nil ].
	anInteger = 174 ifTrue: [ ^ '(*UTF) is refused in mode 2, which is not UTF (NEVER_UTF)' ].
	anInteger = 193 ifTrue: [ ^ '\N{U+hhhh} is supported only in UTF mode' ].
	(#( 142 162 ) includes: anInteger) ifTrue: [ ^ 'a group name with characters that are not ASCII needs UTF mode' ].
	^ nil
]

{ #category : 'helpers' }
PCRE2TestdataTest >> allowedDifference: expected pattern: pattern options: options subject: subject mode: mode utf: utf [
	"Why a different answer is allowed, or nil: in mode 2 (not UTF), caseless matching of the characters above 127 needs UCP, which PCRE2Options turn on by default; the answer with UCP must then be pcre2test's"

	| ucp answer |
	(mode = 2 and: [ utf and: [ options isCaseless and: [ options ucp not ] ] ]) ifFalse: [ ^ nil ].
	ucp := PCRE2Regex new setPattern: (self wide: pattern) options: (options copy
			        ucp: true;
			        yourself).
	answer := [ self linesOfMatch: (ucp firstMatchIn: (self wide: subject)) utf: utf ]
		          on: Error
		          do: [ :e | ^ nil ].
	^ answer asArray = expected
		  ifTrue: [ 'caseless matching above 127 in mode 2 (not UTF) needs UCP, the default of PCRE2Options' ]
		  ifFalse: [ nil ]
]

{ #category : 'helpers' }
PCRE2TestdataTest >> blocksOf: aName [
	"The test blocks of the output file aName: { pattern. modifiers. cases. why skipped or nil }, a case being { subject line. result lines }"

	| lines blocks i skipIf patternDirective subjectDirective |
	lines := self linesOf: aName.
	blocks := OrderedCollection new.
	skipIf := false.
	patternDirective := false.
	subjectDirective := false.
	i := 1.
	[ i <= lines size ] whileTrue: [
		| line |
		line := lines at: i.
		i := i + 1.
		skipIf
			ifTrue: [ (line beginsWith: '#endif') ifTrue: [ skipIf := false ] ]
			ifFalse: [
				(line notEmpty and: [ line first = $# ]) ifTrue: [
					(line beginsWith: '#if ') ifTrue: [ skipIf := (line allButFirst: 4) trimBoth ~= '!ebcdic' ].
					(line beginsWith: '#pattern') ifTrue: [ patternDirective := self directiveSets: line ].
					(line beginsWith: '#subject') ifTrue: [ subjectDirective := self directiveSets: line ] ].
				(line notEmpty and: [ line first = $/ ]) ifTrue: [
					| text close block cases |
					text := line.
					[ (close := self closeOf: text) isNil and: [ i <= lines size ] ] whileTrue: [
						text := text , (String with: Character lf) , (lines at: i).
						i := i + 1 ].
					cases := OrderedCollection new.
					block := {
						         (text copyFrom: 2 to: (close ifNil: [ text size + 1 ]) - 1).
						         (close
							          ifNil: [ '' ]
							          ifNotNil: [ (text copyFrom: close + 1 to: text size) trimBoth ]).
						         cases.
						         ((patternDirective or: [ subjectDirective ])
							          ifTrue: [ 'after a #pattern or #subject directive' ]
							          ifFalse: [
								          close
									          ifNil: [ 'no closing delimiter' ]
									          ifNotNil: [ nil ] ]) }.
					[ i <= lines size and: [ (lines at: i) trimBoth notEmpty ] ] whileTrue: [
						| next |
						next := lines at: i.
						i := i + 1.
						(self isResultLine: next)
							ifTrue: [
								cases
									ifEmpty: [ block at: 4 put: 'output after the pattern: ' , next ]
									ifNotEmpty: [ cases last last add: next ] ]
							ifFalse: [
								(self isDataComment: next) ifFalse: [
									next first isSeparator
										ifTrue: [
											cases add: {
													next.
													OrderedCollection new } ]
										ifFalse: [ block at: 4 put: 'a line that is neither a subject nor a result: ' , next ] ] ] ].
					blocks add: block ] ] ].
	^ blocks
]

{ #category : 'helpers' }
PCRE2TestdataTest >> closeOf: aString [
	"The index of the / that ends the pattern in aString (which begins with /), or nil"

	| i |
	i := 2.
	[ i <= aString size ] whileTrue: [
		(aString at: i) = $\
			ifTrue: [ i := i + 2 ]
			ifFalse: [
				(aString at: i) = $/ ifTrue: [ ^ i ].
				i := i + 1 ] ].
	^ nil
]

{ #category : 'helpers' }
PCRE2TestdataTest >> count: aReason in: counts [
	counts at: #allowed put: (counts at: #allowed) + 1.
	(counts at: #reasons) add: aReason
]

{ #category : 'helpers' }
PCRE2TestdataTest >> decode: aLine utf: utf [
	"The subject of a data line: pcre2test's escapes decoded (UTF-8 first in a UTF block); nil for what I do not handle"

	| source out i repeatFrom |
	source := utf
		          ifTrue: [ PCRE2Utf8 decode: aLine asByteArray ]
		          ifFalse: [ aLine ].
	out := WriteStream on: (WideString new: source size).
	i := 1.
	[ i <= source size ] whileTrue: [
		| c |
		c := source at: i.
		i := i + 1.
		(c = $] and: [ repeatFrom notNil ])
			ifTrue: [
				| count stop piece |
				(i <= source size and: [ (source at: i) = ${ ]) ifFalse: [ ^ nil ].
				stop := source indexOf: $} startingAt: i.
				stop = 0 ifTrue: [ ^ nil ].
				count := Integer readFrom: (source copyFrom: i + 1 to: stop - 1) ifFail: [ ^ nil ].
				i := stop + 1.
				piece := out contents copyFrom: repeatFrom + 1 to: out position.
				count - 1 timesRepeat: [ out nextPutAll: piece ].
				repeatFrom := nil ]
			ifFalse: [
				c = $\
					ifFalse: [ out nextPut: c ]
					ifTrue: [
						| e value |
						i > source size ifTrue: [ ^ out contents ].
						e := source at: i.
						i := i + 1.
						value := nil.
						e = $\ ifTrue: [ value := 92 ].
						e = $a ifTrue: [ value := 7 ].
						e = $b ifTrue: [ value := 8 ].
						e = $e ifTrue: [ value := 27 ].
						e = $f ifTrue: [ value := 12 ].
						e = $n ifTrue: [ value := 10 ].
						e = $r ifTrue: [ value := 13 ].
						e = $t ifTrue: [ value := 9 ].
						e = $v ifTrue: [ value := 11 ].
						(e between: $0 and: $7) ifTrue: [
							value := e digitValue.
							2 timesRepeat: [
								(i <= source size and: [ (source at: i) between: $0 and: $7 ]) ifTrue: [
									value := value * 8 + (source at: i) digitValue.
									i := i + 1 ] ] ].
						(e = $o or: [ e = $N ]) ifTrue: [
							| stop digits |
							stop := source indexOf: $} startingAt: i.
							stop = 0 ifTrue: [ ^ nil ].
							digits := source copyFrom: i + 1 to: stop - 1.
							e = $N ifTrue: [
								(digits beginsWith: 'U+') ifFalse: [ ^ nil ].
								digits := digits allButFirst: 2 ].
							value := Integer readFrom: digits base: (e = $o
									          ifTrue: [ 8 ]
									          ifFalse: [ 16 ]).
							i := stop + 1 ].
						e = $x ifTrue: [
							(i <= source size and: [ (source at: i) = ${ ])
								ifTrue: [
									| stop |
									stop := source indexOf: $} startingAt: i.
									stop = 0 ifTrue: [ ^ nil ].
									value := Integer readFrom: (source copyFrom: i + 1 to: stop - 1) base: 16.
									i := stop + 1 ]
								ifFalse: [
									value := 0.
									2 timesRepeat: [
										(i <= source size and: [ '0123456789abcdefABCDEF' includes: (source at: i) ]) ifTrue: [
											value := value * 16 + (source at: i) digitValue.
											i := i + 1 ] ] ] ].
						e = $[ ifTrue: [ repeatFrom := out position ].
						value
							ifNil: [
								e = $[ ifFalse: [
									e isAlphaNumeric ifTrue: [ ^ nil ].
									out nextPut: e ] ]
							ifNotNil: [ out nextPut: (Character value: value) ] ] ] ].
	^ out contents
]

{ #category : 'helpers' }
PCRE2TestdataTest >> directiveSets: aLine [
	"Whether a #pattern or #subject line sets a default (it resets them when each of its words begins with -)"

	| words |
	words := (aLine substrings: ' ,') allButFirst.
	^ words anySatisfy: [ :each | each first ~= $- ]
]

{ #category : 'helpers' }
PCRE2TestdataTest >> directory [
	"The testdata directory of PCRE2_TESTDATA_DIR; the test skips without it"

	| name directory |
	name := OSEnvironment current at: 'PCRE2_TESTDATA_DIR' ifAbsent: [ nil ].
	(name isNil or: [ name isEmpty ]) ifTrue: [ self skip: 'PCRE2_TESTDATA_DIR is not set' ].
	directory := name asFileReference.
	directory isDirectory ifFalse: [ self skip: 'no directory ' , name ].
	^ directory
]

{ #category : 'helpers' }
PCRE2TestdataTest >> isDataComment: aLine [
	"A data line beginning with \= and a space: a comment of pcre2test"

	| trimmed |
	trimmed := aLine trimLeft.
	^ (trimmed beginsWith: '\=') and: [ trimmed size = 2 or: [ (trimmed at: 3) isSeparator ] ]
]

{ #category : 'helpers' }
PCRE2TestdataTest >> isResultLine: aLine [
	"An output line of pcre2test after a subject: a group (' 0: ...', '12: ...'), 'No match', or any other line that does not begin with white space"

	aLine isEmpty ifTrue: [ ^ false ].
	(aLine size >= 3 and: [
		 ((aLine at: 1) = $  or: [ (aLine at: 1) isDigit ]) and: [ (aLine at: 2) isDigit and: [ ':+' includes: (aLine at: 3) ] ] ]) ifTrue: [ ^ true ].
	^ aLine first isSeparator not and: [ (self isDataComment: aLine) not ]
]

{ #category : 'helpers' }
PCRE2TestdataTest >> linesOf: aName [
	"The lines of the file aName of the directory, its bytes as Latin-1 characters, split at LF only"

	| bytes text lines start |
	bytes := (self directory / aName) binaryReadStreamDo: [ :stream | stream upToEnd ].
	text := bytes asString.
	lines := OrderedCollection new.
	start := 1.
	1 to: text size do: [ :i |
		(text at: i) = Character lf ifTrue: [
			lines add: (text copyFrom: start to: i - 1).
			start := i + 1 ] ].
	start <= text size ifTrue: [ lines add: (text copyFrom: start to: text size) ].
	^ lines
]

{ #category : 'helpers' }
PCRE2TestdataTest >> linesOfMatch: aMatch utf: utf [
	"What pcre2test prints for a match: every group up to the last one set"

	| last |
	aMatch ifNil: [ ^ #( 'No match' ) ].
	last := 0.
	0 to: aMatch groupCount do: [ :g | (aMatch isSet: g) ifTrue: [ last := g ] ].
	^ (0 to: last) collect: [ :g |
		  String streamContents: [ :stream |
			  g < 10 ifTrue: [ stream space ].
			  stream
				  print: g;
				  nextPutAll: ': '.
			  (aMatch isSet: g)
				  ifTrue: [ stream nextPutAll: (self print: (aMatch at: g) utf: utf) ]
				  ifFalse: [ stream nextPutAll: '<unset>' ] ] ]
]

{ #category : 'helpers' }
PCRE2TestdataTest >> optionsOf: modifiers mode: mode [
	"PCRE2Options for pcre2test's modifiers, or nil when one is not handled"

	| options |
	options := PCRE2Options new
		           ucp: false;
		           newline: #lf;
		           utf32: mode = 3;
		           yourself.
	(modifiers substrings: ',') do: [ :each |
		| modifier |
		modifier := each trimBoth.
		modifier = 'ucp'
			ifTrue: [ options ucp: true ]
			ifFalse: [
				modifier = 'xx'
					ifTrue: [ options extendedMore ]
					ifFalse: [
						modifier = 'utf' ifFalse: [
							(modifier notEmpty and: [ modifier allSatisfy: [ :c | 'imsxn' includes: c ] ]) ifFalse: [ ^ nil ].
							modifier do: [ :c |
								c = $i ifTrue: [ options caseless ].
								c = $m ifTrue: [ options multiline ].
								c = $s ifTrue: [ options dotAll ].
								c = $x ifTrue: [ options extended ].
								c = $n ifTrue: [ options noAutoCapture ] ] ] ] ] ].
	^ options
]

{ #category : 'helpers' }
PCRE2TestdataTest >> print: aString utf: utf [
	"aString as pcre2test prints it: 32 to 126 as they are, others as \xhh (non-UTF, below 256) or \x{hh...}"

	^ String streamContents: [ :stream |
		  aString do: [ :each |
			  | value hex |
			  value := each asInteger.
			  (value between: 32 and: 126)
				  ifTrue: [ stream nextPut: each ]
				  ifFalse: [
					  hex := (value printStringBase: 16) asLowercase.
					  hex size < 2 ifTrue: [ hex := '0' , hex ].
					  (utf not and: [ value < 256 ])
						  ifTrue: [ stream nextPutAll: '\x' , hex ]
						  ifFalse: [ stream nextPutAll: '\x{' , hex , '}' ] ] ] ]
]

{ #category : 'running' }
PCRE2TestdataTest >> run: aName utfModes: utfModes otherModes: otherModes [
	"Run the blocks of the output file aName in its modes; answer the differences that are not allowed"

	| blocks differences |
	blocks := self blocksOf: aName.
	self assert: blocks size > 100 description: 'too few blocks in ' , aName.
	differences := OrderedCollection new.
	(utfModes , otherModes) asSet asSortedCollection do: [ :mode |
		| counts |
		counts := Dictionary new.
		#( #blocks #blocksSkipped #run #subjectsSkipped #differences #allowed ) do: [ :each | counts at: each put: 0 ].
		counts at: #reasons put: Bag new.
		self class counts at: aName , ' mode ' , mode printString , ' ' , engine put: counts.
		blocks do: [ :block |
			| utf |
			utf := ((block at: 2) substrings: ',') anySatisfy: [ :each | each trimBoth = 'utf' ].
			((utf
				  ifTrue: [ utfModes ]
				  ifFalse: [ otherModes ]) includes: mode) ifTrue: [
				counts at: #blocks put: (counts at: #blocks) + 1.
				(self runBlock: block utf: utf mode: mode counts: counts) do: [ :each |
					differences add: aName , ' mode ' , mode printString , ': ' , each ] ] ] ].
	^ differences
]

{ #category : 'running' }
PCRE2TestdataTest >> runBlock: block utf: utf mode: mode counts: counts [
	"Compare one block in a mode; answer its differences that are not allowed"

	| options pattern regex differences |
	differences := OrderedCollection new.
	options := self optionsOf: (block at: 2) mode: mode.
	((block at: 4) notNil or: [ options isNil ]) ifTrue: [
		counts at: #blocksSkipped put: (counts at: #blocksSkipped) + 1.
		^ differences ].
	pattern := utf
		           ifTrue: [ PCRE2Utf8 decode: (block at: 1) asByteArray ]
		           ifFalse: [ block at: 1 ].
	pattern ifNil: [
		counts at: #blocksSkipped put: (counts at: #blocksSkipped) + 1.
		^ differences ].
	regex := PCRE2Regex new setPattern: (mode = 0
			          ifTrue: [ pattern ]
			          ifFalse: [ self wide: pattern ]) options: options.
	[ regex codeFor: mode variant: #search ]
		on: PCRE2CompileError
		do: [ :e |
			(self allowed: e code mode: mode)
				ifNil: [
					counts at: #differences put: (counts at: #differences) + 1.
					differences add: '/' , (block at: 1) , '/ compile error ' , e code printString , ' ' , e messageText ]
				ifNotNil: [ :reason | self count: reason in: counts ].
			^ differences ].
	(block at: 3) do: [ :case |
		| subject expected answer |
		subject := ((case at: 1) includesSubstring: '\=')
			           ifTrue: [ nil ]
			           ifFalse: [ self decode: (case at: 1) trimBoth utf: utf ].
		expected := case at: 2.
		(subject isNil or: [
			 expected isEmpty or: [ expected anySatisfy: [ :each | each ~= 'No match' and: [ (each size >= 3 and: [ (each at: 3) = $: ]) not ] ] ] ])
			ifTrue: [ counts at: #subjectsSkipped put: (counts at: #subjectsSkipped) + 1 ]
			ifFalse: [
				(mode = 0 and: [ subject isOctetString not ])
					ifTrue: [ counts at: #subjectsSkipped put: (counts at: #subjectsSkipped) + 1 ]
					ifFalse: [
						counts at: #run put: (counts at: #run) + 1.
						answer := [
						          self
							          linesOfMatch: (regex firstMatchIn: (self subject: subject mode: mode))
							          utf: utf ]
							          on: Error
							          do: [ :e |
								          {
									          e class name.
									          ((e isKindOf: PCRE2Error)
										           ifTrue: [ e code printString ]
										           ifFalse: [ e messageText ]) } ].
						answer asArray = expected asArray ifFalse: [
							(self
								 allowedDifference: expected asArray
								 pattern: pattern
								 options: options
								 subject: subject
								 mode: mode
								 utf: utf)
								ifNil: [
									counts at: #differences put: (counts at: #differences) + 1.
									differences add: '/' , (block at: 1) , '/' , (block at: 2) , ' on ' , (case at: 1) trimBoth , ': ' , answer asArray printString , ' instead of ' , expected asArray printString ]
								ifNotNil: [ :reason | self count: reason in: counts ] ] ] ] ].
	^ differences
]

{ #category : 'helpers' }
PCRE2TestdataTest >> subject: aString mode: mode [
	"The subject of aString for mode: a ByteString (0), UTF-8 bytes (1), a WideString (2, 3)"

	mode = 0 ifTrue: [ ^ aString asByteString ].
	mode = 1 ifTrue: [ ^ PCRE2Utf8 fromString: aString ].
	^ self wide: aString
]

{ #category : 'tests' }
PCRE2TestdataTest >> testInput1 [
	"Perl-compatible, non-UTF: modes 0 and 2, no difference"

	| differences |
	self requirePlugin.
	self directory.
	differences := self run: 'testoutput1' utfModes: #(  ) otherModes: #( 0 2 ).
	self assert: differences isEmpty description: [ differences size printString , ' differences: ' , (differences first: (differences size min: 5)) asArray printString ]
]

{ #category : 'tests' }
PCRE2TestdataTest >> testInput4 [
	"UTF: modes 3, 1 and 2 (the blocks without utf in modes 0 and 2); a difference only where allowed: says why"

	| differences |
	self requirePlugin.
	self directory.
	differences := self run: 'testoutput4' utfModes: #( 3 1 2 ) otherModes: #( 0 2 ).
	self assert: differences isEmpty description: [ differences size printString , ' differences: ' , (differences first: (differences size min: 5)) asArray printString ]
]
