"
I am one callout of a compiled pattern, as `PCRE2Regex>>#callouts` lists them (PCRE2's `pcre2_callout_enumerate`): its `number` (255 automatic, 0 for a string callout), its `string` (nil for a numbered one), its `patternPosition` and the `nextItemLength` of the item after it.
"
Class {
	#name : 'PCRE2CalloutInfo',
	#superclass : 'Object',
	#instVars : [
		'number',
		'string',
		'patternPosition',
		'nextItemLength'
	],
	#category : 'PCRE2-Callouts',
	#package : 'PCRE2-Callouts'
}

{ #category : 'instance creation' }
PCRE2CalloutInfo class >> number: n string: aStringOrNil patternPosition: p nextItemLength: l [

	^ self new setNumber: n string: aStringOrNil patternPosition: p nextItemLength: l
]

{ #category : 'accessing' }
PCRE2CalloutInfo >> nextItemLength [

	^ nextItemLength
]

{ #category : 'accessing' }
PCRE2CalloutInfo >> number [

	^ number
]

{ #category : 'accessing' }
PCRE2CalloutInfo >> patternPosition [

	^ patternPosition
]

{ #category : 'printing' }
PCRE2CalloutInfo >> printOn: aStream [

	super printOn: aStream.
	aStream nextPut: $(.
	string
		ifNil: [ aStream print: number ]
		ifNotNil: [ aStream print: string ].
	aStream
		nextPutAll: ' at ';
		print: patternPosition;
		nextPut: $)
]

{ #category : 'initialization' }
PCRE2CalloutInfo >> setNumber: n string: aStringOrNil patternPosition: p nextItemLength: l [

	number := n.
	string := aStringOrNil.
	patternPosition := p.
	nextItemLength := l
]

{ #category : 'accessing' }
PCRE2CalloutInfo >> string [

	^ string
]
