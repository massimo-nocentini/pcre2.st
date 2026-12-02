Extension { #name : 'Text' }

{ #category : '*PCRE2' }
Text >> pcre2SubjectMode [
	"The mode PCRE2 matches me in: the one of my string"

	^ string pcre2SubjectMode
]
