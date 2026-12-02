"
I am signalled on a bug, of the plugin or of pcre2.st, never on bad input:

- the codes -56 and -71 to -74, and the status 99, which the plugin answers only when it called PCRE2 wrongly or its own consistency check failed (`PCRE2Plugin bug: ...`);
- a primitive that failed for misuse, other than a stale handle (`pcre2.st bug: ...`); my `code` is then the failure's error code.
"
Class {
	#name : 'PCRE2InternalError',
	#superclass : 'PCRE2Error',
	#category : 'PCRE2-Errors',
	#package : 'PCRE2',
	#tag : 'Errors'
}

{ #category : 'signalling' }
PCRE2InternalError class >> signalFailure: errorCode [
	"Signal that a primitive failed with errorCode: a bug of pcre2.st"

	^ self new
		  code: errorCode;
		  signal: 'pcre2.st bug: a primitive of the PCRE2Plugin failed with ' , errorCode printString
]

{ #category : 'accessing' }
PCRE2InternalError >> defaultMessageText [
	code = 99 ifTrue: [ ^ 'PCRE2Plugin bug: the consistency check of the engine failed (status 99)' ].
	^ 'PCRE2Plugin bug: ' , super defaultMessageText
]
