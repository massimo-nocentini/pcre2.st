Extension { #name : 'PCRE2ScanOperation' }

{ #category : '*PCRE2-Callouts' }
PCRE2ScanOperation >> characterOffset: units [
	"The 0-based character offset of a 0-based offset in my units (the bytes of a UTF-8 subject are counted as characters)"

	^ index
		  ifNil: [ units ]
		  ifNotNil: [ :utf8 | utf8 charactersBefore: units ]
]

{ #category : '*PCRE2-Callouts' }
PCRE2ScanOperation >> scanWithCallout: aBlock [
	"One call of primitiveScan as an operation of the callback kit: each callout of the code evaluates aBlock with a PCRE2Callout, here, and its answer goes back to PCRE2"

	| op |
	op := CallbackKitOperation
		      primitives: PCRE2Primitives
		      registry: (CallbackKitRegistry with: (PCRE2CalloutBlock operation: self block: aBlock)).
	PCRE2Callouts add: op.
	^ [
	  op run: [
		  PCRE2Primitives
			  primScan: code handle
			  subject: units
			  from: next
			  options: nextOptions
			  limits: limits
			  max: max
			  into: buffer
			  op: op ] ] ensure: [ PCRE2Callouts remove: op ]
]
