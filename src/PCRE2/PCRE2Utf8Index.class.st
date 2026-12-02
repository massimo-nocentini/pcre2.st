"
I turn byte offsets of a UTF-8 subject into character counts, for the `PCRE2Match`es of one search (`PCRE2Utf8`): I remember the last byte offset I was asked about and the number of characters before it, and count only the bytes between it and the next offset (`primUtf8Count:from:to:`, in C). A walk forward over every match thus counts each byte once; an offset before the last one starts again from the beginning.

`scanned` is the number of bytes I have counted so far (the tests check that a forward walk stays linear).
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

{ #category : 'accessing' }
PCRE2Utf8Index >> bytes [
	^ bytes
]

{ #category : 'converting' }
PCRE2Utf8Index >> charactersBefore: anOffset [
	"The number of characters in the bytes before the 0-based byte offset anOffset"

	| answer |
	anOffset < byteOffset ifTrue: [
		byteOffset := 0.
		characters := 0 ].
	answer := PCRE2Primitives primUtf8Count: bytes from: byteOffset to: anOffset.
	answer pcre2Failed ifTrue: [ ^ answer signal ].
	scanned := scanned + (anOffset - byteOffset).
	characters := characters + answer.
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
