"
I am a UTF-8 subject: a ByteArray that PCRE2 matches in mode 1 (its 8-bit library in UTF mode), with UTF-8 semantics: `.` is one character, `\x{20ac}` and `\p{Greek}` work, and PCRE2 checks the bytes (an invalid sequence signals `PCRE2UtfError` with the position of its byte, unless the regex says `invalidUtf: #skip`).

`PCRE2Utf8 on: aByteArray` and `aByteArray pcre2Utf8` make me; `PCRE2Utf8 fromString: aString` encodes a String first. I always keep a private read-only copy of the bytes, made once (`on:` copies a read-only ByteArray too; `fromString:` keeps its own new encoding), which no object outside PCRE2 references: `bytes` answers a new copy, the substrings of my matches are copies, and my matches keep me as their subject. Inside PCRE2 the same read-only bytes are what a search hands to the plugin (the private sends `pcre2Units`, `PCRE2Regex>>#subjectUnits:` and `PCRE2Match>>#units`), and the `PCRE2Utf8Index` of a search's matches (`PCRE2Match>>#utf8Index`) keeps them to count characters; none of these answers them to other code or writes them. `copy` and `veryDeepCopy` share them (they are read-only), and a copy that Fuel materializes, or that my `storeString` makes, keeps its own private read-only copy. So nothing but a misuse can change the bytes that the plugin checked on the first call of a search, and the next calls tell it to skip the check (the validated flag of `primitiveScan`: a find-all of `\w+` over 16 MiB of UTF-8 takes 0.123 s so, 4.07 s when every call of 4,096 matches checks the bytes again).

The flag is a promise that the plugin cannot verify: bytes that were not checked, or changed since, make PCRE2 read outside the subject and its Unicode tables and can crash the VM. Making my bytes writable (`beWritableObject` on what the private sends above or `instVarNamed:` answer) and changing them, or passing the flag in a direct call of `PCRE2Primitives`, is such a misuse, as is any wrong primitive call (the plugin honours the flag only for a read-only subject, so the bytes must also be made read-only again before the next call).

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
	^ self new setBytes: aString utf8Encoded
]

{ #category : 'instance creation' }
PCRE2Utf8 class >> on: aByteArray [
	"A UTF-8 subject of the bytes of aByteArray, of which I keep a private read-only copy (also when aByteArray is read-only: its owner could make it writable again)"

	aByteArray class == ByteArray ifFalse: [ ^ PCRE2ArgumentError signal: 'a UTF-8 subject is a ByteArray, not ' , aByteArray printString ].
	^ self new setBytes: aByteArray copy
]

{ #category : 'comparing' }
PCRE2Utf8 >> = anObject [
	^ self class == anObject class and: [ bytes = anObject pcre2Units ]
]

{ #category : 'accessing' }
PCRE2Utf8 >> bytes [
	"A copy of my UTF-8 bytes, a new ByteArray each time: my own stay private (see the class comment)"

	^ bytes copy
]

{ #category : 'comparing' }
PCRE2Utf8 >> hash [
	^ bytes hash
]

{ #category : 'private' }
PCRE2Utf8 >> pcre2Units [
	"My private read-only bytes, which the plugin reads (PCRE2Regex>>#subjectUnits:): never keep them where other code can reach them, never make them writable"

	^ bytes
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
	"aByteArray is a new ByteArray that no other object references: it becomes my private read-only bytes"

	bytes := aByteArray.
	bytes beReadOnlyObject
]

{ #category : 'copying' }
PCRE2Utf8 >> veryDeepInner: deepCopier [
	"A very deep copy shares my private read-only bytes, as copy does (a deep copy of them would be writable, and each search of it would have the plugin check them again on every call); so does a PCRE2Utf8Index of my matches copied in the same graph (its veryDeepInner:)"

	deepCopier references at: bytes ifAbsentPut: [ bytes ]
]

{ #category : 'serialization' }
PCRE2Utf8 >> fuelAfterMaterialization [
	"Fuel materializes my bytes as a new writable ByteArray, referenced only by the materialized graph: make it read-only again, so that my searches skip the UTF check from their second call"

	bytes beReadOnlyObject
]

{ #category : 'printing' }
PCRE2Utf8 >> storeOn: aStream [
	"(PCRE2Utf8 on: #[...]): the evaluation makes its own private read-only copy of the literal bytes"

	aStream
		nextPutAll: '(';
		nextPutAll: self class name;
		nextPutAll: ' on: ';
		store: bytes;
		nextPut: $)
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
