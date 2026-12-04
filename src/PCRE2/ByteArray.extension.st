Extension { #name : 'ByteArray' }

{ #category : '*PCRE2' }
ByteArray >> pcre2SubjectMode [
	"The mode PCRE2 matches me in: 0 (raw bytes: PCRE2's 8-bit library)"

	^ 0
]

{ #category : '*PCRE2' }
ByteArray >> pcre2Utf8 [
	"Me as a UTF-8 subject (PCRE2Utf8), which keeps a private read-only copy of my bytes"

	^ PCRE2Utf8 on: self
]
