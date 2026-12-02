"
I stand for a SindarinDAPClient connected to a debugpy adapter, for the tests of DAPTraceCollector.
I replay a script of stops: each stop gives the stop reason, the stack (top frame first) and the local variables of its frames. Evaluations answer predictable values: `id(expr)` answers `H(expr)`.
When the script is over, the next step answers an 'exited' event.

I also emulate the agent of the debuggee (scripts/d3_agent.py): a read of expr answers the hash `H(expr)`, and the expressions watched in a frame which returned answer `L(expr)`. With `agentAvailable: false`, the agent cannot be installed and the collector falls back to plain evaluations.
"
Class {
	#name : 'ScriptedDAPClient',
	#superclass : 'Object',
	#instVars : [
		'stops',
		'index',
		'dapHistory',
		'backend',
		'exitCode',
		'agentAvailable',
		'watches',
		'tracked'
	],
	#category : 'StackCollector-Tests',
	#package : 'StackCollector-Tests'
}

{ #category : 'scripting' }
ScriptedDAPClient >> addStop: aReason frames: aCollectionOfFrames [
	"aCollectionOfFrames: top first, each an Array {id. name. line. path. variables}"

	stops add: aReason -> aCollectionOfFrames
]

{ #category : 'scripting' }
ScriptedDAPClient >> addStop: aReason frames: aCollectionOfFrames exception: aDictionary [

	stops add: aReason -> aCollectionOfFrames.
	stops last value: (aCollectionOfFrames copyWith: aDictionary)
]

{ #category : 'accessing' }
ScriptedDAPClient >> agentAvailable [

	^ agentAvailable
]

{ #category : 'accessing' }
ScriptedDAPClient >> agentAvailable: aBoolean [

	agentAvailable := aBoolean
]

{ #category : 'agent' }
ScriptedDAPClient >> agentStep: aRequest [

	| answer late returned frames top watch |
	frames := self currentFrames.
	top := frames first.
	late := Dictionary new.
	watches keysAndValuesDo: [ :frameId :expressions |
		(frames anySatisfy: [ :each | each first printString = frameId ]) ifFalse: [
			late at: frameId put: (expressions
					 inject: Dictionary new
					 into: [ :values :each |
						 values
							 at: each put: (self value: 'L(' , each , ')');
							 yourself ]) ] ].
	late keysDo: [ :each | watches removeKey: each ].
	returned := Dictionary new.
	tracked keysAndValuesDo: [ :frameId :name |
		(frames anySatisfy: [ :each | each first printString = frameId ]) ifFalse: [
			returned at: frameId put: (self value: 'R(' , name , ')') ] ].
	returned keysDo: [ :each | tracked removeKey: each ].
	(aRequest at: 'call' ifAbsent: [ false ]) ifTrue: [
		tracked
			at: ((aRequest at: 'frame') at: 'id')
			put: ((aRequest at: 'frame') at: 'name') ].
	watch := aRequest at: 'watch' ifAbsent: [ nil ].
	watch ifNotNil: [
		(watch at: 'expressions') isEmpty
			ifTrue: [ watches removeKey: (watch at: 'id') ifAbsent: [  ] ]
			ifFalse: [ watches at: (watch at: 'id') put: (watch at: 'expressions') ] ].
	answer := Dictionary new
		          at: 'depth' put: 0;
		          at: 'calls' put: #(  );
		          at: 'late' put: late;
		          at: 'returned' put: returned;
		          at: 'tracks_returns' put: true;
		          at: 'reads' put: (self reads: (aRequest at: 'reads'));
		          yourself.
	(aRequest at: 'returns' ifAbsent: [ false ]) ifTrue: [
		answer at: 'returns' put: ((top fifth select: [ :each |
				   (each at: 'name') beginsWith: '(return) ' ])
				 inject: Dictionary new
				 into: [ :values :each |
					 values
						 at: ((each at: 'name') allButFirst: 9)
						 put: (self value: 'H(' , (each at: 'evaluateName') , ')');
						 yourself ]) ].
	(aRequest at: 'call' ifAbsent: [ false ]) ifTrue: [
		answer
			at: 'receiver' put: ((top fifth anySatisfy: [ :each | (each at: 'name') = 'self' ])
					 ifTrue: [ self value: 'H(self)' ]
					 ifFalse: [ self moduleValue ]);
			at: 'args' put: ((top fifth reject: [ :each |
					   (each at: 'name') beginsWith: '(return) ' ]) collect: [ :each |
					 {
						 (each at: 'name').
						 (self value: 'H(' , (each at: 'name') , ')') } ]) ].
	(aRequest at: 'caller' ifAbsent: [ false ]) ifTrue: [
		answer at: 'caller_receiver' put: self moduleValue ].
	answer at: 'found_frame' put: true.
	^ answer
]

{ #category : 'accessing' }
ScriptedDAPClient >> backend [

	^ backend
]

{ #category : 'stepping' }
ScriptedDAPClient >> continueAndWait [

	^ self next
]

{ #category : 'stack access' }
ScriptedDAPClient >> currentFrameBody [

	| frames |
	frames := self currentFrames.
	^ Dictionary new
		  at: 'stackFrames' put: { self frameDictionary: frames first };
		  at: 'totalFrames' put: frames size;
		  yourself
]

{ #category : 'stack access' }
ScriptedDAPClient >> currentFrameId [

	^ self currentFrames first first
]

{ #category : 'private' }
ScriptedDAPClient >> currentFrames [

	^ (stops at: index) value reject: [ :each | each isDictionary ]
]

{ #category : 'accessing' }
ScriptedDAPClient >> dapHistory [

	^ dapHistory
]

{ #category : 'evaluating' }
ScriptedDAPClient >> evaluate: aString frameId: aNumber [

	(aString beginsWith: 'id(') ifTrue: [
		^ Dictionary new
			  at: 'result' put: 'H' , (aString allButFirst: 2);
			  yourself ].
	^ Dictionary new
		  at: 'result' put: aString;
		  at: 'type' put: 'int';
		  yourself
]

{ #category : 'evaluating' }
ScriptedDAPClient >> evaluate: aString frameId: aNumber context: aContext [
	"The agent of the debuggee"

	| answer |
	(aString includesSubstring: 'ns["install"]') ifTrue: [
		agentAvailable ifFalse: [
			^ RequestFailedError new signal: 'no agent in this test' ].
		answer := Dictionary new
			          at: 'native_calls' put: false;
			          at: 'depth' put: 0;
			          yourself ].
	(aString includesSubstring: '.step(') ifTrue: [
		answer := self agentStep:
			          (STONJSON fromString: (self lastLiteralOf: aString)) ].
	(aString includesSubstring: '.read_all(') ifTrue: [
		answer := self reads: (STONJSON fromString: (self lastLiteralOf: aString)) ].
	^ Dictionary new
		  at: 'result' put: (STONJSON toString: answer);
		  yourself
]

{ #category : 'evaluating' }
ScriptedDAPClient >> evaluate: aString frameId: aNumber onErrorDo: aBlock [

	^ self evaluate: aString frameId: aNumber
]

{ #category : 'stack access' }
ScriptedDAPClient >> exceptionInfo [

	^ (stops at: index) value
		  detect: [ :each | each isDictionary ]
		  ifNone: [ Dictionary new ]
]

{ #category : 'accessing' }
ScriptedDAPClient >> exitCode: aNumber [

	exitCode := aNumber
]

{ #category : 'private' }
ScriptedDAPClient >> frameDictionary: anArray [

	^ Dictionary new
		  at: 'id' put: anArray first;
		  at: 'name' put: anArray second;
		  at: 'line' put: anArray third;
		  at: 'source' put: (Dictionary new
				   at: 'path' put: anArray fourth;
				   yourself);
		  yourself
]

{ #category : 'initialization' }
ScriptedDAPClient >> initialize [

	super initialize.
	stops := OrderedCollection new.
	index := 1.
	exitCode := 0.
	agentAvailable := true.
	watches := Dictionary new.
	tracked := Dictionary new.
	dapHistory := DAPHistory new.
	backend := DAPBackendPython new.
	backend clientDAP: self
]

{ #category : 'initialization' }
ScriptedDAPClient >> initializeDapRegistry [
]

{ #category : 'stack access' }
ScriptedDAPClient >> isExecutionFinished [

	^ (dapHistory eventsOfType: 'exited') notEmpty
]

{ #category : 'agent' }
ScriptedDAPClient >> lastLiteralOf: anExpression [
	"The JSON string literal ending the agent call: ...(locals(), globals(), ""..."")"

	^ STONJSON fromString:
		  ((anExpression copyAfter: $,) copyAfter: $,) trimBoth allButLast
]

{ #category : 'stack access' }
ScriptedDAPClient >> mainThreadId [

	^ 1
]

{ #category : 'agent' }
ScriptedDAPClient >> moduleValue [

	^ Dictionary new
		  at: 'class' put: 'module';
		  at: 'hash' put: 'M';
		  at: 'value' put: '<module __main__>';
		  yourself
]

{ #category : 'private' }
ScriptedDAPClient >> next [
	"Move to the next stop and answer its event"

	| event |
	index := index + 1.
	index > stops size ifTrue: [
		event := Dictionary new
			         at: 'event' put: 'exited';
			         at: 'body' put: (Dictionary new
					          at: 'exitCode' put: exitCode;
					          yourself);
			         yourself.
		dapHistory addEvent: event.
		^ event ].
	^ self stoppedEvent
]

{ #category : 'agent' }
ScriptedDAPClient >> reads: aCollection [

	^ aCollection
		  inject: Dictionary new
		  into: [ :values :each |
			  values
				  at: each put: (self value: 'H(' , each , ')');
				  yourself ]
]

{ #category : 'stack access' }
ScriptedDAPClient >> scopesForFrame: aFrameId [

	^ { (Dictionary new
		   at: 'variablesReference' put: aFrameId;
		   yourself) }
]

{ #category : 'api - breakpoints' }
ScriptedDAPClient >> setExceptionFilters: aCollection [

	^ Dictionary new
]

{ #category : 'requests' }
ScriptedDAPClient >> setExpression: arguments [
]

{ #category : 'stack access' }
ScriptedDAPClient >> stackFrames: aThreadId [

	^ self currentFrames collect: [ :each | self frameDictionary: each ]
]

{ #category : 'requests' }
ScriptedDAPClient >> stackTrace: arguments onResponse: aBlock [
]

{ #category : 'stepping' }
ScriptedDAPClient >> stepInAndWait [

	^ self next
]

{ #category : 'stepping' }
ScriptedDAPClient >> stepOutAndWait [

	^ self next
]

{ #category : 'accessing' }
ScriptedDAPClient >> stepTimeoutSeconds [

	^ 1
]

{ #category : 'private' }
ScriptedDAPClient >> stoppedEvent [

	^ Dictionary new
		  at: 'event' put: 'stopped';
		  at: 'body' put: (Dictionary new
				   at: 'reason' put: (stops at: index) key;
				   yourself);
		  yourself
]

{ #category : 'agent' }
ScriptedDAPClient >> value: aHash [

	^ Dictionary new
		  at: 'class' put: 'int';
		  at: 'hash' put: aHash;
		  at: 'value' put: aHash;
		  yourself
]

{ #category : 'stack access' }
ScriptedDAPClient >> variablesForReference: aFrameId [

	self currentFrames do: [ :each |
		each first = aFrameId ifTrue: [ ^ each fifth ] ].
	^ #(  )
]

{ #category : 'stepping' }
ScriptedDAPClient >> waitForSuspensionTimeoutSeconds: aNumber [

	^ self stoppedEvent
]
