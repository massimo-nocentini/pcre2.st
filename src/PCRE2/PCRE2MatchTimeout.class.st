"
I am signalled when a search spends longer than the `timeout` of its `PCRE2MatchContext` in the plugin: only the time of the calls of the plugin counts (the sum of what each one measured), not the time of a block between them (`matchesIn:do:`) or of the other processes that ran meanwhile, so a slow block never times out a fast search. The timeout is checked between the calls of the plugin, which end at a time slice with the JIT, but with the interpreter (WebAssembly, `PHARO_PCRE2_NO_JIT`, `useJit: false`) only after a match, so a long stretch without a match is not cut and may run past the timeout. My `elapsed` is the Duration the search spent in the plugin; my `limitName` is `#time`.
"
Class {
	#name : 'PCRE2MatchTimeout',
	#superclass : 'PCRE2LimitExceeded',
	#instVars : [
		'elapsed'
	],
	#category : 'PCRE2-Errors',
	#package : 'PCRE2',
	#tag : 'Errors'
}

{ #category : 'signalling' }
PCRE2MatchTimeout class >> signalElapsed: aDuration [
	^ self new
		  elapsed: aDuration;
		  signal
]

{ #category : 'accessing' }
PCRE2MatchTimeout >> defaultMessageText [
	^ 'the search spent ' , elapsed printString , ' in the plugin, more than its timeout'
]

{ #category : 'accessing' }
PCRE2MatchTimeout >> elapsed [
	^ elapsed
]

{ #category : 'accessing' }
PCRE2MatchTimeout >> elapsed: aDuration [
	elapsed := aDuration
]

{ #category : 'accessing' }
PCRE2MatchTimeout >> limitName [
	^ #time
]
