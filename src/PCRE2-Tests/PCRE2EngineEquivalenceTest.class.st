"
I test that the engines and the time slices do not change answers: for 200 pairs of a pattern and a subject that stay far below every limit (the JIT and the interpreter count the match limit differently), the offsets of every match are the same with JIT code and with PCRE2's interpreter, and with no time slices, with the default ones and with slices of one millisecond. Without a working JIT, only the slices are compared.
"
Class {
	#name : 'PCRE2EngineEquivalenceTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'building suites' }
PCRE2EngineEquivalenceTest class >> engines [
	^ #( #any )
]

{ #category : 'helpers' }
PCRE2EngineEquivalenceTest >> answersOf: aPattern in: aSubject jit: aBoolean slice: anInteger [
	| regex |
	regex := PCRE2 compile: aPattern options: (PCRE2Options new jit: aBoolean; yourself).
	regex matchContext: (PCRE2MatchContext new
			 timeSlice: anInteger;
			 useJit: aBoolean;
			 yourself).
	^ regex matchesIn: aSubject collect: [ :each | each offsets asArray ]
]

{ #category : 'helpers' }
PCRE2EngineEquivalenceTest >> patterns [
	"20 patterns"

	^ #( '\d+' '\w+' '[a-z]+\d*' '(a|b)*c' '\bfoo\b' '(?i)FOO' '(\w)\1' 'x*' '^\w' '(?m)^\w+$' '\s+' '(?<=a)b' 'b(?=c)' '[^abc]+' '(foo|bar|baz)+' 'a.c' '(?s)a.c' '\p{Lu}\p{Ll}+' '(\d+)-(\d+)' '(?:ab)+?' )
]

{ #category : 'running' }
PCRE2EngineEquivalenceTest >> setUp [
	super setUp.
	self requirePlugin
]

{ #category : 'helpers' }
PCRE2EngineEquivalenceTest >> subjects [
	"10 subjects: 8 random ones over a small alphabet, and 2 fixed ones"

	| random alphabet |
	random := self random.
	alphabet := 'abcfoxrz019 -' , String lf , String cr , (self stringOf: #( 233 201 )).
	^ ((1 to: 8) collect: [ :i |
		   String new: 50 + (i * 40) streamContents: [ :stream |
			   50 + (i * 40) timesRepeat: [ stream nextPut: (alphabet at: (random nextInteger: alphabet size)) ] ] ]) asArray
	  , { 'foo bar baz foobar 12-34 abab aac abc Foo Bar'. self wide: 'xx 2026-12-02 ccc foo' }
]

{ #category : 'tests' }
PCRE2EngineEquivalenceTest >> testEngines [
	| pairs |
	PCRE2 jitAvailable ifFalse: [ self skip: 'the JIT of the PCRE2Plugin does not work here' ].
	pairs := 0.
	self patterns do: [ :pattern |
		self subjects do: [ :subject |
			self
				assert: (self answersOf: pattern in: subject jit: true slice: 0)
				equals: (self answersOf: pattern in: subject jit: false slice: 0).
			pairs := pairs + 1 ] ].
	self assert: pairs equals: 200
]

{ #category : 'tests' }
PCRE2EngineEquivalenceTest >> testSlices [
	| pairs jit |
	jit := PCRE2 jitAvailable.
	pairs := 0.
	self patterns do: [ :pattern |
		self subjects do: [ :subject |
			| reference |
			reference := self answersOf: pattern in: subject jit: jit slice: 0.
			self assert: (self answersOf: pattern in: subject jit: jit slice: nil) equals: reference.
			self assert: (self answersOf: pattern in: subject jit: jit slice: 1) equals: reference.
			self assert: (self answersOf: pattern in: subject jit: false slice: 1) equals: (self answersOf: pattern in: subject jit: false slice: 0).
			pairs := pairs + 1 ] ].
	self assert: pairs equals: 200
]
