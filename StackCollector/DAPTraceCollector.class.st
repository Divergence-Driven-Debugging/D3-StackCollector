"
I am collecting the execution traces from an executing programme
https://github.com/RemiDufloer/Trace-Model-Design

I drive the debuggee step by step through a SindarinDAPClient: step into the traced code, step out of the code outside the trace scope (see `SupportedLanguage class>>shouldSkipForPath:inProject:`), and continue once nothing traced remains.
I keep a shadow of the debuggee stack, made of TracedFrame, to know when a frame is entered, returns, or is left by an exception.
The source of the traced files is indexed once by a SourceCodeIndex, which tells me the conditions, loops, handlers and bindings of each line.

With Python, an agent injected in the debuggee (scripts/d3_agent.py, see `installAgent` and `askAgentAt:depth:`) is asked once per stop: it reads values without running any user code (no property, no __getitem__ or __repr__ written in Python) and without writing anything in the program, records the calls to native code, and reads the values of a frame when it returns. Without agent (other languages), values are evaluated through the adapter.

A value is a Dictionary {'class', 'hash' (identity in this run), 'value' (structural representation, no memory address: comparable between runs)}, or {'unreadable': reason} when reading it would run user code (a property), or nil when it has no value (yet). The receiver of a function is its module, of a static method its class.

Each trace entry is a Dictionary with a 'type', an 'id' (its rank in the trace) and a 'step' (the number of the stop of the debuggee which produced it: the entries of a step happened while one line ran), plus, when known:
- 'call_id': the id of the 'message' entry of the call it belongs to (the trace is a call tree);
- 'depth': relative to the module of the entry point: 0 for its top level code, 1 for main, 2 for its callees... whatever the entry mode and the frames of runpy or debugpy;
- 'executed_code': {'file', 'line', 'column'}, the column (1-based) when known: calls (it tells apart the calls of a line, as in f(g(x))), assignments, conditions, loops;
- 'in_import': true while the top level code of an imported module runs.

Entry types:
- 'message', 'method': a call. A call into code outside the trace scope only has a 'message', with 'traced': false, and its 'return'. A call to native code (builtins, C methods) has 'native': true; a call to a Python function of a file where the debugger never stops (threading.py...) has 'hidden': true; neither has a 'method' nor a 'return'. A module run by an import has 'import': true. The first call of the trace (main) is the root.
- 'return': end of a call ('call_id' is the call), 'return_value', 'via' ('return', 'exception', 'end', or 'yield' when a generator is suspended by a yield to a Python caller, 'return_value' being the value yielded).
- 'yield': a value produced by a generator. A generator resumed after a 'return' via 'yield' gets a new 'message' with 'resume': true and 'resumes': the id of the call which created it; its loops and pending bindings go on.
- 'assignment', 'deletion', 'mutation' (a native method modifying its receiver: append, update, setattr...).
- 'line': a line executed.
- 'branch': a condition evaluated, 'outcome' true, false or 'unknown' (body on the same line); for a match, the number of the case.
- 'loop': 'event' 'iteration' (with 'iteration' number) or 'exit' (with 'iterations' and 'exit_reason': exhausted, condition, break, return, exception, jump).
- 'exception' (raised), 'exception_handled', 'exception_uncaught'.
- 'import': an import statement.
- 'output': text written by the debuggee ('category' stdout, stderr...).
- 'end': the last entry, 'reason' (exited, terminated, timeout, step_limit, error...), 'exit_code'.
"
Class {
	#name : 'DAPTraceCollector',
	#superclass : 'Object',
	#instVars : [
		'clientDap',
		'id',
		'supportedLanguage',
		'projectPath',
		'withAssignments',
		'traces',
		'frames',
		'sourceIndexes',
		'inFlightException',
		'exceptionHandledNow',
		'finishing',
		'started',
		'endReason',
		'endMessage',
		'exitCode',
		'processedEventCount',
		'agentEnabled',
		'agentNativeCalls',
		'agentAnswer',
		'agentFrameId',
		'nativeDrainNeeded',
		'nativeBaseDepth',
		'stopCache',
		'stepCount',
		'maxSteps',
		'depthOffset',
		'pythonCallSites',
		'suspendedGenerators'
	],
	#category : 'StackCollector',
	#package : 'StackCollector'
}

