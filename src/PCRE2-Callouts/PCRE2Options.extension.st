Extension { #name : 'PCRE2Options' }

{ #category : '*PCRE2-Callouts' }
PCRE2Options >> autoCallout: aBoolean [
	"PCRE2's AUTO_CALLOUT: a callout (number 255) before every item of the pattern, which a match context with a callout block answers"

	aBoolean
		ifTrue: [ self setCompile: 16r4 ]
		ifFalse: [ compileBits := compileBits bitClear: 16r4 ]
]
