"
I turn byte offsets of a UTF-8 subject into character counts, for the `PCRE2Match`es of one search (`PCRE2Utf8`): I remember the last byte offset I was asked about and the number of characters before it, and count only the bytes between it and the next offset (`primUtf8Count:from:to:`, in C), forward, or backward when the next offset is before it and nearer to it than to the start. A walk over every match, asking each one for its interval and the intervals of its groups in any order, thus counts each byte a bounded number of times: about once, plus the bytes of the matches walked back over.

A character is a valid UTF-8 sequence, or a byte that does not start one (possible with `invalidUtf: #skip`), as `PCRE2Utf8 class>>decode:` decodes it (one U+FFFD each): the character intervals index the decoded String.

`scanned` is the number of bytes I have counted so far (the tests check that a walk stays linear).
"
Class {
	#name : 'PCRE2Utf8Index',
	#superclass : 'Object',
	#instVars : [
		'bytes',
		'byteOffset',
		'characters',
		'scanned'
	],
	#category : 'PCRE2-Core',
	#package : 'PCRE2',
	#tag : 'Core'
}

{ #category : 'instance creation' }
PCRE2Utf8Index class >> on: aByteArray [
	^ self new setBytes: aByteArray
]

{ #category : 'converting' }
PCRE2Utf8Index >> charactersBefore: anOffset [
	"The number of characters in the bytes before the 0-based byte offset anOffset: counted from the last offset, forward or backward, or from the start when that is nearer"

	| answer |
	anOffset < byteOffset ifTrue: [
		anOffset < (byteOffset - anOffset) ifTrue: [
			byteOffset := 0.
			characters := 0 ] ].
	anOffset < byteOffset
		ifTrue: [
			answer := PCRE2Primitives primUtf8Count: bytes from: anOffset to: byteOffset.
			answer pcre2Failed ifTrue: [ ^ answer signal ].
			scanned := scanned + (byteOffset - anOffset).
			characters := characters - answer ]
		ifFalse: [
			answer := PCRE2Primitives primUtf8Count: bytes from: byteOffset to: anOffset.
			answer pcre2Failed ifTrue: [ ^ answer signal ].
			scanned := scanned + (anOffset - byteOffset).
			characters := characters + answer ].
	byteOffset := anOffset.
	^ characters
]

{ #category : 'converting' }
PCRE2Utf8Index >> intervalFrom: start to: end [
	"The character interval of the bytes from the 0-based offset start to end (excluded)"

	| first |
	first := (self charactersBefore: start) + 1.
	^ first to: (self charactersBefore: end)
]

{ #category : 'accessing' }
PCRE2Utf8Index >> scanned [
	"The number of bytes counted so far"

	^ scanned
]

{ #category : 'initialization' }
PCRE2Utf8Index >> setBytes: aByteArray [
	bytes := aByteArray.
	byteOffset := 0.
	characters := 0.
	scanned := 0
]

{ #category : 'copying' }
PCRE2Utf8Index >> veryDeepInner: deepCopier [
	"A very deep copy shares the read-only bytes of the PCRE2Utf8 (as its veryDeepInner: does), whichever of the two the copier meets first; my other instance variables are SmallIntegers"

	deepCopier references at: bytes ifAbsentPut: [ bytes ]
]
