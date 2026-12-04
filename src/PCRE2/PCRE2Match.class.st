"
I am one match of a `PCRE2Regex` in a subject: the `offsets` the plugin answered (a WordArray of the 0-based start and end of the whole match and of each group, 16rFFFFFFFF for a group that did not take part), with the subject and the regex. Indices are 1-based character indices and intervals inclusive.

- `string` (the whole match), `at:` a group number (0 the whole match) or a name: the substring, or nil when the group is unset (a name of several groups, with `dupNames`, answers the first that is set);
- `interval` and `intervalAt:`, `start` and `stop`, `startAt:` and `stopAt:`, `isSet:`, `isEmpty`;
- `groupCount`, `groups` (the substrings of the groups 1 to `groupCount`, nil when unset), `namedGroups` (name -> substring or nil).

Substrings are copied from the subject with `copyFrom:to:`, so a Symbol subject answers Strings.

A match in a `PCRE2Utf8` subject has offsets in bytes: `byteInterval` and `byteIntervalAt:` are exact, `interval`, `start`, `stop` and the other intervals count characters (through the `PCRE2Utf8Index` of its search), `string` and `at:` answer decoded Strings and `byteString` the bytes (a copy), and `subject` is the `PCRE2Utf8`. In every other subject one unit is one character, and `byteInterval` equals `interval`.
"
Class {
	#name : 'PCRE2Match',
	#superclass : 'Object',
	#instVars : [
		'subject',
		'regex',
		'offsets',
		'index'
	],
	#category : 'PCRE2-Core',
	#package : 'PCRE2',
	#tag : 'Core'
}

