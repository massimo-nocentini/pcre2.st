"
I test the errors: the class of each of PCRE2's codes, their fields and messages, and what a `PCRE2Failure` signals. The messages of PCRE2 need the plugin; the rest does not.
"
Class {
	#name : 'PCRE2ErrorTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'building suites' }
PCRE2ErrorTest class >> engines [
	^ #( #any )
]

{ #category : 'tests' }
PCRE2ErrorTest >> testClassForCode [
	#( -47 -53 -63 -46 ) do: [ :each | self assert: (PCRE2Error classForCode: each) identicalTo: PCRE2LimitExceeded ].
	((-23 to: -3) asArray , #( -27 -28 -36 )) do: [ :each | self assert: (PCRE2Error classForCode: each) identicalTo: PCRE2UtfError ].
	(#( -35 -49 -55 -69 -70 -76 ) , (-61 to: -57) asArray) do: [ :each |
		self assert: (PCRE2Error classForCode: each) identicalTo: PCRE2SubstituteError ].
	#( -56 -71 -72 -73 -74 99 ) do: [ :each | self assert: (PCRE2Error classForCode: each) identicalTo: PCRE2InternalError ].
	#( 3 101 114 220 ) do: [ :each | self assert: (PCRE2Error classForCode: each) identicalTo: PCRE2CompileError ].
	#( -48 -75 -44 -1 -2 ) do: [ :each | self assert: (PCRE2Error classForCode: each) identicalTo: PCRE2MatchError ].
	"the hierarchy"
	self assert: (PCRE2MatchTimeout inheritsFrom: PCRE2LimitExceeded).
	self assert: (PCRE2LimitExceeded inheritsFrom: PCRE2MatchError).
	self assert: (PCRE2UtfError inheritsFrom: PCRE2MatchError).
	{ PCRE2Unavailable. PCRE2CompileError. PCRE2MatchError. PCRE2SubstituteError. PCRE2SubjectError. PCRE2ArgumentError. PCRE2InternalError }
		do: [ :each | self assert: (each inheritsFrom: PCRE2Error) ].
	self assert: (PCRE2Error inheritsFrom: Error)
]

{ #category : 'tests' }
PCRE2ErrorTest >> testFailures [
	| failure |
	failure := PCRE2Failure on: #'bad argument'.
	self assert: failure pcre2Failed.
	self deny: failure isNotFound.
	self deny: failure isUnavailable.
	self deny: 42 pcre2Failed.
	self deny: nil pcre2Failed.
	self assert: (failure printString includesSubstring: 'bad argument').
	self should: [ failure signal ] raise: PCRE2InternalError.
	self assert: ([ failure signal ] on: PCRE2InternalError do: [ :e | e messageText ]) equals: 'pcre2.st bug: a primitive of the PCRE2Plugin failed with #''bad argument'''.
	self assert: (PCRE2Failure on: #'not found') isNotFound.
	self assert: (PCRE2Failure on: #'insufficient object memory') isNoMemory.
	self should: [ (PCRE2Failure on: #'insufficient object memory') signal ] raise: OutOfMemory
]

{ #category : 'tests' }
PCRE2ErrorTest >> testFields [
	| e |
	self assert: (PCRE2Error code: -47) limitName equals: #match.
	self assert: (PCRE2Error code: -53) limitName equals: #depth.
	self assert: (PCRE2Error code: -63) limitName equals: #heap.
	self assert: (PCRE2Error code: -46) limitName equals: #jitStack.
	self assert: PCRE2MatchTimeout new limitName equals: #time.
	e := [ PCRE2MatchTimeout signalElapsed: 2 seconds ] on: PCRE2LimitExceeded do: [ :ex | ex ].
	self assert: e elapsed equals: 2 seconds.
	e := [ PCRE2CompileError signalCode: 3 pattern: 'x' position: 1 mode: 0 ] on: PCRE2Error do: [ :ex | ex ].
	self assert: e code equals: 3.
	self assert: e pattern equals: 'x'.
	self assert: e position equals: 1.
	self assert: e mode equals: 0.
	self assert: e messageText equals: 'the pattern has a character that mode 0 cannot hold'.
	e := [ PCRE2SubjectError signalFor: 42 ] on: PCRE2Error do: [ :ex | ex ].
	self assert: e subject equals: 42.
	self assert: e messageText equals: 'PCRE2 cannot match a SmallInteger'.
	self assert: (PCRE2Error code: 99) messageText equals: 'PCRE2Plugin bug: the consistency check of the engine failed (status 99)'.
	self assert: PCRE2Unavailable new messageText equals: 'PCRE2Plugin not available'
]

{ #category : 'tests' }
PCRE2ErrorTest >> testMessages [
	"PCRE2's own messages"

	self requirePlugin.
	self assert: (PCRE2Error code: 114) messageText equals: 'missing closing parenthesis'.
	self assert: (PCRE2Error code: -47) messageText equals: 'match limit exceeded'.
	self assert: ((PCRE2Error code: -71) messageText beginsWith: 'PCRE2Plugin bug: ').
	self assert: (PCRE2Primitives errorMessage: 100000) isNil
]
