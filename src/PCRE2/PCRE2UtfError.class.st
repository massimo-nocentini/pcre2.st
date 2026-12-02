"
I am signalled when a subject matched in a UTF mode is not valid UTF (codes -3 to -23 for UTF-8, -27 and -28 for UTF-32), or when a search starts inside a UTF-8 character (-36). My `position` is the 1-based index of the byte (mode 1) or of the character (mode 3) where PCRE2 found the error.

A WideString with values that are not code points is matched in mode 2 instead, where every value is a character: only `PCRE2Options>>utf32:` asks for mode 3, and such a subject falls back to mode 2.
"
Class {
	#name : 'PCRE2UtfError',
	#superclass : 'PCRE2MatchError',
	#instVars : [
		'position'
	],
	#category : 'PCRE2-Errors',
	#package : 'PCRE2',
	#tag : 'Errors'
}

{ #category : 'accessing' }
PCRE2UtfError >> position [
	^ position
]

{ #category : 'accessing' }
PCRE2UtfError >> position: anIndex [
	position := anIndex
]
