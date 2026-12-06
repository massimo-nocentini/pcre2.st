"
I am one search of a `PCRE2Regex` in one subject: `primitiveScan` called as many times as it takes, each call into my own buffer (never shared with another operation, process or nested call), resumed from the next start, options and window size the plugin answered.

`collect:do:` turns the records of each call into objects (`PCRE2Match`es or Intervals) before it evaluates the block with any of them, so a block may search with the same regex, or the same pattern, without disturbing me.

`pull`, `pullAfter:` and `perCall:` are the same loop taken one call at a time, for a `PCRE2MatchCursor`: `pull` makes one call (the first one prepares me), `pullAfter:` does what `collect:do:` does between two calls, and `perCall:` sets how many matches the next call may find (the cursor's growing batches), in a new buffer.

Between calls:

- `FULL` (my buffer is full: up to 4096 matches a call, `(subject size + 1) min: 4096`) and `INCOMPLETE` (a time slice is over) continue from where the plugin stopped; after `INCOMPLETE` other processes may run (`Processor yield`), and the `timeout` of the match context is checked against the time `spent` in the plugin: the sum of the microseconds that the plugin measured for each call on its monotonic clock (a scan's header [7], a substitution's state [11]), never the time of the blocks or of other processes between the calls;
- before each call the width of the subject is looked at again: a ByteString that a block made a WideString (Pharo promotes it in place) goes on in mode 2 from the same place;
- on the second call the subject is prepared once: a ByteString matched by a 32-bit code (the plugin widened it for the first call) goes on as a WideString, and in mode 3 the subject goes on as a private read-only copy (always: the owner of a read-only WideString can make it writable again; the copy costs about 15 ns a character, so a find-all of `\w+` over a read-only WideString with `utf32: true` takes about 40% longer than without it);
- a UTF call tells the plugin that the subject was validated (so that it skips PCRE2's check) only when the call before it checked the same private read-only units, which no object outside PCRE2 references: the bytes of a `PCRE2Utf8` (private from its creation: from the second call on), or mode 3's copy (from the call after the one that checked it, the third);
- `#'not found'` (the plugin freed the code: `PCRE2Primitives primFreeAll`, or another process released the regex) compiles the pattern again and resumes from the same place: no match is delivered twice;
- in mode 3, a subject with values that are not code points (-27, -28) is matched in mode 2 instead;
- a negative code signals its `PCRE2Error`, after the matches found before it were delivered; the position of a `PCRE2SubstituteError` is a character index in the template, also for a String template that mode 1 encoded to UTF-8.

`substitute:options:` is the same loop over `primitiveSubstitute`: the plugin expands PCRE2's replacement for each match into my destination (a ByteString, a ByteArray, or a WideString for a 32-bit code), which grows when the plugin answers `OVERFLOW`, and the state words carry the operation from one call to the next. A replacement that a ByteString subject's 8-bit code cannot hold (a WideString with a character above 255) selects the 32-bit code, so the subject is widened like a wide pattern's; the answer is a ByteString again when it fits. In a UTF-8 subject the replacement is encoded to UTF-8 and the answer is a ByteArray.

In a `PCRE2Utf8` subject the start is a character index, which I turn into a byte offset (`primUtf8Skip:from:count:`), and my `PCRE2Utf8Index` turns the byte offsets of the matches back into characters.
"
Class {
	#name : 'PCRE2ScanOperation',
	#superclass : 'Object',
	#instVars : [
		'regex',
		'subject',
		'units',
		'variant',
		'mode',
		'code',
		'max',
		'limit',
		'next',
		'nextOptions',
		'window',
		'limits',
		'buffer',
		'calls',
		'context',
		'spent',
		'index',
		'state',
		'dest',
		'replacement',
		'substituteOptions',
		'templateEncoded',
		'ownUnits',
		'checkedUnits'
	],
	#category : 'PCRE2-Backends',
	#package : 'PCRE2',
	#tag : 'Backends'
}

{ #category : 'instance creation' }
PCRE2ScanOperation class >> regex: aRegex subject: aSubject variant: aSymbol start: anIndex max: anInteger [
	"A search of aRegex in aSubject from the character index anIndex; anInteger matches at most (nil: all, up to 4096 a call)"

	^ self new
		  setRegex: aRegex
		  subject: aSubject
		  variant: aSymbol
		  start: anIndex
		  max: anInteger
]

{ #category : 'private' }
PCRE2ScanOperation >> byteOffsetOf: characters [
	"The byte offset of the UTF-8 subject after its first characters"

	| offset |
	characters = 0 ifTrue: [ ^ 0 ].
	offset := PCRE2Primitives primUtf8Skip: units from: 0 count: characters.
	offset pcre2Failed ifTrue: [ ^ offset signal ].
	(offset = units size and: [ (PCRE2Primitives primUtf8Count: units from: 0 to: units size) < characters ]) ifTrue: [
		^ PCRE2ArgumentError signal: 'the index ' , (characters + 1) printString , ' is outside the UTF-8 subject' ].
	^ offset
]

{ #category : 'private' }
PCRE2ScanOperation >> callSubstitute [
	"One call of primitiveSubstitute: its answer, after a stale handle is compiled again once"

	| answer |
	self checkWidth.
	2 timesRepeat: [
		code isLive ifFalse: [ self takeCode ].
		answer := PCRE2Primitives
			          primSubstitute: code handle
			          subject: units
			          replacement: replacement
			          options: substituteOptions
			          limits: limits
			          into: dest
			          state: state.
		answer pcre2Failed ifFalse: [
			"state [11]: the elapsed microseconds the plugin measured on its monotonic clock, as a scan's header [7]"
			spent := spent + (state at: 12).
			self checked.
			^ answer ].
		answer isNotFound ifFalse: [ ^ answer signal ].
		regex invalidate: code ].
	^ answer signal
]

{ #category : 'private' }
PCRE2ScanOperation >> checked [
	"After a call that answered: the plugin checked the UTF of units, which the next call may skip when they are private bytes that no other object can change"

	ownUnits == true ifTrue: [ checkedUnits := units ]
]

{ #category : 'private' }
PCRE2ScanOperation >> checkWidth [
	"A ByteString subject that a block made a WideString between two calls (Pharo's at:put: of a wide character becomes it in place): an 8-bit code cannot read it, so the operation goes on in mode 2 from the same place, the character offsets being the same; a substitution's destination is widened too"

	(code width = 8 and: [ units isString and: [ units isWideString ] ]) ifFalse: [ ^ self ].
	mode := 2.
	self takeCode.
	dest ifNotNil: [ dest := self widen: dest ]
]

{ #category : 'private' }
PCRE2ScanOperation >> checkTimeout [
	"Signal PCRE2MatchTimeout when the operation has spent longer than the timeout of its match context in the plugin (the blocks and the other processes that ran between the calls do not count)"

	context timeout ifNotNil: [ :timeout |
		| elapsed |
		elapsed := self spent.
		elapsed > timeout ifTrue: [ ^ PCRE2MatchTimeout signalElapsed: elapsed ] ]
]

{ #category : 'private' }
PCRE2ScanOperation >> growDestination [
	"OVERFLOW: a destination twice as large, or as large as the plugin needs, with what is written"

	| bigger |
	bigger := dest class new: ((dest size * 2) max: (state at: 4) + (state at: 6)).
	bigger replaceFrom: 1 to: (state at: 4) with: dest startingAt: 1.
	dest := bigger
]

{ #category : 'private' }
PCRE2ScanOperation >> newDestination [
	"An empty destination for the code's width: a WideString for a 32-bit code, else the kind of the subject's bytes"

	| size |
	size := units size + replacement size + 64.
	code width = 32 ifTrue: [ ^ WideString new: size ].
	^ units class == ByteArray
		  ifTrue: [ ByteArray new: size ]
		  ifFalse: [ ByteString new: size ]
]

{ #category : 'private' }
PCRE2ScanOperation >> nextCall: answer [
	"Between two calls: prepare the subject once, tell the plugin a UTF subject is validated, check the timeout, and let other processes run after a time slice"

	calls = 1 ifTrue: [ self prepareSecondCall ].
	code isUtf ifTrue: [ self validated: units == checkedUnits ].
	self checkTimeout.
	answer = 2 ifTrue: [ Processor yield ]
]

{ #category : 'private' }
PCRE2ScanOperation >> prepareReplacement: aTemplate [
	"The replacement the plugin reads: UTF-8 bytes in mode 1, a ByteString for an 8-bit code when it fits, else the 32-bit code is taken (but a raw ByteArray subject stays bytes: a template with a character above 255 signals PCRE2ArgumentError)"

	| source |
	source := (aTemplate isKindOf: Text)
		          ifTrue: [ aTemplate string ]
		          ifFalse: [ aTemplate ].
	(source isString or: [ source class == ByteArray ]) ifFalse: [
		^ PCRE2ArgumentError signal: 'a replacement is a String or a ByteArray, not ' , aTemplate printString ].
	templateEncoded := mode = 1 and: [ source isString ].
	mode = 1 ifTrue: [
		^ replacement := templateEncoded
			                 ifTrue: [ source utf8Encoded ]
			                 ifFalse: [ source ] ].
	(code width = 8 and: [ source isString and: [ source isWideString ] ]) ifTrue: [
		source isOctetString
			ifTrue: [ source := source asByteString ]
			ifFalse: [
				units class == ByteArray ifTrue: [
					^ PCRE2ArgumentError signal: 'the replacement of a ByteArray subject is bytes: a String of characters up to 255 or a ByteArray, not ' , aTemplate printString ].
				mode := 2.
				self takeCode ] ].
	replacement := (source class == ByteString or: [ source class == WideString ])
		               ifTrue: [ source ]
		               ifFalse: [ PCRE2Primitives units: source ]
]

{ #category : 'pulling' }
PCRE2ScanOperation >> perCall: anInteger [
	"For a PCRE2MatchCursor: at most anInteger matches a call (up to 4096) from the next call on, in a new buffer once my code is known (the cursor's batches grow; collect:do: never sends this)"

	limit := anInteger.
	code ifNil: [ ^ self ].
	max := anInteger min: 4096.
	buffer := WordArray new: 12 + (max * 2 * code pairs)
]

{ #category : 'pulling' }
PCRE2ScanOperation >> pull [
	"For a PCRE2MatchCursor: the next call of primitiveScan, the first one after preparing the operation; after a fall back of mode 3 the call again in mode 2, as collect:do: does.  Answer the plugin's answer: 0 END, 1 FULL, 2 INCOMPLETE, or a negative code of PCRE2 (signal: it) that comes after the records of the call.  Before the pull that follows an answer 1 or 2, send pullAfter: with it"

	| answer |
	calls ifNil: [ self prepare ].
	[
	answer := self call.
	calls := calls + 1.
	answer < 0 and: [ self fallsBack: answer ] ] whileTrue.
	^ answer
]

{ #category : 'pulling' }
PCRE2ScanOperation >> pullAfter: answer [
	"For a PCRE2MatchCursor, before the pull that follows one that answered FULL (1) or INCOMPLETE (2): resume where the plugin stopped, check the timeout, and let other processes run after INCOMPLETE, as collect:do: does between two calls"

	self continueAfter: answer
]

{ #category : 'private' }
PCRE2ScanOperation >> rangeFor: offsets [
	"The character interval of the whole match of one record"

	^ index
		  ifNil: [ (offsets at: 1) + 1 to: (offsets at: 2) ]
		  ifNotNil: [ :utf8 | utf8 intervalFrom: (offsets at: 1) to: (offsets at: 2) ]
]

{ #category : 'private' }
PCRE2ScanOperation >> startSubstitution [
	"The state words of a substitution from the start, and an empty destination"

	state := WordArray new: 12.
	state
		at: 1 put: next;
		at: 3 put: next.
	dest := self newDestination
]

{ #category : 'private' }
PCRE2ScanOperation >> signalSubstitution: answer [
	"Signal the error of PCRE2's code answer to a substitution: the position of a replacement error is a character index in the template (the plugin's offset is in the UTF-8 bytes of a String template in mode 1)"

	| error offset |
	error := PCRE2Error code: answer.
	(error isKindOf: PCRE2SubstituteError) ifTrue: [
		offset := state at: 7.
		templateEncoded == true ifTrue: [
			offset := PCRE2Primitives primUtf8Count: replacement from: 0 to: (offset min: replacement size).
			offset pcre2Failed ifTrue: [ ^ offset signal ] ].
		error position: offset + 1 ].
	^ error signal
]

{ #category : 'running' }
PCRE2ScanOperation >> substitute: aTemplate options: optionBits [
	"Replace the matches with PCRE2's expansion of aTemplate, as optionBits say (the SUBSTITUTE_* bits of primitiveSubstitute, GLOBAL for every match).  Answer the new String (a ByteArray for a ByteArray subject: UTF-8 for a UTF-8 one; a raw ByteArray subject takes a template of bytes only)"

	| answer |
	self prepare.
	self prepareReplacement: aTemplate.
	substituteOptions := optionBits.
	self startSubstitution.
	[
	answer := self callSubstitute.
	calls := calls + 1.
	answer = 0 ifTrue: [ ^ self substitution ].
	answer < 0
		ifTrue: [
			(self fallsBack: answer)
				ifTrue: [ self startSubstitution ]
				ifFalse: [ ^ self signalSubstitution: answer ] ]
		ifFalse: [
			answer = 1 ifTrue: [ self growDestination ].
			self nextCall: answer ] ] repeat
]

{ #category : 'private' }
PCRE2ScanOperation >> substitution [
	"The answer of a substitution: what the plugin wrote, a ByteString again when a ByteString was widened and the answer fits"

	| answer |
	answer := (state at: 4) = dest size
		          ifTrue: [ dest ]
		          ifFalse: [ dest copyFrom: 1 to: (state at: 4) ].
	(code width = 32 and: [ (regex subjectUnits: subject) isString and: [ (regex subjectUnits: subject) isWideString not ] ])
		ifTrue: [ answer isOctetString ifTrue: [ ^ answer asByteString ] ].
	^ answer
]

{ #category : 'accessing' }
PCRE2ScanOperation >> spent [
	"The Duration the operation has spent in the plugin so far: the sum of its calls (microseconds)"

	^ Duration seconds: spent // 1000000 nanoSeconds: spent \\ 1000000 * 1000
]

{ #category : 'accessing' }
PCRE2ScanOperation >> state [
	"The state words of a substitution"

	^ state
]

{ #category : 'private' }
PCRE2ScanOperation >> call [
	"One call of primitiveScan: its answer, after a stale handle is compiled again once"

	| answer |
	self checkWidth.
	2 timesRepeat: [
		code isLive ifFalse: [ self takeCode ].
		buffer
			at: 7 put: window;
			at: 9 put: 0.
		answer := context callout
			          ifNil: [
				          PCRE2Primitives
					          primScan: code handle
					          subject: units
					          from: next
					          options: nextOptions
					          limits: limits
					          max: max
					          into: buffer ]
			          ifNotNil: [ :block | self scanWithCallout: block ].
		answer pcre2Failed ifFalse: [
			spent := spent + (buffer at: 8).
			self checked.
			^ answer ].
		answer isNotFound ifFalse: [ ^ answer signal ].
		regex invalidate: code ].
	^ answer signal
]

{ #category : 'accessing' }
PCRE2ScanOperation >> calls [
	"The calls of primitiveScan made so far"

	^ calls
]

{ #category : 'running' }
PCRE2ScanOperation >> collect: convertBlock do: aBlock [
	"Evaluate aBlock with convertBlock of the offsets (a WordArray of the start and end of each group, 0-based, 16rFFFFFFFF when unset) of each match, in order; the objects of a call are all made before aBlock sees one of them"

	| delivered answer objects |
	delivered := 0.
	self prepare.
	[
	answer := self call.
	calls := calls + 1.
	objects := self records collect: convertBlock.
	(answer < 0 and: [ self fallsBack: answer ]) ifFalse: [
		objects do: [ :each |
			(limit notNil and: [ delivered >= limit ]) ifFalse: [
				delivered := delivered + 1.
				aBlock value: each ] ].
		answer < 0 ifTrue: [ ^ self signal: answer ].
		answer = 0 ifTrue: [ ^ self ].
		(limit notNil and: [ delivered >= limit ]) ifTrue: [ ^ self ].
		self continueAfter: answer ] ] repeat
]

{ #category : 'private' }
PCRE2ScanOperation >> continueAfter: answer [
	"FULL or INCOMPLETE: resume where the plugin stopped"

	next := buffer at: 2.
	nextOptions := buffer at: 3.
	window := buffer at: 7.
	self nextCall: answer
]

{ #category : 'private' }
PCRE2ScanOperation >> fallsBack: answer [
	"In mode 3, a subject with values that are not code points goes on in mode 2: whether it did"

	((answer = -27 or: [ answer = -28 ]) and: [ mode = 3 ]) ifFalse: [ ^ false ].
	mode := 2.
	units := PCRE2Primitives units: (regex subjectUnits: subject).
	ownUnits := false.
	checkedUnits := nil.
	self takeCode.
	self validated: false.
	^ true
]

{ #category : 'converting' }
PCRE2ScanOperation >> matchFor: offsets [
	"A PCRE2Match of the offsets of one record"

	^ index
		  ifNil: [ PCRE2Match subject: (regex subjectUnits: subject) regex: regex offsets: offsets ]
		  ifNotNil: [ :utf8 |
			  PCRE2Match
				  subject: subject
				  regex: regex
				  offsets: offsets
				  index: utf8 ]
]

{ #category : 'accessing' }
PCRE2ScanOperation >> mode [
	^ mode
]

{ #category : 'private' }
PCRE2ScanOperation >> prepare [
	"The mode, code, buffer and limits of the first call"

	PCRE2Primitives ensureAvailable.
	mode := regex modeOf: subject.
	units := regex subjectUnits: subject.
	"what the plugin reads must be of a class it takes (PCRE2Primitives class>>units: copies a subclass of ByteString, WideString or ByteArray); the common classes without a send"
	(units class == ByteString or: [ units class == WideString or: [ units class == ByteArray ] ]) ifFalse: [
		units := PCRE2Primitives units: units ].
	mode = 1
		ifTrue: [
			index := PCRE2Utf8Index on: units.
			next := self byteOffsetOf: next ]
		ifFalse: [
			(next between: 0 and: units size) ifFalse: [
				^ PCRE2ArgumentError signal: 'the index ' , (next + 1) printString , ' is outside the subject (1 to ' , (units size + 1) printString , ')' ] ].
	context := regex matchContext ifNil: [ PCRE2 defaultMatchContext ].
	limits := context limitsWords.
	ownUnits := mode = 1.
	self takeCode.
	spent := 0.
	calls := 0
]

{ #category : 'private' }
PCRE2ScanOperation >> prepareSecondCall [
	"Once, before the second call: a ByteString matched by a 32-bit code goes on as a WideString (the plugin widened it for the first call only); in mode 3 the subject goes on as a private read-only copy, so that the plugin may skip its UTF check from the call after the next one (the next one checks the copy)"

	(code width = 32 and: [ (units isString and: [ units isWideString ]) not ]) ifTrue: [ units := self widen: units ].
	mode = 3 ifTrue: [
		units := units copy.
		units beReadOnlyObject.
		ownUnits := true ]
]

{ #category : 'private' }
PCRE2ScanOperation >> records [
	"The offsets of each match of the last call"

	| pairs count |
	count := buffer at: 1.
	pairs := buffer at: 4.
	^ (0 to: count - 1) collect: [ :i | buffer copyFrom: 13 + (i * 2 * pairs) to: 12 + ((i + 1) * 2 * pairs) ]
]

{ #category : 'initialization' }
PCRE2ScanOperation >> setRegex: aRegex subject: aSubject variant: aSymbol start: anIndex max: anInteger [
	regex := aRegex.
	subject := aSubject.
	variant := aSymbol.
	limit := anInteger.
	(anIndex isInteger and: [ anIndex >= 1 ]) ifFalse: [ ^ PCRE2ArgumentError signal: 'not an index: ' , anIndex printString ].
	next := anIndex - 1.
	nextOptions := 0.
	window := 0
]

{ #category : 'private' }
PCRE2ScanOperation >> signal: answer [
	"Signal the error of PCRE2's code answer"

	| error |
	error := PCRE2Error code: answer.
	(error isKindOf: PCRE2UtfError) ifTrue: [ error position: (buffer at: 6) + 1 ].
	^ error signal
]

{ #category : 'private' }
PCRE2ScanOperation >> takeCode [
	"The code of my mode and variant (the 32-bit one when mode 0 cannot hold the pattern), and a buffer for its records"

	| pairs |
	code := regex codeFor: mode variant: variant.
	code == #impossible ifTrue: [
		mode := 2.
		code := regex codeFor: 2 variant: variant ].
	max := limit
		       ifNil: [ units size + 1 min: 4096 ]
		       ifNotNil: [ limit min: 4096 ].
	pairs := code pairs.
	(buffer notNil and: [ buffer size >= (12 + (max * 2 * pairs)) ]) ifFalse: [ buffer := WordArray new: 12 + (max * 2 * pairs) ]
]

{ #category : 'accessing' }
PCRE2ScanOperation >> units [
	"What the plugin reads now: the subject, its string, or its wide copy"

	^ units
]

{ #category : 'private' }
PCRE2ScanOperation >> validated: aBoolean [
	"Set or clear the validated flag of the limits (bit 2 of their [5]): set only for private bytes that the call before checked"

	limits at: 6 put: (aBoolean
			 ifTrue: [ (limits at: 6) bitOr: 4 ]
			 ifFalse: [ (limits at: 6) bitClear: 4 ])
]

{ #category : 'private' }
PCRE2ScanOperation >> widen: aByteObject [
	"A WideString of the bytes of aByteObject"

	| wide |
	wide := WideString new: aByteObject size.
	1 to: aByteObject size do: [ :i | wide at: i put: (Character value: (aByteObject byteAt: i)) ].
	^ wide
]