{ #category : 'initialization' }
DAPTraceCollector class >> collectStackFrom: aDAPClient for: aSupportedLanguage project: aPath [
	"Collect and return the execution trace from aDAPClient for aSupportedLanguage."

	| collector |
	collector := self new
		             clientDap: aDAPClient;
		             supportedLanguage: aSupportedLanguage;
		             projectPath: aPath.

	^ collector getExecutionTraces
]

{ #category : 'initialization' }
DAPTraceCollector class >> collectStackWithoutAssignmentsFrom: aDAPClient for: aSupportedLanguage project: aPath [
	"Collect and return the execution trace, without assignments, from aDAPClient for aSupportedLanguage."

	| collector |
	collector := self new
		             clientDap: aDAPClient;
		             supportedLanguage: aSupportedLanguage;
		             projectPath: aPath.

	^ collector getExecutionTracesWithoutAssignments
]

{ #category : 'helpers' }
DAPTraceCollector >> addCallTraceTo: traces depth: aNumber [

	traces addAll: (self currentCallTracesAtDepth: aNumber)
]

{ #category : 'traces' }
DAPTraceCollector >> addTrace: aDictionary [
	"The depths are kept as the adapter counts them (with the frames of runpy and debugpy);
	 they are traced relative to the module of the entry point: 0 for its top level code,
	 1 for main, 2 for its callees..."

	(aDictionary at: 'depth' ifAbsent: [ nil ]) ifNotNil: [ :depth |
		aDictionary at: 'depth' put: depth - depthOffset ].
	traces add: aDictionary.
	^ aDictionary
]

{ #category : 'helpers' }
DAPTraceCollector >> argumentsForFrame: aReceiverFrame [

	| variableReference |
	variableReference := (clientDap scopesForFrame:
		                      (aReceiverFrame at: 'id')) first at:
		                     'variablesReference'.

	^ (clientDap variablesForReference: variableReference)
		  select: [ :each | (each at: 'type') isNotEmpty ]
		  thenCollect: [ :each |
			  self transformVariables: each with: (aReceiverFrame at: 'id') ]
]

{ #category : 'accessing' }
DAPTraceCollector >> clientDap [

	^ clientDap
]

{ #category : 'accessing' }
DAPTraceCollector >> clientDap: aDAPClient [

	clientDap := aDAPClient
]

{ #category : 'collecting' }
DAPTraceCollector >> collectWithAssignments: aBoolean [
	"Step through the whole execution and answer the trace entries"

	| event |
	withAssignments := aBoolean.
	[
	event := self initializeExecutionTracing.
	[ event notNil ] whileTrue: [
		event := self resume: (self processStop: event) ] ]
		on: Error
		do: [ :ex | self noteFailure: ex ].
	self finishExecutionTracing.
	^ traces
]

{ #category : 'helpers' }
DAPTraceCollector >> currentCallTracesAtDepth: aNumber [

	| frames senderFrame receiverFrame arguments |
	frames := clientDap stackFrames: clientDap mainThreadId.
	senderFrame := frames second.
	receiverFrame := frames first.

	arguments := self argumentsForFrame: receiverFrame.
	
	^ {
		  (self
			   getMessageFrom: receiverFrame
			   and: senderFrame
			   withArguments: arguments
			   atDepth: aNumber).
		  (self
			   getMethodFrom: receiverFrame
			   and: senderFrame
			   atDepth: aNumber) }
]

{ #category : 'helpers' }
DAPTraceCollector >> executedCodeForFrame: aFrame [

	^ {
		  ('file' -> (self formatPath: (aFrame at: 'source' at: 'path'))).
		  ('line' -> (aFrame at: 'line')) } asDictionary
]

{ #category : 'collecting' }
DAPTraceCollector >> finishExecutionTracing [

	[
	self waitForTermination.
	self recordOutputs.
	[ frames notEmpty ] whileTrue: [
		self
			leaveFrameReturningTo: nil
			depth: 0
			via: (inFlightException ifNil: [ 'end' ] ifNotNil: [ 'exception' ]) ] ]
		ensure: [ self recordEnd ]
]

{ #category : 'helpers' }
DAPTraceCollector >> formatPath: aString [
	"Answer aString as path relative to the receiver's projectPath."

	^ (aString asPath relativeToPath: projectPath) fullName
]

{ #category : 'accessing' }
DAPTraceCollector >> getExecutionTraces [
	"Return the execution trace from the dap client connected to a debugger"

	^ self collectWithAssignments: true
]

{ #category : 'accessing' }
DAPTraceCollector >> getExecutionTracesWithoutAssignments [
	"Return the execution trace, without the assignments, from the dap client connected to a debugger"

	^ self collectWithAssignments: false
]

{ #category : 'helpers' }
DAPTraceCollector >> getMessageFrom: aReceiverFrame and: aSenderFrame withArguments: aCollectionOfVariables atDepth: aNumber [
	"Returns the dictionnay corresponding to the message call from a sender to a receiver"

	^ Dictionary new
		  at: 'type' put: 'message';
		  at: 'id' put: self id;
		  at: 'message_name' put: (aReceiverFrame at: 'name');
		  at: 'sender'
		  put:
			  (self hashVariable: clientDap sender in: (aSenderFrame at: 'id'));
		  at: 'receiver'
		  put:
			  (self
				   hashVariable: clientDap receiver
				   in: (aReceiverFrame at: 'id'));
		  at: 'args' put: aCollectionOfVariables;
		  at: 'executed_code'
		  put: (self executedCodeForFrame: aSenderFrame);
		  at: 'depth' put: aNumber;
		  yourself
]

{ #category : 'helpers' }
DAPTraceCollector >> getMethodFrom: aReceiverFrame and: aSenderFrame atDepth: aNumber [
	"Returns the dictionnay corresponding to the method from a receiver"

	^ Dictionary new
		  at: 'type' put: 'method';
		  at: 'id' put: self id;
		  at: 'sender'
		  put:
			  (self hashVariable: clientDap sender in: (aSenderFrame at: 'id'));
		  at: 'receiver'
		  put:
			  (self
				   hashVariable: clientDap receiver
				   in: (aReceiverFrame at: 'id'));
		  at: 'method_name' put: (aReceiverFrame at: 'name');
		  at: 'executed_code'
		  put: (self executedCodeForFrame: aReceiverFrame);
		  at: 'depth' put: aNumber;
		  yourself
]

{ #category : 'helpers' }
DAPTraceCollector >> hashExpression: aString in: aFrameId [
	"Tranforms a dap Variable to the expected argument format"

	| evalResponse |
	evalResponse := clientDap
		                evaluate: aString
		                frameId: aFrameId
		                onErrorDo: [ ^ nil ].
		
	evalResponse
		at: 'evaluateName'
		put: aString.
		
	^ self hashVariable: evalResponse in: aFrameId
]

{ #category : 'helpers' }
DAPTraceCollector >> hashVariable: aDictionary in: aReceiverFrameId [
	"Tranforms a dap Variable to the expected argument format"

	aDictionary ifNil: [ ^ nil ].

	^ Dictionary new
		  at: 'class'
		  put: (aDictionary at: 'type' ifAbsent: 'Class Unknown');
		  at: 'hash' put: ((clientDap
				    evaluate:
					    (clientDap backend hashExpressionFor:
							     (aDictionary at: 'evaluateName'))
				    frameId: aReceiverFrameId
				    onErrorDo: [
						    Dictionary new
							    at: 'result' put: 'ERROR';
							    yourself ]) at: 'result');
		  yourself
]

{ #category : 'accessing' }
DAPTraceCollector >> id [
	"Returns the current unique identifier and increments it for the next use."

	| result |
	result := id.
	id := id + 1.
	^ result
]

{ #category : 'initialization' }
DAPTraceCollector >> initialize [

	super initialize.
	id := 1.
	traces := OrderedCollection new.
	frames := OrderedCollection new.
	sourceIndexes := Dictionary new.
	stopCache := Dictionary new.
	withAssignments := true.
	finishing := false.
	started := false.
	exceptionHandledNow := false.
	processedEventCount := 0.
	agentEnabled := false.
	agentNativeCalls := false.
	nativeDrainNeeded := false.
	stepCount := 0.
	depthOffset := 0.
	pythonCallSites := OrderedCollection new.
	suspendedGenerators := OrderedCollection new
]

{ #category : 'collecting' }
DAPTraceCollector >> initializeExecutionTracing [
	"Wait for the first suspension of the debuggee and prepare it. Answer the 'stopped'
	 event to process first, nil if the debuggee never stopped."

	| event |
	event := clientDap waitForSuspensionTimeoutSeconds:
		         self startTimeoutSeconds.
	event ifNil: [
		self
			noteEnd: 'not_suspended'
			message: 'The debuggee never stopped: the entry breakpoint was not hit.'.
		^ nil ].
	self installExceptionFilters.
	self installAgent.
	^ event
]

{ #category : 'accessing' }
DAPTraceCollector >> maxSteps: aNumber [
	"Stop the collection after aNumber steps (nil: no limit)"

	maxSteps := aNumber
]

{ #category : 'traces' }
DAPTraceCollector >> newTrace: aType in: aTracedFrameOrNil [
	"Answer a new trace entry of aType, numbered, attached to the call of aTracedFrameOrNil.
	 'step' is the number of the stop of the debuggee which produced it (0 for the first one):
	 the entries of a step happened while executing one line."

	| entry |
	entry := Dictionary new.
	entry
		at: 'type' put: aType;
		at: 'id' put: self id;
		at: 'step' put: stepCount.
	aTracedFrameOrNil ifNotNil: [ :frame |
		frame callId ifNotNil: [ :callId | entry at: 'call_id' put: callId ].
		frame inImport ifTrue: [ entry at: 'in_import' put: true ] ].
	^ entry
]

{ #category : 'collecting' }
DAPTraceCollector >> noteEnd: aReason message: aString [
	"Remember why the collection ends. The first reason wins."

	endReason ifNotNil: [ ^ self ].
	endReason := aReason.
	endMessage := aString
]

{ #category : 'collecting' }
DAPTraceCollector >> noteFailure: anError [

	| description |
	description := anError description.
	(clientDap isExecutionFinished or: [
		 description includesSubstring: 'disconnected' ])
		ifTrue: [ self noteEnd: 'terminated' message: nil ]
		ifFalse: [ self noteEnd: 'error' message: description ]
]

{ #category : 'stepping' }
DAPTraceCollector >> processStop: anEvent [
	"Trace what happened since the previous stop and answer how to resume:
	 #stepIn, #stepOut or #continue"

	| reason body frame depth info |
	stopCache := Dictionary new.
	reason := (anEvent at: 'body' ifAbsent: [ Dictionary new ])
		          at: 'reason'
		          ifAbsent: [ 'step' ].
	body := clientDap currentFrameBody.
	frame := (body at: 'stackFrames') first.
	depth := body at: 'totalFrames'.
	finishing ifTrue: [
		self recordOutputs.
		^ #continue ].

	info := reason = 'exception'
		        ifTrue: [
			        [ clientDap exceptionInfo ]
				        on: RequestFailedError
				        do: [ :ex | Dictionary new ] ]
		        ifFalse: [ nil ].
	(info notNil and: [
		 (info at: 'breakMode' ifAbsent: [ '' ]) = 'unhandled' ]) ifTrue: [
		self recordUncaughtException: info.
		^ #continue ].

	(self isInsideSkippedCallAt: depth) ifTrue: [ ^ #stepOut ].

	self askAgentAt: frame depth: depth.
	self synchronizeFramesWith: frame depth: depth reason: reason.
	"after the native calls, so that a print comes before what it printed"
	self recordOutputs.

	frames last isSkipped ifTrue: [
		(frames anySatisfy: [ :each | each isSkipped not ]) ifFalse: [
			"nothing traced remains: let the program end"
			finishing := true.
			^ #continue ].
		^ #stepOut ].

	self
		processLine: frame
		in: frames last
		reason: reason
		exceptionInfo: info.
	^ #stepIn
]

{ #category : 'accessing' }
DAPTraceCollector >> projectPath: aPath [

	projectPath := aPath asPath
]

{ #category : 'traces' }
DAPTraceCollector >> recordEnd [

	exitCode ifNil: [
		(clientDap dapHistory eventsOfType: 'exited') ifNotEmpty: [ :exits |
			exitCode := exits last at: 'body' at: 'exitCode' ifAbsent: [ nil ] ] ].
	self addTrace: ((self newTrace: 'end' in: nil)
			 at: 'reason' put: (endReason ifNil: [ 'terminated' ]);
			 at: 'exit_code' put: exitCode;
			 at: 'message' put: endMessage;
			 at: 'steps' put: stepCount;
			 yourself)
]

{ #category : 'traces' }
DAPTraceCollector >> recordOutput: anEvent [

	| body category |
	body := anEvent at: 'body' ifAbsent: [ ^ self ].
	category := body at: 'category' ifAbsent: [ 'console' ].
	category = 'telemetry' ifTrue: [ ^ self ].
	self addTrace: ((self
			  newTrace: 'output'
			  in: (frames ifEmpty: [ nil ] ifNotEmpty: [ frames last ]))
			 at: 'category' put: category;
			 at: 'output' put: (body at: 'output' ifAbsent: [ '' ]);
			 yourself)
]

{ #category : 'traces' }
DAPTraceCollector >> recordOutputs [
	"Trace the outputs of the debuggee received since the last call, and note its exit code"

	| events |
	events := clientDap dapHistory events.
	[ processedEventCount < events size ] whileTrue: [
		| event name |
		processedEventCount := processedEventCount + 1.
		event := events at: processedEventCount.
		name := event at: 'event' ifAbsent: [ nil ].
		name = 'output' ifTrue: [ self recordOutput: event ].
		name = 'exited' ifTrue: [
			exitCode := event at: 'body' at: 'exitCode' ifAbsent: [ nil ] ] ]
]

{ #category : 'stepping' }
DAPTraceCollector >> resume: anAction [
	"Resume the debuggee with anAction (#stepIn, #stepOut or #continue). Answer the next
	 'stopped' event, nil when the collection is over."

	| event |
	stepCount := stepCount + 1.
	(maxSteps notNil and: [ stepCount > maxSteps ]) ifTrue: [
		self noteEnd: 'step_limit' message: nil.
		^ nil ].
	event := anAction = #stepOut
		         ifTrue: [ clientDap stepOutAndWait ]
		         ifFalse: [
			         anAction = #continue
				         ifTrue: [ clientDap continueAndWait ]
				         ifFalse: [ clientDap stepInAndWait ] ].
	event ifNil: [
		self
			noteEnd: 'timeout'
			message: 'No stop after ' , clientDap stepTimeoutSeconds printString
				, ' s'.
		^ nil ].
	(event at: 'event') = 'stopped' ifFalse: [
		self noteEnd: (event at: 'event') message: nil.
		^ nil ].
	^ event
]

{ #category : 'helpers' }
DAPTraceCollector >> shouldSkipFrameBody: currentFrameBody [
	"Answer true if the current frame should be ignored when collecting traces."

	| currentFrame path |
	currentFrame := (currentFrameBody at: 'stackFrames') first.

	path := currentFrame at: 'source' at: 'path' ifAbsent: [ ^ true ].

	^ supportedLanguage shouldSkipForPath: path inProject: projectPath fullName
]

{ #category : 'collecting' }
DAPTraceCollector >> startTimeoutSeconds [
	"Maximum delay waited for the debuggee to reach its entry point"

	^ 10
]

{ #category : 'accessing' }
DAPTraceCollector >> supportedLanguage: aSupportedLanguage [

	supportedLanguage := aSupportedLanguage
]

{ #category : 'accessing' }
DAPTraceCollector >> traces [

	^ traces
]

{ #category : 'helpers' }
DAPTraceCollector >> transformVariables: aDictionary with: aReceiverFrameId [
	"Tranforms a dap Variable to the expected argument format"

	^ Dictionary new
		  at: 'name' put: (aDictionary at: 'name');
		  at: 'value'
		  put: (self hashVariable: aDictionary in: aReceiverFrameId);
		  yourself
]

{ #category : 'collecting' }
DAPTraceCollector >> waitForTermination [
	"Once the debuggee ended, its exit code and last outputs may still be on their way"

	| deadline |
	(#( 'exited' 'terminated' ) includes: endReason) ifFalse: [ ^ self ].
	deadline := DateAndTime now + 3 seconds.
	[
	(clientDap dapHistory eventsOfType: 'exited') isEmpty and: [
		DateAndTime now < deadline ] ] whileTrue: [
		(Delay forMilliseconds: 20) wait ]
]
