"
I am signalled when PCRE2 refuses a pattern: my `code` is PCRE2's compile error (101 to 220, or a negative code for a pattern that is not valid UTF), my `messageText` PCRE2's message, my `position` the 1-based index of the character where PCRE2 stopped (of the byte for a ByteArray pattern in mode 1), my `pattern` and `mode` (0 latin1, 1 utf8, 2 wide, 3 utf32) those of the compile.

The code 3 is the plugin's: the pattern has a character that the mode cannot hold (a character above 255 in mode 0, a surrogate in a UTF mode); `position` is its index.
"
Class {
	#name : 'PCRE2CompileError',
	#superclass : 'PCRE2Error',
	#instVars : [
		'pattern',
		'position',
		'mode'
	],
	#category : 'PCRE2-Errors',
	#package : 'PCRE2',
	#tag : 'Errors'
}

{ #category : 'signalling' }
PCRE2CompileError class >> signalCode: anInteger pattern: aPattern position: anIndex mode: aMode [
	^ self new
		  code: anInteger;
		  pattern: aPattern;
		  position: anIndex;
		  mode: aMode;
		  signal
]

{ #category : 'accessing' }
PCRE2CompileError >> defaultMessageText [
	code = 3 ifTrue: [ ^ 'the pattern has a character that mode ' , mode printString , ' cannot hold' ].
	^ super defaultMessageText
]

{ #category : 'accessing' }
PCRE2CompileError >> mode [
	^ mode
]

{ #category : 'accessing' }
PCRE2CompileError >> mode: anInteger [
	mode := anInteger
]

{ #category : 'accessing' }
PCRE2CompileError >> pattern [
	^ pattern
]

{ #category : 'accessing' }
PCRE2CompileError >> pattern: aPattern [
	pattern := aPattern
]

{ #category : 'accessing' }
PCRE2CompileError >> position [
	"The 1-based index of the character (byte, for a ByteArray pattern in mode 1) where PCRE2 stopped"

	^ position
]

{ #category : 'accessing' }
PCRE2CompileError >> position: anIndex [
	position := anIndex
]
