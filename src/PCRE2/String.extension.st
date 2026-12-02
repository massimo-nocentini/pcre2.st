Extension { #name : 'String' }

{ #category : '*PCRE2' }
String >> pcre2AllMatches: aPattern [
	"Every PCRE2Match of aPattern (a String, compiled once and cached, or a PCRE2Regex) in me"

	^ (PCRE2 regexFor: aPattern) matchesIn: self
]

{ #category : '*PCRE2' }
String >> pcre2AllRangesOf: aPattern [
	"The Intervals of every match of aPattern in me"

	^ (PCRE2 regexFor: aPattern) matchingRangesIn: self
]

{ #category : '*PCRE2' }
String >> pcre2Matches: aPattern [
	"Whether aPattern matches the whole of me"

	^ (PCRE2 regexFor: aPattern) matches: self
]

{ #category : '*PCRE2' }
String >> pcre2Matches: aPattern do: aBlock [
	"Evaluate aBlock with every PCRE2Match of aPattern in me"

	^ (PCRE2 regexFor: aPattern) matchesIn: self do: aBlock
]

{ #category : '*PCRE2' }
String >> pcre2Regex [
	"A new PCRE2Regex of me as a pattern (PCRE2 compile:)"

	^ PCRE2 compile: self
]

{ #category : '*PCRE2' }
String >> pcre2RegexIgnoringCase [
	"A new caseless PCRE2Regex of me as a pattern"

	^ PCRE2 compile: self options: PCRE2Options caseless
]

{ #category : '*PCRE2' }
String >> pcre2Replace: aPattern with: aString [
	"A copy of me with every match of aPattern replaced by aString, as it is"

	^ (PCRE2 regexFor: aPattern) copy: self replacingMatchesWith: aString
]

{ #category : '*PCRE2' }
String >> pcre2Search: aPattern [
	"The first PCRE2Match of aPattern in me, or nil"

	^ (PCRE2 regexFor: aPattern) firstMatchIn: self
]

{ #category : '*PCRE2' }
String >> pcre2Split: aPattern [
	"The pieces of me between the matches of aPattern"

	^ (PCRE2 regexFor: aPattern) split: self
]

{ #category : '*PCRE2' }
String >> pcre2Substitute: aPattern with: aTemplate [
	"A copy of me with every match of aPattern replaced by PCRE2's expansion of aTemplate ($1, ${name}, $$...)"

	^ (PCRE2 regexFor: aPattern) copy: self substituting: aTemplate
]
