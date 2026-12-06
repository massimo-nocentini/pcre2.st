Extension { #name : 'PCRE2MatchContext' }

{ #category : '*PCRE2-Callouts' }
PCRE2MatchContext >> callout: aBlockOrNil [
	"Make aBlockOrNil (a block of one argument, a PCRE2Callout) the block PCRE2's callouts ask during the searches with me: it runs in the searching process, between two calls of the plugin, through the VM's callback kit; nil: PCRE2 skips the callouts. Signals CallbackKitUnavailable where the kit has no backend (WebAssembly): a search with callouts could not ask the block"

	aBlockOrNil ifNotNil: [
		(CallbackKit isAvailableFor: PCRE2Primitives) ifFalse: [
			^ CallbackKitUnavailable signal: 'the PCRE2Plugin cannot call back into the image on this VM' ] ].
	callout := aBlockOrNil
]
