"
I test the packages themselves: the class comments (Markdown, lists rather than tables), the names, the extension methods (each begins with `pcre2`: nothing of Pharo is replaced), undeclared variables, the style of the tests of nil, and that Pharo's own regular expressions are not used (only the differential test and the benchmark may read them). I need no plugin.
"
Class {
	#name : 'PCRE2PackageTest',
	#superclass : 'PCRE2TestCase',
	#category : 'PCRE2-Tests-Tests',
	#package : 'PCRE2-Tests',
	#tag : 'Tests'
}

{ #category : 'building suites' }
PCRE2PackageTest class >> engines [
	^ #( #any )
]

{ #category : 'helpers' }
PCRE2PackageTest >> methods [
	^ self packages flatCollect: [ :each | each methods ]
]

{ #category : 'helpers' }
PCRE2PackageTest >> ownClasses [
	^ self packages flatCollect: [ :each | each definedClasses ]
]

{ #category : 'helpers' }
PCRE2PackageTest >> packages [
	^ #( 'PCRE2' 'PCRE2-Tests' 'PCRE2-Benchmarks' ) select: [ :each | self packageOrganizer hasPackage: each ] thenCollect: [ :each |
		  self packageOrganizer packageNamed: each ]
]

{ #category : 'helpers' }
PCRE2PackageTest >> rxSelectors [
	"The messages of Pharo's own regular expressions"

	^ #( #matchesRegex: #matchesRegexIgnoringCase: #prefixMatchesRegex: #prefixMatchesRegexIgnoringCase: #asRegex
	     #asRegexIgnoringCase #allRangesOfRegexMatches: #allRegexMatches: #copyWithRegex:matchesReplacedWith:
	     #copyWithRegex:matchesTranslatedUsing: #regex:matchesCollect: #regex:matchesDo: #occurrencesOfRegex: )
]

{ #category : 'tests' }
PCRE2PackageTest >> testClassComments [
	"Every class has a comment, in Markdown without HTML, footnotes or tabs at the start, whose code spans are closed"

	self ownClasses do: [ :class |
		| comment |
		comment := class comment.
		self assert: (class hasComment and: [ comment isNotEmpty ]) description: class name , ' has no comment'.
		self deny: (comment beginsWith: 'Please comment') description: class name.
		self assert: comment first isSeparator not description: class name.
		self assert: (comment occurrencesOf: $`) even description: class name , ': a code span is not closed'.
		#( '[^' '<br' '<b>' '<p>' '<code' ) do: [ :each |
			self deny: (comment includesSubstring: each) description: class name , ': ' , each ] ]
]

{ #category : 'tests' }
PCRE2PackageTest >> testClassNames [
	self ownClasses do: [ :class |
		self assert: ((class name beginsWith: 'PCRE2') or: [ class name beginsWith: 'ManifestPCRE2' ]) description: class name ]
]

{ #category : 'tests' }
PCRE2PackageTest >> testCommentsHaveNoTables [
	"Lists, not tables: the Comment tab of Pharo draws tables badly"

	self ownClasses do: [ :class |
		class comment lines do: [ :line | self deny: (line trimLeft beginsWith: '|') description: class name , ': ' , line ] ]
]

{ #category : 'tests' }
PCRE2PackageTest >> testExtensionsAreOurs [
	"Nothing of Pharo is overridden: an extension method begins with pcre2"

	| own |
	own := self ownClasses asIdentitySet.
	(self packages flatCollect: [ :each | each extensionMethods ]) do: [ :method |
		((own includes: method methodClass instanceSide) or: [ method selector beginsWith: 'pcre2' ]) ifFalse: [
			self fail: method printString ] ]
]

{ #category : 'tests' }
PCRE2PackageTest >> testNilStyle [
	"nil is tested with ifNil: and ifNotNil:, never compared, and isNil and notNil do not choose a branch"

	self methods do: [ :method |
		method ast allChildren do: [ :node |
			(node class name endsWith: 'MessageNode') ifTrue: [
				(#( #ifTrue: #ifFalse: #ifTrue:ifFalse: #ifFalse:ifTrue: ) includes: node selector) ifTrue: [
					| receiver |
					receiver := node receiver.
					((receiver class name endsWith: 'MessageNode') and: [
						 (#( #isNil #notNil #isNotNil ) includes: receiver selector) or: [
							 (#( #== #= #~~ #~= ) includes: receiver selector) and: [ receiver arguments first sourceCode = 'nil' ] ] ])
						ifTrue: [ self fail: method printString , ': ' , node sourceCode ] ] ] ] ]
]

{ #category : 'tests' }
PCRE2PackageTest >> testNoRx [
	"No method names a class of Pharo's regular expressions or sends one of their String messages: there is no fallback to Rx (the differential test and the benchmark may read it)"

	self methods do: [ :method |
		(#( #PCRE2RxDifferentialTest #PCRE2Benchmark ) includes: method methodClass instanceSide name) ifFalse: [
			self
				deny: (method literals anySatisfy: [ :each | (each isKindOf: Association) and: [ each key asString beginsWith: 'Rx' ] ])
				description: [ method printString ].
			(method messages intersection: self rxSelectors) ifNotEmpty: [ :sent |
				self fail: method printString , ' sends ' , sent printString ] ] ]
]

{ #category : 'tests' }
PCRE2PackageTest >> testNoUndeclared [
	self methods do: [ :method | self deny: method usesUndeclareds description: [ method printString ] ]
]
