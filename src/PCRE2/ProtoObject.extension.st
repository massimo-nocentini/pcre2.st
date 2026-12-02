Extension { #name : 'ProtoObject' }

{ #category : '*PCRE2' }
ProtoObject >> pcre2Failed [
	"Whether I am the answer of a failed primitive of the PCRE2Plugin: no"

	^ false
]

{ #category : '*PCRE2' }
ProtoObject >> pcre2SubjectMode [
	"The mode PCRE2 matches me in: I am not a subject"

	^ PCRE2SubjectError signalFor: self
]
