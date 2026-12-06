"
I keep the scans with callouts that run (`PCRE2ScanOperation>>#scanWithCallout:` adds and removes them), so that quitting the image closes those still live, the latest first: a callout block stopped in a debugger or waiting in another process (Phase 2 SPEC 4.4, DC-36). The PCRE2Plugin then ends their library calls and frees what they hold; with a live operation it would refuse its own shutdown. I am registered with the SessionManager; saving the image without quitting closes nothing.
"
Class {
	#name : 'PCRE2Callouts',
	#superclass : 'Object',
	#classVars : [
		'Live',
		'Lock'
	],
	#category : 'PCRE2-Callouts',
	#package : 'PCRE2-Callouts'
}

{ #category : 'registry' }
PCRE2Callouts class >> add: anOperation [
	"anOperation, of a scan with callouts, starts"

	self critical: [ self live addLast: anOperation ]
]

{ #category : 'registry' }
PCRE2Callouts class >> closeAll [
	"Close the operations of the scans with callouts that run, the latest first (their library calls end with abort answers); errors are ignored, so that the image quits"

	(self critical: [ self live asArray ]) reverseDo: [ :each |
		[ each close ]
			on: Error
			do: [ :error | error return: nil ] ]
]

{ #category : 'private' }
PCRE2Callouts class >> critical: aBlock [

	^ (Lock ifNil: [ Lock := Semaphore forMutualExclusion ]) critical: aBlock
]

{ #category : 'class initialization' }
PCRE2Callouts class >> initialize [

	SessionManager default registerUserClassNamed: self name
]

{ #category : 'private' }
PCRE2Callouts class >> live [

	^ Live ifNil: [ Live := OrderedCollection new ]
]

{ #category : 'registry' }
PCRE2Callouts class >> operations [
	"The operations of the scans with callouts that run, the earliest first"

	^ self critical: [ self live asArray ]
]

{ #category : 'registry' }
PCRE2Callouts class >> remove: anOperation [
	"The scan of anOperation ended"

	self critical: [ self live removeAllSuchThat: [ :each | each == anOperation ] ]
]

{ #category : 'system startup' }
PCRE2Callouts class >> shutDown: quitting [
	"Quitting: close the scans with callouts still live"

	quitting ifTrue: [ self closeAll ]
]

{ #category : 'system startup' }
PCRE2Callouts class >> startUp: resuming [
	"Resuming: the operations of the earlier session are gone from the plugin"

	resuming ifTrue: [ self critical: [ Live := nil ] ]
]

{ #category : 'class initialization' }
PCRE2Callouts class >> unload [

	SessionManager default unregisterClassNamed: self name
]
