"
I compare PCRE2 with Pharo's own regular expressions (Rx), which I only read: for 30 patterns of the syntax both share that cannot match an empty string, on 100 random ASCII subjects (a fixed seed), `matchingRangesIn:` of PCRE2 must equal `allRangesOfRegexMatches:` of Rx. The subjects have no underscore (Rx's `\w` has none) and no line ends.
"
Class {
	#name : 'PCRE2RxDifferentialTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'accessing' }
PCRE2RxDifferentialTest >> patterns [
	"Patterns of the common syntax that cannot match an empty string"

	^ #( 'a' 'ab' 'a+' 'ab+' 'a+b+' '[abc]+' '[^abc ]+' 'a|b' 'ab|cd' '(a|b)+c' '\d+' '[0-9]+' '[a-z]+' '[A-Z][a-z]+'
	     'a.c' 'x?y' '(ab)+' 'c[ad]+r' '\s+' '\w+' '\W+' '\D+' 'a*b' 'ba*' '[ab][cd]' '(a|bc)d' 'q+|r+' '[0-9]+\.[0-9]+'
	     'D[a-d]*' '[xyz]+[0-9]' )
]

{ #category : 'running' }
PCRE2RxDifferentialTest >> setUp [
	super setUp.
	self requirePlugin
]

{ #category : 'accessing' }
PCRE2RxDifferentialTest >> subjects [
	"100 random ASCII subjects of 0 to 40 characters"

	| random alphabet |
	random := self random.
	alphabet := 'abcdABCD0123 .xyzqr-'.
	^ (1 to: 100) collect: [ :i |
		  | size |
		  size := (random nextInteger: 41) - 1.
		  String new: size streamContents: [ :stream |
			  size timesRepeat: [ stream nextPut: (alphabet at: (random nextInteger: alphabet size)) ] ] ]
]

{ #category : 'tests' }
PCRE2RxDifferentialTest >> testSameRanges [
	| subjects differences compared |
	subjects := self subjects.
	self assert: subjects size equals: 100.
	differences := OrderedCollection new.
	compared := 0.
	self patterns do: [ :pattern |
		| regex |
		regex := PCRE2 compile: pattern options: (PCRE2Options new
				          ucp: false;
				          yourself).
		subjects do: [ :subject |
			| ours theirs |
			ours := regex matchingRangesIn: subject.
			theirs := (subject allRangesOfRegexMatches: pattern) asArray.
			compared := compared + 1.
			ours = theirs ifFalse: [ differences add: pattern -> subject ] ] ].
	self assert: compared equals: 3000.
	self assert: differences isEmpty description: [ differences size printString , ' differences: ' , (differences first: (differences size min: 5)) asArray printString ]
]
