Extension { #name : 'PCRE2Regex' }

{ #category : '*PCRE2-Callouts' }
PCRE2Regex >> callouts [
	"The callouts of my pattern, in pattern order: an Array of PCRE2CalloutInfo"

	| code words count |
	code := self codeFor: self modeOfPattern variant: #search.
	words := WordArray new: 5 * 16.
	[
	count := PCRE2Primitives primCalloutEnumerate: code handle into: words.
	count pcre2Failed ifTrue: [ ^ count signal ].
	count > (words size // 5) ] whileTrue: [ words := WordArray new: 5 * count ].
	^ (0 to: count - 1) collect: [ :k |
		  | stringOffset |
		  stringOffset := words at: 5 * k + 2.
		  PCRE2CalloutInfo
			  number: (words at: 5 * k + 1)
			  string: (stringOffset = 16rFFFFFFFF ifFalse: [ (self pattern copyFrom: stringOffset + 1 to: stringOffset + (words at: 5 * k + 3)) ])
			  patternPosition: (words at: 5 * k + 4)
			  nextItemLength: (words at: 5 * k + 5) ]
]
