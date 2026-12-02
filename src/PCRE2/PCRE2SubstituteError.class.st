"
I am signalled when a replacement template cannot be expanded: a bad template (-35, -57 to -61), an unknown group (-49), an unset group without `#unsetEmpty` (-55), case forcing that went wrong (-69), a result too large (-70). My `code` is PCRE2's, my `messageText` PCRE2's message, and my `position` the 1-based index in the template where PCRE2 stopped (or nil).
"
Class {
	#name : 'PCRE2SubstituteError',
	#superclass : 'PCRE2Error',
	#instVars : [
		'position'
	],
	#category : 'PCRE2-Errors',
	#package : 'PCRE2',
	#tag : 'Errors'
}

{ #category : 'accessing' }
PCRE2SubstituteError >> position [
	^ position
]

{ #category : 'accessing' }
PCRE2SubstituteError >> position: anIndex [
	position := anIndex
]