{ #category : 'instance creation' }
PCRE2Match class >> subject: aSubject regex: aRegex offsets: aWordArray [
	^ self new setSubject: aSubject regex: aRegex offsets: aWordArray
]

{ #category : 'instance creation' }
PCRE2Match class >> subject: aSubject regex: aRegex offsets: aWordArray index: aPCRE2Utf8Index [
	"A match in a UTF-8 subject (aSubject, a PCRE2Utf8), whose character intervals aPCRE2Utf8Index counts"

	^ self new
		  setSubject: aSubject regex: aRegex offsets: aWordArray;
		  setIndex: aPCRE2Utf8Index;
		  yourself
]

{ #category : 'accessing' }
PCRE2Match >> at: indexOrName [
	"The substring of the group indexOrName (an Integer, 0 for the whole match, or a name), or nil when it is unset"

	^ (self groupOf: indexOrName) ifNotNil: [ :group | self stringAt: group ]
]

{ #category : 'accessing' }
PCRE2Match >> byteInterval [
	"The interval of the whole match in code units: bytes in a UTF-8 subject, else characters (as interval)"

	^ self byteIntervalAt: 0
]

{ #category : 'accessing' }
PCRE2Match >> byteIntervalAt: indexOrName [
	"The interval of a group in code units (bytes in a UTF-8 subject), or nil when it is unset"

	| group start |
	group := self groupOf: indexOrName.
	start := offsets at: group * 2 + 1.
	start = 16rFFFFFFFF ifTrue: [ ^ nil ].
	^ start + 1 to: (offsets at: group * 2 + 2)
]

{ #category : 'accessing' }
PCRE2Match >> byteString [
	"The units of the whole match: a ByteArray of UTF-8 bytes in a UTF-8 subject, else the substring"

	| start |
	start := offsets at: 1.
	^ self units copyFrom: start + 1 to: (offsets at: 2)
]

{ #category : 'private' }
PCRE2Match >> checkGroup: anInteger [
	(anInteger isInteger and: [ anInteger between: 0 and: self groupCount ]) ifFalse: [ ^ self errorSubscriptBounds: anInteger ].
	^ anInteger
]

{ #category : 'accessing' }
PCRE2Match >> groupCount [
	"The number of groups of the regex"

	^ offsets size // 2 - 1
]

{ #category : 'private' }
PCRE2Match >> groupOf: indexOrName [
	"The group number of indexOrName: the Integer itself, or the first set group of the name (the first one when none is set)"

	| groups |
	indexOrName isInteger ifTrue: [ ^ self checkGroup: indexOrName ].
	indexOrName isString ifFalse: [ ^ PCRE2ArgumentError signal: 'a group is an Integer or a name, not ' , indexOrName printString ].
	groups := regex namedGroups at: indexOrName asString ifAbsent: [ ^ PCRE2ArgumentError signal: 'no group named ' , indexOrName printString ].
	^ groups detect: [ :each | (offsets at: each * 2 + 1) ~= 16rFFFFFFFF ] ifNone: [ groups first ]
]

{ #category : 'accessing' }
PCRE2Match >> groups [
	"The substrings of the groups 1 to groupCount (nil for an unset group)"

	^ (1 to: self groupCount) collect: [ :each | self stringAt: each ]
]

{ #category : 'accessing' }
PCRE2Match >> interval [
	"The interval of the whole match (empty for an empty match: start = stop + 1)"

	^ self intervalAt: 0
]

{ #category : 'accessing' }
PCRE2Match >> intervalAt: indexOrName [
	"The interval of a group, or nil when it is unset"

	| group start |
	group := self groupOf: indexOrName.
	start := offsets at: group * 2 + 1.
	start = 16rFFFFFFFF ifTrue: [ ^ nil ].
	^ index
		  ifNil: [ start + 1 to: (offsets at: group * 2 + 2) ]
		  ifNotNil: [ :utf8 | utf8 intervalFrom: start to: (offsets at: group * 2 + 2) ]
]

{ #category : 'testing' }
PCRE2Match >> isEmpty [
	"Whether the whole match is empty"

	^ (offsets at: 1) = (offsets at: 2)
]

{ #category : 'testing' }
PCRE2Match >> isSet: indexOrName [
	"Whether the group took part in the match"

	^ (offsets at: (self groupOf: indexOrName) * 2 + 1) ~= 16rFFFFFFFF
]

{ #category : 'accessing' }
PCRE2Match >> namedGroups [
	"A Dictionary of each name to its substring (nil when unset)"

	| answer |
	answer := Dictionary new.
	regex namedGroups keysDo: [ :name | answer at: name put: (self at: name) ].
	^ answer
]

{ #category : 'accessing' }
PCRE2Match >> offsets [
	"The 0-based start and end of the whole match and of each group (16rFFFFFFFF when unset)"

	^ offsets
]

{ #category : 'printing' }
PCRE2Match >> printOn: aStream [
	super printOn: aStream.
	aStream
		nextPut: $(;
		print: self string;
		nextPutAll: ' at ';
		print: self start;
		nextPutAll: ' to: ';
		print: self stop;
		nextPut: $)
]

{ #category : 'accessing' }
PCRE2Match >> regex [
	^ regex
]

{ #category : 'initialization' }
PCRE2Match >> setSubject: aSubject regex: aRegex offsets: aWordArray [
	subject := aSubject.
	regex := aRegex.
	offsets := aWordArray
]

{ #category : 'initialization' }
PCRE2Match >> setIndex: aPCRE2Utf8Index [
	index := aPCRE2Utf8Index
]

{ #category : 'accessing' }
PCRE2Match >> start [
	"The index of the first character of the match"

	^ index
		  ifNil: [ (offsets at: 1) + 1 ]
		  ifNotNil: [ :utf8 | (utf8 charactersBefore: (offsets at: 1)) + 1 ]
]

{ #category : 'accessing' }
PCRE2Match >> startAt: indexOrName [
	"The index of the first character of a group, or nil when it is unset"

	^ (self intervalAt: indexOrName) ifNotNil: [ :interval | interval first ]
]

{ #category : 'accessing' }
PCRE2Match >> stop [
	"The index of the last character of the match (start - 1 for an empty match)"

	^ index
		  ifNil: [ offsets at: 2 ]
		  ifNotNil: [ :utf8 | utf8 charactersBefore: (offsets at: 2) ]
]

{ #category : 'accessing' }
PCRE2Match >> stopAt: indexOrName [
	"The index of the last character of a group, or nil when it is unset"

	^ (self intervalAt: indexOrName) ifNotNil: [ :interval | interval last ]
]

{ #category : 'accessing' }
PCRE2Match >> string [
	"The matched substring"

	^ self stringAt: 0
]

{ #category : 'private' }
PCRE2Match >> stringAt: group [
	"The substring of the group number group, or nil when it is unset"

	| start units |
	start := offsets at: group * 2 + 1.
	start = 16rFFFFFFFF ifTrue: [ ^ nil ].
	units := self units copyFrom: start + 1 to: (offsets at: group * 2 + 2).
	^ index
		  ifNil: [ units ]
		  ifNotNil: [ PCRE2Utf8 decode: units ]
]

{ #category : 'accessing' }
PCRE2Match >> utf8Index [
	"The PCRE2Utf8Index of my search in a UTF-8 subject, or nil"

	^ index
]

{ #category : 'accessing' }
PCRE2Match >> subject [
	"The subject searched: the string of a Text, the PCRE2Utf8 of a UTF-8 search, else the subject itself"

	^ subject
]

{ #category : 'private' }
PCRE2Match >> units [
	"What my offsets index: the private read-only bytes of a PCRE2Utf8 subject (for PCRE2 only: never keep them where other code can reach them, never make them writable; the substrings are copies), else my subject"

	^ index
		  ifNil: [ subject ]
		  ifNotNil: [ subject pcre2Units ]
]
