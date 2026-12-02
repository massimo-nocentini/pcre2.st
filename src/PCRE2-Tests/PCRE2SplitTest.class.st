"
I test `split:` and `split:limit:`: the pieces between the matches, empty pieces kept, groups ignored, empty matches, limits, every kind of subject, and more pieces than one call of the plugin delivers.
"
Class {
	#name : 'PCRE2SplitTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'running' }
PCRE2SplitTest >> setUp [
	super setUp.
	self requirePlugin
]

{ #category : 'tests' }
PCRE2SplitTest >> testLimit [
	| regex |
	regex := PCRE2 compile: ','.
	self assert: (regex split: 'a,b,c,d' limit: 2) equals: #( 'a' 'b,c,d' ).
	self assert: (regex split: 'a,b,c,d' limit: 1) equals: #( 'a,b,c,d' ).
	self assert: (regex split: 'a,b,c,d' limit: 4) equals: #( 'a' 'b' 'c' 'd' ).
	self assert: (regex split: 'a,b,c,d' limit: 10) equals: #( 'a' 'b' 'c' 'd' ).
	self assert: (regex split: 'a,b' limit: nil) equals: #( 'a' 'b' ).
	self should: [ regex split: 'a,b' limit: 0 ] raise: PCRE2ArgumentError.
	self should: [ regex split: 'a,b' limit: 'x' ] raise: PCRE2ArgumentError.
	self should: [ regex split: 42 limit: 1 ] raise: PCRE2SubjectError
]

{ #category : 'tests' }
PCRE2SplitTest >> testManyPieces [
	"More matches than one call delivers"

	| subject pieces |
	subject := String new: 20001 streamContents: [ :stream |
		           (1 to: 10000) do: [ :i | stream nextPut: $x ] separatedBy: [ stream nextPut: $, ] ].
	pieces := (PCRE2 compile: ',') split: subject.
	self assert: pieces size equals: 10000.
	self assert: (pieces allSatisfy: [ :each | each = 'x' ]).
	pieces := (PCRE2 compile: ',') split: subject limit: 5000.
	self assert: pieces size equals: 5000.
	self assert: pieces last size equals: 10001
]

{ #category : 'tests' }
PCRE2SplitTest >> testPieces [
	self assert: ((PCRE2 compile: ',') split: 'a,,b,') equals: #( 'a' '' 'b' '' ).
	self assert: ((PCRE2 compile: '\s*,\s*') split: 'a , b,c') equals: #( 'a' 'b' 'c' ).
	self assert: ((PCRE2 compile: ',') split: 'abc') equals: #( 'abc' ).
	self assert: ((PCRE2 compile: ',') split: '') equals: #( '' ).
	self assert: ((PCRE2 compile: ',') split: ',') equals: #( '' '' ).
	"groups are ignored"
	self assert: ((PCRE2 compile: '(,)') split: 'a,b') equals: #( 'a' 'b' ).
	"an empty match splits too"
	self assert: ((PCRE2 compile: 'x*') split: 'abc') equals: #( '' 'a' 'b' 'c' '' ).
	self assert: ((PCRE2 compile: '\b') split: 'ab cd') equals: #( '' 'ab' ' ' 'cd' '' )
]

{ #category : 'tests' }
PCRE2SplitTest >> testSubjects [
	| pieces lambda |
	pieces := (PCRE2 compile: ',') split: #'a,b'.
	self assert: pieces equals: #( 'a' 'b' ).
	self assert: (pieces allSatisfy: [ :each | each class == ByteString ]).
	lambda := self stringOf: #( 16r3BB ).
	pieces := (PCRE2 compile: ',') split: 'a,' , lambda.
	self assert: pieces equals: { 'a'. lambda }.
	pieces := (PCRE2 compile: lambda) split: 'a' , lambda , 'b'.
	self assert: pieces equals: #( 'a' 'b' ).
	pieces := (PCRE2 compile: '[^' , lambda , ']') split: 'ab'.
	self assert: pieces equals: #( '' '' '' ).
	pieces := (PCRE2 compile: ',') split: 'a,b' asText.
	self assert: pieces equals: #( 'a' 'b' ).
	pieces := (PCRE2 compile: ',') split: #[ 97 44 98 ].
	self assert: pieces equals: #( #[ 97 ] #[ 98 ] ).
	"UTF-8: decoded pieces"
	pieces := (PCRE2 compile: '\s') split: (PCRE2Utf8 fromString: 'a ' , lambda , ' b').
	self assert: pieces equals: { 'a'. lambda. 'b' }
]
