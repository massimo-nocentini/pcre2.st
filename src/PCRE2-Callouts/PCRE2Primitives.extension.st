Extension { #name : 'PCRE2Primitives' }

{ #category : '*PCRE2-Callouts' }
PCRE2Primitives class >> callbackFailed: errorCode operation: anOperation [
	"A failure of a primitive sent with anOperation: before the operation started (id 0) the scan's own failures answer a PCRE2Failure as without callouts (a stale code is compiled again); the callback kit's signal its error, the operation closed first"

	(anOperation id = 0 and: [ (#( #'unsupported operation' #'resource limit exceeded' #'callback error' ) includes: errorCode) not ])
		ifTrue: [
			anOperation close.
			^ PCRE2Failure on: errorCode ].
	^ anOperation failed: errorCode
]

{ #category : '*PCRE2-Callouts' }
PCRE2Primitives class >> primCallbackClose: anOperation [
	"The callback kit's: abort the live scan anOperation (its callouts are answered with aborts until PCRE2 returns) and free it: its answer, or nil when it is not live"

	<primitive: 'primitiveCallbackClose' module: 'PCRE2Plugin' error: ec>
	(ec isNil or: [ ec == #'not found' ]) ifTrue: [ ^ nil ].
	^ CallbackKitError signal: 'primitiveCallbackClose of the PCRE2Plugin failed: ' , ec printString
]

{ #category : '*PCRE2-Callouts' }
PCRE2Primitives class >> primCallbackInfo [
	"The callback kit's: {backend. live operations. 64. callbacks answered. operations aborted. {{'PCRE2 scan' stack bytes}}. layout version. switch}, or nil without a plugin that has the kit"

	<primitive: 'primitiveCallbackInfo' module: 'PCRE2Plugin' error: ec>
	^ nil
]

{ #category : '*PCRE2-Callouts' }
PCRE2Primitives class >> primCallbackResume: anOperation answer: anObject [
	"The callback kit's lighter resume: anObject answers the pending callout of the scan anOperation; answers anOperation at the next callout, else what primScan:...op: answers at its end"

	<primitive: 'primitiveCallbackResume' module: 'PCRE2Plugin' error: ec>
	(anOperation isKindOf: CallbackKitOperation) ifFalse: [
		^ CallbackKitError signal: 'not a CallbackKitOperation: ' , anOperation printString ].
	^ self callbackFailed: ec operation: anOperation
]

{ #category : '*PCRE2-Callouts' }
PCRE2Primitives class >> primCalloutEnumerate: handle into: words [
	"The callouts of a code, 5 words each in words (a WordArray): number, string offset (16rFFFFFFFF: numbered), string length, pattern position, next item length; answer their count (more than words holds: call again with a larger one), or a PCRE2Failure"

	<primitive: 'primitiveCalloutEnumerate' module: 'PCRE2Plugin' error: ec>
	^ PCRE2Failure on: ec
]

{ #category : '*PCRE2-Callouts' }
PCRE2Primitives class >> primScan: handle subject: subject from: start options: matchOptions limits: limitsWords max: maxMatches into: buffer op: anOperation [
	"primScan:subject:from:options:limits:max:into: whose callouts ask the image (the plugin's primitiveScanCallouts; primitiveScan, the eager scan, skips them): while a callout waits for its answer it answers anOperation, which CallbackKitOperation>>#run: answers"

	<primitive: 'primitiveScanCallouts' module: 'PCRE2Plugin' error: ec>
	^ self callbackFailed: ec operation: anOperation
]
