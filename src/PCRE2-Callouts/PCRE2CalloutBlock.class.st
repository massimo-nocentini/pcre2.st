"
I am the entry of a search's callout block in its operation's registry (`PCRE2ScanOperation>>#scanWithCallout:`): the callback kit evaluates me with the request's values (`valueWithArguments:`), and I make the `PCRE2Callout` of them and answer what PCRE2 gets for the block's answer. (A block of eleven arguments that made an Array of them again cost a block activation and an Array per callout.)
"
Class {
	#name : 'PCRE2CalloutBlock',
	#superclass : 'Object',
	#instVars : [
		'operation',
		'block'
	],
	#category : 'PCRE2-Callouts',
	#package : 'PCRE2-Callouts'
}

{ #category : 'instance creation' }
PCRE2CalloutBlock class >> operation: aScanOperation block: aBlock [

	^ self new setOperation: aScanOperation block: aBlock
]

{ #category : 'initialization' }
PCRE2CalloutBlock >> setOperation: aScanOperation block: aBlock [

	operation := aScanOperation.
	block := aBlock
]

{ #category : 'evaluating' }
PCRE2CalloutBlock >> valueWithArguments: anArray [
	"The request of a callout, {number. string or nil. position. start of the match. capture top. capture last. offsets. mark or nil. pattern position. next item length. flags}: what PCRE2 gets for the block's answer"

	^ PCRE2Callout answerFor: (block value: (PCRE2Callout operation: operation request: anArray))
]
