"
I am signalled when a pattern must be compiled or matched and the VM has no usable `PCRE2Plugin`: the module is missing, or it speaks another protocol than the one of `PCRE2Primitives`. Nothing has been touched when I am signalled, and there is no fallback to Pharo's own regular expressions.

`PCRE2Options`, `PCRE2MatchContext` and `PCRE2 escape:` need no plugin.
"
Class {
	#name : 'PCRE2Unavailable',
	#superclass : 'PCRE2Error',
	#category : 'PCRE2-Errors',
	#package : 'PCRE2',
	#tag : 'Errors'
}

{ #category : 'signalling' }
PCRE2Unavailable class >> signalProtocol: anInteger expected: expectedInteger [
	"Signal that the plugin answers anInteger as its protocol, not expectedInteger"

	^ self new signal: 'PCRE2Plugin speaks protocol ' , anInteger printString , ', not ' , expectedInteger printString
]

{ #category : 'accessing' }
PCRE2Unavailable >> defaultMessageText [
	^ 'PCRE2Plugin not available'
]
