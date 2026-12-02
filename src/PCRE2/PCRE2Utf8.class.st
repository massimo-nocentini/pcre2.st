"
I am a UTF-8 subject: a ByteArray that PCRE2 matches in mode 1 (its 8-bit library in UTF mode), with UTF-8 semantics: `.` is one character, `\x{20ac}` and `\p{Greek}` work, and PCRE2 checks the bytes (an invalid sequence signals `PCRE2UtfError` with the position of its byte, unless the regex says `invalidUtf: #skip`).

`PCRE2Utf8 on: aByteArray` and `aByteArray pcre2Utf8` make me; `PCRE2Utf8 fromString: aString` encodes a String first. I keep `aByteArray` itself when it is read-only, else a read-only copy made once: the plugin then knows that the bytes it checked on the first call of a search cannot change, and skips the check on the next calls (send `beReadOnlyObject` to the ByteArray first to avoid the copy).

With `invalidUtf: #skip` a byte that does not start a valid sequence is one character, which `string` decodes as U+FFFD: the character intervals and `firstMatchIn:startingAt:` count it, so they index `string`.

The offsets of the plugin are byte offsets. A `PCRE2Match` of mine answers both: `byteInterval` (exact, in bytes) and `interval` (in characters, counted lazily by a `PCRE2Utf8Index` that all the matches of one search share, so that a walk over every match, its groups included, stays linear). `string` and `at:` answer decoded Strings, `byteString` the bytes. `firstMatchIn:startingAt:` takes a character index. Substitution answers a ByteArray (UTF-8; the replacement is encoded to UTF-8 first), splitting decoded Strings.
"
Class {
	#name : 'PCRE2Utf8',
	#superclass : 'Object',
	#instVars : [
		'bytes'
	],
	#category : 'PCRE2-Core',
	#package : 'PCRE2',
	#tag : 'Core'
}

{ #category : 'converting' }
PCRE2Utf8 class >> decode: aByteArray [
	"The String of the UTF-8 bytes aByteArray (a ByteString when every character fits).  A byte that does not begin a valid sequence (possible with invalidUtf: #skip) becomes U+FFFD: the characters the plugin counts (primUtf8Count:from:to:), so that the character intervals of a match index this String.  Unlike Pharo's utf8Decoded, a leading U+FEFF is a character like any other"

	| out i size |
	size := aByteArray size.
	out := WriteStream on: (String new: size).
	i := 1.
	[ i <= size ] whileTrue: [
		| byte value extra |
		byte := aByteArray at: i.
		byte < 16r80
			ifTrue: [
				value := byte.
				extra := 0 ]
			ifFalse: [
				byte < 16rC2
					ifTrue: [ extra := -1 ]
					ifFalse: [
						byte < 16rE0
							ifTrue: [
								value := byte bitAnd: 16r1F.
								extra := 1 ]
							ifFalse: [
								byte < 16rF0
									ifTrue: [
										value := byte bitAnd: 16r0F.
										extra := 2 ]
									ifFalse: [
										byte < 16rF5
											ifTrue: [
												value := byte bitAnd: 16r07.
												extra := 3 ]
											ifFalse: [ extra := -1 ] ] ] ] ].
		(extra > 0 and: [ i + extra <= size and: [ (1 to: extra) allSatisfy: [ :k | ((aByteArray at: i + k) bitAnd: 16rC0) = 16r80 ] ] ])
			ifTrue: [
				1 to: extra do: [ :k | value := (value bitShift: 6) bitOr: ((aByteArray at: i + k) bitAnd: 16r3F) ].
				((extra = 2 and: [ value < 16r800 or: [ value between: 16rD800 and: 16rDFFF ] ]) or: [
					 extra = 3 and: [ value < 16r10000 or: [ value > 16r10FFFF ] ] ]) ifTrue: [ extra := -1 ] ]
			ifFalse: [ extra = 0 ifFalse: [ extra := -1 ] ].
		extra < 0
			ifTrue: [
				out nextPut: (Character value: 16rFFFD).
				i := i + 1 ]
			ifFalse: [
				out nextPut: (Character value: value).
				i := i + extra + 1 ] ].
	^ out contents
]

{ #category : 'instance creation' }
PCRE2Utf8 class >> fromString: aString [
	"A UTF-8 subject of aString encoded"

	aString isString ifFalse: [ ^ PCRE2ArgumentError signal: 'not a String: ' , aString printString ].
	^ self on: (aString utf8Encoded
			   beReadOnlyObject;
			   yourself)
]

{ #category : 'instance creation' }
PCRE2Utf8 class >> on: aByteArray [
	"A UTF-8 subject of the bytes of aByteArray: aByteArray itself when it is read-only, else a read-only copy"

	aByteArray class == ByteArray ifFalse: [ ^ PCRE2ArgumentError signal: 'a UTF-8 subject is a ByteArray, not ' , aByteArray printString ].
	^ self new setBytes: (aByteArray isReadOnlyObject
			   ifTrue: [ aByteArray ]
			   ifFalse: [
				   aByteArray copy
					   beReadOnlyObject;
					   yourself ])
]

{ #category : 'comparing' }
PCRE2Utf8 >> = anObject [
	^ self class == anObject class and: [ bytes = anObject bytes ]
]

{ #category : 'accessing' }
PCRE2Utf8 >> bytes [
	"The read-only ByteArray of my UTF-8 bytes"

	^ bytes
]

{ #category : 'comparing' }
PCRE2Utf8 >> hash [
	^ bytes hash
]

{ #category : 'accessing' }
PCRE2Utf8 >> pcre2SubjectMode [
	"The mode PCRE2 matches me in: 1 (UTF-8, PCRE2's 8-bit library in UTF mode)"

	^ 1
]

{ #category : 'printing' }
PCRE2Utf8 >> printOn: aStream [
	super printOn: aStream.
	aStream
		nextPut: $(;
		print: bytes size;
		nextPutAll: ' bytes)'
]

{ #category : 'initialization' }
PCRE2Utf8 >> setBytes: aByteArray [
	bytes := aByteArray
]

{ #category : 'accessing' }
PCRE2Utf8 >> size [
	"The number of my bytes"

	^ bytes size
]

{ #category : 'accessing' }
PCRE2Utf8 >> string [
	"My bytes decoded"

	^ PCRE2Utf8 decode: bytes
]
