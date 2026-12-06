"
I measure PCRE2's callouts (gate G-C part 2 of the Phase 2 specification, M5 and T4): `\w+(?C1)` over 1 MB of text with the block `[ :c | 0 ]`, against the same search without the callout (and against `\w+` without any): microseconds, best of `repeats` (5) after a warm-up, each after `Smalltalk garbageCollectMost`; the cost per callout in nanoseconds (T4: at most 500). `PCRE2CalloutBenchmark run` answers the table as text.
"
Class {
	#name : 'PCRE2CalloutBenchmark',
	#superclass : 'Object',
	#instVars : [
		'size',
		'repeats'
	],
	#category : 'PCRE2-Callouts-Benchmarks',
	#package : 'PCRE2-Callouts-Benchmarks'
}

{ #category : 'running' }
PCRE2CalloutBenchmark class >> run [

	^ self new report
]

{ #category : 'measuring' }
PCRE2CalloutBenchmark >> bestOf: aBlock [

	aBlock value.
	^ ((1 to: repeats) collect: [ :k |
		   | start |
		   Smalltalk garbageCollectMost.
		   start := Time microsecondClockValue.
		   aBlock value.
		   Time microsecondClockValue - start ]) min
]

{ #category : 'initialization' }
PCRE2CalloutBenchmark >> initialize [

	size := 1000000.
	repeats := 5
]

{ #category : 'running' }
PCRE2CalloutBenchmark >> report [

	| subject plain withCallout noCallout count tPlain tCallout tNone stream |
	subject := self subject.
	plain := PCRE2 compile: '\w+'.
	noCallout := PCRE2 compile: '\w+(?C1)'.
	withCallout := (PCRE2 compile: '\w+(?C1)')
		               matchContext: (PCRE2MatchContext new
				                callout: [ :c |
					                count := count + 1.
					                0 ];
				                yourself);
		               yourself.
	count := 0.
	tPlain := self bestOf: [ plain matchesIn: subject ].
	tNone := self bestOf: [ noCallout matchesIn: subject ].
	tCallout := self bestOf: [
		            count := 0.
		            withCallout matchesIn: subject ].
	stream := WriteStream on: String new.
	stream
		nextPutAll: 'M5 \w+ over ' , size printString , ' characters (us): ';
		print: tPlain;
		lf;
		nextPutAll: 'M5 \w+(?C1) without a callout block (us): ';
		print: tNone;
		lf;
		nextPutAll: 'M5 \w+(?C1) with [ :c | 0 ], ' , count printString , ' callouts (us): ';
		print: tCallout;
		lf;
		nextPutAll: 'M5 cost per callout (ns; T4 <= 500): ';
		print: ((tCallout - tNone) * 1000 / count) rounded;
		nextPutAll: ' ns';
		lf.
	^ stream contents
]

{ #category : 'accessing' }
PCRE2CalloutBenchmark >> repeats: anInteger [

	repeats := anInteger
]

{ #category : 'accessing' }
PCRE2CalloutBenchmark >> size: anInteger [

	size := anInteger
]

{ #category : 'data' }
PCRE2CalloutBenchmark >> subject [
	"size characters of words of 1 to 9 letters, a fixed seed"

	| random stream |
	random := Random seed: 42.
	stream := WriteStream on: (String new: size).
	[ stream position < size ] whileTrue: [
		(random nextInteger: 9) timesRepeat: [ stream nextPut: (Character value: 96 + (random nextInteger: 26)) ].
		stream nextPut: $  ].
	^ stream contents first: size
]
