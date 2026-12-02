Extension { #name : 'ByteSymbol' }

{ #category : '*PCRE2' }
ByteSymbol >> pcre2SubjectMode [
	"The mode PCRE2 matches me in: 0 (a ByteSymbol: Latin-1, PCRE2's 8-bit library)"

	^ 0
]
