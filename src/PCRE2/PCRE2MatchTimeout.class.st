"
I am signalled when a search runs longer than the `timeout` of its `PCRE2MatchContext`: the plugin answers between its time slices, and the timeout is checked there. My `elapsed` is the Duration the search took; my `limitName` is `#time`.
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
	^ 'the search took ' , elapsed printString , ', more than its timeout'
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
