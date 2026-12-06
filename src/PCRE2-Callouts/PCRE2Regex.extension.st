Extension { #name : 'PCRE2Regex' }

{ #category : '*PCRE2-Callouts' }
PCRE2Regex >> calloutCode [
	"The code whose callouts callouts lists: the search code of my pattern's mode (mode 2 when mode 0 cannot hold the pattern)"

	| code |
	code := self codeFor: self modeOfPattern variant: #search.
	^ code == #impossible
		  ifTrue: [ self codeFor: 2 variant: #search ]
		  ifFalse: [ code ]
]

{ #category : '*PCRE2-Callouts' }
PCRE2Regex >> calloutCountInto: words [
	"primCalloutEnumerate:into: on my calloutCode: the count of my callouts, words filled when it holds them all. A code the plugin freed (primFreeAll, a restart of the image) is compiled again once, as a search does"

	| code count |
	code := self calloutCode.
	count := PCRE2Primitives primCalloutEnumerate: code handle into: words.
	(count pcre2Failed and: [ count isNotFound ]) ifTrue: [
		self invalidate: code.
		code := self calloutCode.
		count := PCRE2Primitives primCalloutEnumerate: code handle into: words ].
	count pcre2Failed ifTrue: [ ^ count signal ].
	^ count
]

{ #category : '*PCRE2-Callouts' }
PCRE2Regex >> calloutStringAt: offset length: length mode: mode [
	"The text of a string callout as PCRE2Callout>>#string answers it: length units, unescaped, from the 0-based offset of my pattern's units (the string starts after its opening delimiter; a doubled closing delimiter stands for one), decoded as the code reads them (UTF-8 in mode 1, Latin-1 bytes for a ByteArray in mode 0)"

	| units closing out index |
	units := PCRE2Primitives units: pattern.
	closing := (units at: offset) asInteger.
	closing = 123 ifTrue: [ closing := 125 ]. "{ ... }"
	out := WriteStream on: (units species new: length).
	index := offset + 1.
	[ out position < length and: [ index <= units size ] ] whileTrue: [
		out nextPut: (units at: index).
		index := (units at: index) asInteger = closing
			         ifTrue: [ index + 2 ]
			         ifFalse: [ index + 1 ] ].
	out := out contents.
	out class == ByteArray ifFalse: [ ^ out ].
	^ mode = 1
		  ifTrue: [ out utf8Decoded ]
		  ifFalse: [ out asString ]
]

{ #category : '*PCRE2-Callouts' }
PCRE2Regex >> callouts [
	"The callouts of my pattern, in pattern order: an Array of PCRE2CalloutInfo"

	| words count mode |
	words := WordArray new: 5 * 16.
	[
	count := self calloutCountInto: words.
	count > (words size // 5) ] whileTrue: [ words := WordArray new: 5 * count ].
	mode := self calloutCode mode.
	^ (0 to: count - 1) collect: [ :k |
		  | stringOffset |
		  stringOffset := words at: 5 * k + 2.
		  PCRE2CalloutInfo
			  number: (words at: 5 * k + 1)
			  string: (stringOffset = 16rFFFFFFFF ifFalse: [ self calloutStringAt: stringOffset length: (words at: 5 * k + 3) mode: mode ])
			  patternPosition: (words at: 5 * k + 4)
			  nextItemLength: (words at: 5 * k + 5) ]
]
