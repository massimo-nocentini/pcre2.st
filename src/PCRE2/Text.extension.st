Extension { #name : 'Text' }

{ #category : '*PCRE2' }
Text >> pcre2AllMatches: aPattern [
	"Every PCRE2Match of aPattern in my string"

	^ string pcre2AllMatches: aPattern
]

{ #category : '*PCRE2' }
Text >> pcre2AllRangesOf: aPattern [
	"The Intervals of every match of aPattern in my string"

	^ string pcre2AllRangesOf: aPattern
]

{ #category : '*PCRE2' }
Text >> pcre2Matches: aPattern [
	"Whether aPattern matches the whole of my string"

	^ string pcre2Matches: aPattern
]

{ #category : '*PCRE2' }
Text >> pcre2Matches: aPattern do: aBlock [
	"Evaluate aBlock with every PCRE2Match of aPattern in my string"

	^ string pcre2Matches: aPattern do: aBlock
]

{ #category : '*PCRE2' }
Text >> pcre2Regex [
	"A new PCRE2Regex of my string as a pattern"

	^ string pcre2Regex
]

{ #category : '*PCRE2' }
Text >> pcre2RegexIgnoringCase [
	"A new caseless PCRE2Regex of my string as a pattern"

	^ string pcre2RegexIgnoringCase
]

{ #category : '*PCRE2' }
Text >> pcre2Replace: aPattern with: aString [
	"A copy of my string with every match of aPattern replaced by aString, as it is"

	^ string pcre2Replace: aPattern with: aString
]

{ #category : '*PCRE2' }
Text >> pcre2Search: aPattern [
	"The first PCRE2Match of aPattern in my string, or nil"

	^ string pcre2Search: aPattern
]

{ #category : '*PCRE2' }
Text >> pcre2Split: aPattern [
	"The pieces of my string between the matches of aPattern"

	^ string pcre2Split: aPattern
]

{ #category : '*PCRE2' }
Text >> pcre2SubjectMode [
	"The mode PCRE2 matches me in: the one of my string"

	^ string pcre2SubjectMode
]

{ #category : '*PCRE2' }
Text >> pcre2Substitute: aPattern with: aTemplate [
	"A copy of my string with every match of aPattern replaced by PCRE2's expansion of aTemplate"

	^ string pcre2Substitute: aPattern with: aTemplate
]
