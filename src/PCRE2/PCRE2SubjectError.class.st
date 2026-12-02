"
I am signalled when an object that PCRE2 cannot match is given as a subject: the subjects are ByteString, ByteSymbol, ByteArray, WideString, WideSymbol and Text. My `subject` is the object.
"
Class {
	#name : 'PCRE2SubjectError',
	#superclass : 'PCRE2Error',
	#instVars : [
		'subject'
	],
	#category : 'PCRE2-Errors',
	#package : 'PCRE2',
	#tag : 'Errors'
}

{ #category : 'signalling' }
PCRE2SubjectError class >> signalFor: anObject [
	^ self new
		  subject: anObject;
		  signal
]

{ #category : 'accessing' }
PCRE2SubjectError >> defaultMessageText [
	^ 'PCRE2 cannot match a ' , subject class name
]

{ #category : 'accessing' }
PCRE2SubjectError >> subject [
	^ subject
]

{ #category : 'accessing' }
PCRE2SubjectError >> subject: anObject [
	subject := anObject
]
