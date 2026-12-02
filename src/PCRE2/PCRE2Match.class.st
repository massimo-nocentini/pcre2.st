"
I am one match of a `PCRE2Regex` in a subject: the `offsets` the plugin answered (a WordArray of the 0-based start and end of the whole match and of each group, 16rFFFFFFFF for a group that did not take part), with the subject and the regex. Indices are 1-based character indices and intervals inclusive.

- `string` (the whole match), `at:` a group number (0 the whole match) or a name: the substring, or nil when the group is unset (a name of several groups, with `dupNames`, answers the first that is set);
- `interval` and `intervalAt:`, `start` and `stop`, `startAt:` and `stopAt:`, `isSet:`, `isEmpty`;
- `groupCount`, `groups` (the substrings of the groups 1 to `groupCount`, nil when unset), `namedGroups` (name -> substring or nil).

Substrings are copied from the subject with `copyFrom:to:`, so a Symbol subject answers Strings.
"
Class {
	#name : 'PCRE2Match',
	#superclass : 'Object',
	#instVars : [
		'subject',
		'regex',
		'offsets'
	],
	#category : 'PCRE2-Core',
	#package : 'PCRE2',
	#tag : 'Core'
}

{ #category : 'instance creation' }
PCRE2Match class >> subject: aSubject regex: aRegex offsets: aWordArray [
	^ self new setSubject: aSubject regex: aRegex offsets: aWordArray
]

{ #category : 'accessing' }
PCRE2Match >> at: indexOrName [
	"The substring of the group indexOrName (an Integer, 0 for the whole match, or a name), or nil when it is unset"

	^ (self groupOf: indexOrName) ifNotNil: [ :group | self stringAt: group ]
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
	^ start + 1 to: (offsets at: group * 2 + 2)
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

{ #category : 'accessing' }
PCRE2Match >> start [
	"The index of the first character of the match"

	^ (offsets at: 1) + 1
]

{ #category : 'accessing' }
PCRE2Match >> startAt: indexOrName [
	"The index of the first character of a group, or nil when it is unset"

	^ (self intervalAt: indexOrName) ifNotNil: [ :interval | interval first ]
]

{ #category : 'accessing' }
PCRE2Match >> stop [
	"The index of the last character of the match (start - 1 for an empty match)"

	^ offsets at: 2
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

	| start |
	start := offsets at: group * 2 + 1.
	start = 16rFFFFFFFF ifTrue: [ ^ nil ].
	^ subject copyFrom: start + 1 to: (offsets at: group * 2 + 2)
]

{ #category : 'accessing' }
PCRE2Match >> subject [
	^ subject
]
