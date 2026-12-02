"
I am signalled when a match reaches one of the limits of its `PCRE2MatchContext`: my `limitName` is `#match` (code -47, the match limit), `#depth` (-53), `#heap` (-63) or `#jitStack` (-46: the JIT stack, after the plugin retried with a larger stack and with the interpreter).

`PCRE2MatchContext strict` sets low limits for untrusted patterns or subjects.
"
Class {
	#name : 'PCRE2LimitExceeded',
	#superclass : 'PCRE2MatchError',
	#category : 'PCRE2-Errors',
	#package : 'PCRE2',
	#tag : 'Errors'
}

{ #category : 'accessing' }
PCRE2LimitExceeded >> limitName [
	"#match, #depth, #heap or #jitStack"

	code = -47 ifTrue: [ ^ #match ].
	code = -53 ifTrue: [ ^ #depth ].
	code = -63 ifTrue: [ ^ #heap ].
	code = -46 ifTrue: [ ^ #jitStack ].
	^ nil
]
