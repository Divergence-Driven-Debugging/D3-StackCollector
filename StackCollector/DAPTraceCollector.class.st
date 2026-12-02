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

{ #category : 'generators' }
DAPTraceCollector >> agentReturnedValueOf: aTracedFrame [
	"The value returned by aTracedFrame, read by the agent at its return, nil if it did not return"

	agentAnswer ifNil: [ ^ nil ].
	^ (agentAnswer at: 'returned' ifAbsent: [ Dictionary new ])
		  at: aTracedFrame frameId printString
		  ifAbsent: [ nil ]
]

{ #category : 'frames' }
DAPTraceCollector >> argumentsAndReceiverOf: aTracedFrame frame: aFrame [
	"Without agent: the arguments are the variables of the frame when it starts, the receiver
	 its self/this variable"

	| frameId variables receiverVariable |
	frameId := aFrame at: 'id'.
	variables := self variablesOfFrame: frameId.
	receiverVariable := variables
		                    detect: [ :each |
		                    (each at: 'name') = clientDap backend instanceName ]
		                    ifNone: [ nil ].
	aTracedFrame
		receiver: (self hashVariable: receiverVariable in: frameId);
		receiverClassName:
			(receiverVariable ifNotNil: [ receiverVariable at: 'type' ifAbsent: [ nil ] ]).
	^ (variables select: [ :each |
		   (each at: 'type' ifAbsent: [ '' ]) isNotEmpty ]) collect: [ :each |
		  each == receiverVariable
			  ifTrue: [
				  Dictionary new
					  at: 'name' put: (each at: 'name');
					  at: 'value' put: aTracedFrame receiver;
					  yourself ]
			  ifFalse: [ self transformVariables: each with: frameId ] ]
]

{ #category : 'agent' }
DAPTraceCollector >> askAgentAt: aFrame depth: aDepth [
	"A single request per stop. The agent answers the native calls made since the previous
	 stop, the values read when a frame returned, and what this stop needs from the frame
	 aFrame: the values of the targets of the pending and new bindings, the receiver and the
	 arguments of a new frame, the values just returned. It also watches the assignments of
	 this line: if the frame returns right after them, their new value is read at its return."

	| record traced reads watch request |
	agentAnswer := nil.
	agentFrameId := nil.
	pythonCallSites := OrderedCollection new.
	agentEnabled ifFalse: [ ^ self ].
	record := frames reverse
		          detect: [ :each |
			          each frameId = (aFrame at: 'id') and: [ each depth = aDepth ] ]
		          ifNone: [ nil ].
	traced := (self shouldSkipFrame: aFrame) not and: [
		          (supportedLanguage isExpressionFrameName: (aFrame at: 'name')) not ].
	reads := Set new.
	watch := OrderedCollection new.
	record ifNotNil: [
		record pendingAssignments do: [ :each |
			reads addAll: (self expressionsToReadFor: each expression) ] ].
	(traced and: [ withAssignments ]) ifTrue: [
		(self constructsAt: aFrame) do: [ :construct |
			(construct isBinding or: [ #( #for #delete ) includes: construct kind ])
				ifTrue: [
					construct targets do: [ :target |
						reads addAll: (self expressionsToReadFor: target) ].
					construct kind = #assignment ifTrue: [
						watch addAll: construct targets ] ] ] ].
	request := Dictionary new
		           at: 'frame' put: (Dictionary new
				            at: 'name' put: (aFrame at: 'name');
				            at: 'line' put: (aFrame at: 'line');
				            at: 'id' put: (aFrame at: 'id') printString;
				            yourself);
		           at: 'reads' put: reads asArray;
		           at: 'call' put: record isNil;
		           at: 'caller' put: frames isEmpty;
		           at: 'returns' put: (frames notEmpty and: [
					            frames last depth >= aDepth and: [
						            record ~~ frames last ] ]);
		           at: 'watch' put: (Dictionary new
				            at: 'id' put: (aFrame at: 'id') printString;
				            at: 'expressions' put: watch asArray;
				            yourself);
		           yourself.
	agentAnswer := [
	               STONJSON fromString: ((clientDap
			                 evaluate: (supportedLanguage agentStepExpressionFor:
					                  (STONJSON toString: request))
			                 frameId: (aFrame at: 'id')
			                 context: 'clipboard') at: 'result') ]
		               on: Error
		               do: [ :ex | nil ].
	agentAnswer ifNotNil: [ agentFrameId := aFrame at: 'id' ]
]

{ #category : 'agent' }
DAPTraceCollector >> baseOf: aTarget [
	"Answer the object part of an assignment target (self in self.items[0]), nil for a plain name"

	| split |
	split := aTarget splitOnFirst: $..
	(split second isEmpty not and: [
		 split first allSatisfy: [ :each | each isAlphaNumeric or: [ each = $_ ] ] ])
		ifFalse: [ ^ nil ].
	^ split first
]

{ #category : 'frames' }
DAPTraceCollector >> callSiteIn: aParentFrame senderFrame: aSenderFrame [
	"Answer the location of the call of a new frame: the current line of its caller"

	aParentFrame ifNotNil: [
		^ self executedCodeAt: aParentFrame file line: aParentFrame lastLine ].
	aSenderFrame ifNil: [ ^ nil ].
	(aSenderFrame at: 'source' ifAbsent: [ nil ]) ifNil: [ ^ nil ].
	^ self executedCodeForFrame: aSenderFrame
]

{ #category : 'exceptions' }
DAPTraceCollector >> checkExceptionHandledAt: aLine in: aTracedFrame [
	"The exception in flight is handled when its frame, or a caller, executes a line which is
	 not a finally clause (an except clause, or the line after a with that suppressed it)."

	| handler |
	aTracedFrame depth > (inFlightException at: 'depth') ifTrue: [ ^ self ].
	handler := (self indexForFile: aTracedFrame file) ifNotNil: [ :index |
		           index handlerKindAtLine: aLine ].
	handler = #finally ifTrue: [ ^ self ].
	self addTrace: ((self newTrace: 'exception_handled' in: aTracedFrame)
			 at: 'exception_id' put: (inFlightException at: 'id');
			 at: 'exception_class' put: (inFlightException at: 'class');
			 at: 'executed_code'
			 put: (self executedCodeAt: aTracedFrame file line: aLine);
			 at: 'depth' put: aTracedFrame depth;
			 yourself).
	inFlightException := nil.
	exceptionHandledNow := true
]

{ #category : 'accessing' }
DAPTraceCollector >> clientDap [

	^ clientDap
]

{ #category : 'accessing' }
DAPTraceCollector >> clientDap: aDAPClient [

	clientDap := aDAPClient
]

{ #category : 'frames' }
DAPTraceCollector >> closeFrame: aTracedFrame returningTo: aFrameOrNil via: aString [
	"aTracedFrame is left: complete or drop what was waiting for its next line"

	aTracedFrame isSkipped ifTrue: [ ^ self ].

	"the statement of the last line completed if the frame returned normally, or if an
	 exception left the frame after it (a finally clause), not if it interrupted it"
	aTracedFrame pendingAssignments copy do: [ :pending |
		((aString = 'return' or: [
			  aString = 'exception' and: [ aTracedFrame isInterrupted not ] ])
			 and: [
			 pending loopConstruct isNil and: [ pending bodyConstruct isNil ] ])
			ifTrue: [
			self
				recordPending: pending
				of: aTracedFrame
				frameGone: true
				inFrame: aFrameOrNil ] ].
	aTracedFrame pendingAssignments removeAll.

	"a condition of the last line: its body did not run"
	aTracedFrame pendingDecision ifNotNil: [ :decision |
		aTracedFrame pendingDecision: nil.
		aString = 'return' ifTrue: [
			self resolveDecision: decision of: aTracedFrame atLine: nil ] ].

	aTracedFrame activeLoops reverse do: [ :each |
		self recordLoopExit: each key of: aTracedFrame reason: aString ]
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

{ #category : 'frames' }
DAPTraceCollector >> computeDepthOffsetFrom: aStack depth: aDepth [
	"The depth 0 is the module of the entry point: the outermost frame running the top level
	 code of a traced module. Whatever the entry (a main breakpoint or the first line), the
	 frames below it (runpy, debugpy) and the version of Python, main is then at depth 1."

	"aStack is top first: from the bottom, the frame of index i is at depth i"
	aStack reverse doWithIndex: [ :frame :index |
		((supportedLanguage isModuleFrameName: (frame at: 'name')) and: [
			 (self shouldSkipFrame: frame) not ]) ifTrue: [
			depthOffset := index + (aDepth - aStack size).
			^ self ] ].
	"no module frame: the root of the trace is at depth 1"
	depthOffset := aDepth - 1
]

{ #category : 'source' }
DAPTraceCollector >> constructsAt: aFrame [

	^ (self indexForFile: (aFrame at: 'source' at: 'path' ifAbsent: [ nil ]))
		  ifNil: [ #(  ) ]
		  ifNotNil: [ :index | index constructsAtLine: (aFrame at: 'line') ]
]

{ #category : 'exceptions' }
DAPTraceCollector >> discardPendingsOf: aTracedFrame [
	"The statement of the current line was interrupted by an exception"

	aTracedFrame pendingAssignments removeAll.
	aTracedFrame pendingDecision: nil
]

{ #category : 'frames' }
DAPTraceCollector >> enterFrame: aFrame depth: aDepth senderFrame: aSenderFrameOrNil [

	| parent record |
	parent := frames ifEmpty: [ nil ] ifNotEmpty: [ frames last ].
	record := TracedFrame new
		          frameId: (aFrame at: 'id');
		          name: (aFrame at: 'name');
		          depth: aDepth;
		          file: (aFrame at: 'source' at: 'path' ifAbsent: [ nil ]);
		          lastLine: (aFrame at: 'line');
		          yourself.
	(self shouldSkipFrame: aFrame) ifTrue: [ record beSkipped ].
	record inImport: (parent notNil and: [ parent inImport ]).
	(parent isNil and: [ started and: [ record isSkipped not ] ]) ifTrue: [
		record beOuter ].
	(parent notNil and: [ supportedLanguage isModuleFrameName: record name ])
		ifTrue: [
			record
				isImport: true;
				inImport: true ].
	(self suspendedGeneratorResumedBy: aFrame) ifNotNil: [ :suspended |
		record resumeFrom: suspended ].
	(self shouldTraceCallOf: record parent: parent) ifTrue: [
		self
			recordCallOf: record
			frame: aFrame
			parent: parent
			senderFrame: aSenderFrameOrNil ].
	frames addLast: record.
	started := true
]

{ #category : 'frames' }
DAPTraceCollector >> enterFramesUpTo: aFrame depth: aDepth [
	"Push the frames between the current top of the shadow stack and aFrame, at aDepth.
	 Usually a single one, the callee; the whole stack is needed for the root of the trace,
	 whose caller is not known yet."

	| baseDepth count stack |
	baseDepth := frames isEmpty
		             ifTrue: [ aDepth - 1 ]
		             ifFalse: [ frames last depth ].
	count := aDepth - baseDepth.
	(count = 1 and: [ frames notEmpty ]) ifTrue: [
		^ self enterFrame: aFrame depth: aDepth senderFrame: nil ].
	stack := clientDap stackFrames: clientDap mainThreadId.
	started ifFalse: [ self computeDepthOffsetFrom: stack depth: aDepth ].
	count to: 1 by: -1 do: [ :index |
		self
			enterFrame: (stack at: index ifAbsent: [ aFrame ])
			depth: aDepth - index + 1
			senderFrame: (stack at: index + 1 ifAbsent: [ nil ]) ]
]

{ #category : 'helpers' }
DAPTraceCollector >> executedCodeAt: aPath line: aNumber [

	aPath ifNil: [ ^ nil ].
	^ {
		  ('file' -> (self formatPath: aPath)).
		  ('line' -> aNumber) } asDictionary
]

{ #category : 'helpers' }
DAPTraceCollector >> executedCodeForFrame: aFrame [

	^ {
		  ('file' -> (self formatPath: (aFrame at: 'source' at: 'path'))).
		  ('line' -> (aFrame at: 'line')) } asDictionary
]

{ #category : 'helpers' }
DAPTraceCollector >> executedCodeOf: aSourceConstruct in: aTracedFrame [
	"The location of aSourceConstruct, with its column"

	^ (self executedCodeAt: aTracedFrame file line: aSourceConstruct startLine)
		  ifNotNil: [ :location |
			  location
				  at: 'column' put: aSourceConstruct startColumn;
				  yourself ]
]

{ #category : 'helpers' }
DAPTraceCollector >> executedCodeOfPending: aPendingAssignment [
	"The location of the statement binding aPendingAssignment, with its column"

	^ (self
		   executedCodeAt: aPendingAssignment filepath
		   line: aPendingAssignment lineNumber) ifNotNil: [ :location |
		  location
			  at: 'column' put: (aPendingAssignment sourceConstruct ifNotNil: [ :construct |
					   construct startColumn ]);
			  yourself ]
]

{ #category : 'agent' }
DAPTraceCollector >> expressionsToReadFor: aTarget [

	^ (self baseOf: aTarget)
		  ifNil: [ { aTarget } ]
		  ifNotNil: [ :base | {
				  aTarget.
				  base } ]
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

{ #category : 'frames' }
DAPTraceCollector >> frameAtDepth: aNumber [

	frames reverseDo: [ :each | each depth = aNumber ifTrue: [ ^ each ] ].
	^ frames ifEmpty: [ nil ] ifNotEmpty: [ frames last ]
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
		  at: 'value' put: (aDictionary
				   at: 'value'
				   ifAbsent: [ aDictionary at: 'result' ifAbsent: [ nil ] ]);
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

{ #category : 'source' }
DAPTraceCollector >> indexForFile: aPath [
	"Answer the SourceCodeIndex of the file aPath, parsed on first use, nil if it cannot be read"

	aPath ifNil: [ ^ nil ].
	^ sourceIndexes at: aPath ifAbsentPut: [
		  [
		  SourceCodeIndex
			  source: aPath asFileReference contents
			  language: supportedLanguage ]
			  on: Error
			  do: [ :ex | nil ] ]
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

{ #category : 'agent' }
DAPTraceCollector >> installAgent [
	"Install the agent of the language in the debuggee, if it has one (see
	 SupportedLanguage class>>agentInstallExpressionForProject:). Without it, values are
	 read by evaluating expressions through the adapter."

	| expression body answer |
	expression := supportedLanguage agentInstallExpressionForProject:
		              projectPath fullName.
	expression ifNil: [ ^ self ].
	[
	body := clientDap currentFrameBody.
	nativeBaseDepth := body at: 'totalFrames'.
	answer := STONJSON fromString: ((clientDap
			            evaluate: expression
			            frameId: ((body at: 'stackFrames') first at: 'id')
			            context: 'clipboard') at: 'result').
	agentNativeCalls := answer at: 'native_calls' ifAbsent: [ false ].
	agentEnabled := true ]
		on: Error
		do: [ :ex | agentEnabled := false ]
]

{ #category : 'collecting' }
DAPTraceCollector >> installExceptionFilters [
	"Installed once the entry point is reached, so that the exceptions raised while the
	 interpreter starts are not traced."

	supportedLanguage exceptionBreakpointFilters ifNotEmpty: [ :filters |
		[ clientDap setExceptionFilters: filters ]
			on: RequestFailedError
			do: [ :ex |  ] ]
]

{ #category : 'decisions' }
DAPTraceCollector >> isDecision: aSourceConstruct stillPendingAt: aLine [
	"Answer true while the frame is still in the header of aSourceConstruct (a condition
	 split over several lines, the patterns of a match being tried)."

	(aSourceConstruct headerIncludesLine: aLine) ifTrue: [ ^ true ].
	aSourceConstruct kind = #match ifTrue: [
		^ aSourceConstruct alternatives anySatisfy: [ :case |
			  case headerIncludesLine: aLine ] ].
	^ false
]

{ #category : 'stepping' }
DAPTraceCollector >> isInProgress: aSourceConstruct in: aTracedFrame [
	"Answer true if aSourceConstruct, met again on one of its lines, is the statement still
	 being executed (a statement split over several lines can come back to its first line)
	 rather than a new execution of it."

	^ aTracedFrame pendingAssignments anySatisfy: [ :each |
		  each sourceConstruct == aSourceConstruct ]
]

{ #category : 'frames' }
DAPTraceCollector >> isInsideSkippedCallAt: aDepth [
	"Answer true if the debuggee stopped inside a call to code outside the trace scope:
	 an exception raised there, or a frame not left yet by the step out."

	frames ifEmpty: [ ^ false ].
	^ frames last isSkipped and: [ aDepth >= frames last depth ]
]

{ #category : 'exceptions' }
DAPTraceCollector >> isPropagationOf: anExceptionClass at: aLine in: aTracedFrame [
	"The adapter suspends again in each frame an exception goes through. Answer true if it is
	 the exception in flight reaching aTracedFrame, rather than a new one."

	inFlightException ifNil: [ ^ false ].
	(inFlightException at: 'class') = anExceptionClass ifFalse: [ ^ false ].
	^ aTracedFrame depth < (inFlightException at: 'depth') or: [
		  aTracedFrame depth = (inFlightException at: 'depth') and: [
			  aLine = (inFlightException at: 'line') ] ]
]

{ #category : 'agent' }
DAPTraceCollector >> lateValueOf: aPendingAssignment of: aTracedFrame [
	"The value of the target of aPendingAssignment read by the agent when aTracedFrame
	 returned, nil if it was not watched"

	| late |
	agentAnswer ifNil: [ ^ nil ].
	late := (agentAnswer at: 'late' ifAbsent: [ Dictionary new ])
		        at: aTracedFrame frameId printString
		        ifAbsent: [ ^ nil ].
	^ self valueFromAgent:
		  (late at: aPendingAssignment expression ifAbsent: [ nil ])
]

{ #category : 'frames' }
DAPTraceCollector >> leaveFrameReturningTo: aFrameOrNil depth: aDepth via: aString [
	"Pop the top of the shadow stack and trace the end of its call. The value returned is
	 known only for a normal return to the frame where the debuggee is now suspended."

	| record via entry |
	record := frames removeLast.
	via := aString.
	"a generator which yielded to a Python caller is suspended, not finished: it keeps its
	 state (loops, pending bindings) until it is resumed"
	(via = 'return' and: [
		 (record hasYieldedAtStep: stepCount) and: [
			 (self agentReturnedValueOf: record) isNil ] ]) ifTrue: [ via := 'yield' ].
	via = 'yield'
		ifTrue: [ suspendedGenerators add: record ]
		ifFalse: [ self closeFrame: record returningTo: aFrameOrNil via: via ].
	record callId ifNil: [ ^ self ].
	entry := self newTrace: 'return' in: record.
	entry
		at: 'method_name' put: record name;
		at: 'receiver' put: record receiver;
		at: 'via' put: via;
		at: 'executed_code'
		put: (self executedCodeAt: record file line: record lastLine);
		at: 'depth' put: record depth;
		at: 'return_value' put: (via = 'yield'
				 ifTrue: [ record lastYield ]
				 ifFalse: [
					 (via = 'return' and: [ aFrameOrNil notNil ])
						 ifTrue: [
						 self returnValueOf: record inFrame: aFrameOrNil depth: aDepth ]
						 ifFalse: [ nil ] ]).
	self addTrace: entry
]

{ #category : 'accessing' }
DAPTraceCollector >> maxSteps: aNumber [
	"Stop the collection after aNumber steps (nil: no limit)"

	maxSteps := aNumber
]

{ #category : 'native calls' }
DAPTraceCollector >> nativeCallsFromAgent [
	"Answer the native calls collected by the agent since the previous stop, with their depth
	 converted to the depth of the adapter stack. The agent counted its depths like the
	 adapter, up to a constant: calibrated on the frame where it was installed. Not on the
	 current stop: after a return, the adapter shows the caller while the callee is still on
	 the stack."

	| offset |
	(agentAnswer isNil or: [ agentNativeCalls not ]) ifTrue: [
		^ OrderedCollection new ].
	offset := nativeBaseDepth - (agentAnswer at: 'depth').
	^ ((agentAnswer at: 'calls' ifAbsent: [ #(  ) ]) collect: [ :each |
		   each
			   at: 'depth' put: (each at: 'depth') + offset;
			   yourself ]) asOrderedCollection
]

{ #category : 'assignments' }
DAPTraceCollector >> newPendingFor: aTarget kind: aKind construct: aSourceConstruct in: aTracedFrame frame: aFrame [
	"The old value is read now, before the statement runs; the new value will be read in the
	 same frame once the statement completed (see recordPending:of:frameGone:inFrame:).
	 Nothing is stored in the debuggee."

	| frameId pending base |
	frameId := aFrame at: 'id'.
	base := self baseOf: aTarget.
	pending := PendingAssignment new
		           kind: aKind;
		           sourceConstruct: aSourceConstruct;
		           expression: aTarget;
		           oldValue: (self valueOf: aTarget in: frameId);
		           stackDepth: aTracedFrame depth;
		           lineNumber: aSourceConstruct startLine;
		           endLineNumber: aSourceConstruct headerEnd;
		           filepath: aTracedFrame file;
		           yourself.
	base
		ifNil: [
			pending
				object: nil;
				targetExpression: aTarget ]
		ifNotNil: [
			pending
				object: (self valueOf: base in: frameId);
				targetExpression: (aTarget allButFirst: base size + 1) ].
	^ pending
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

{ #category : 'exceptions' }
DAPTraceCollector >> processException: anInfo at: aFrame in: aTracedFrame [
	"The debuggee stopped on an exception, raised in aTracedFrame or reaching it"

	| line exceptionClass |
	line := aFrame at: 'line'.
	exceptionClass := anInfo at: 'exceptionId' ifAbsent: [ nil ].
	self discardPendingsOf: aTracedFrame.
	aTracedFrame interrupted: true.
	(self isPropagationOf: exceptionClass at: line in: aTracedFrame)
		ifTrue: [
			inFlightException
				at: 'depth' put: aTracedFrame depth;
				at: 'line' put: line ]
		ifFalse: [ self recordRaise: anInfo at: aFrame in: aTracedFrame ].
	aTracedFrame
		lastLine: line;
		markStarted
]

{ #category : 'stepping' }
DAPTraceCollector >> processLine: aFrame in: aTracedFrame reason: aReason exceptionInfo: anInfo [
	"The debuggee stopped in the traced frame aTracedFrame"

	| line |
	line := aFrame at: 'line'.
	exceptionHandledNow := false.
	(self indexForFile: aTracedFrame file) ifNotNil: [ :index |
		(index hasCallAtLine: line) ifTrue: [ nativeDrainNeeded := true ] ].
	aReason = 'exception' ifTrue: [
		^ self processException: anInfo at: aFrame in: aTracedFrame ].
	"back on the line of a call, after its return: not a new line"
	(aTracedFrame hasStarted and: [ line = aTracedFrame lastLine ]) ifTrue: [
		^ self ].
	inFlightException ifNotNil: [
		self checkExceptionHandledAt: line in: aTracedFrame ].
	aTracedFrame interrupted: false.
	self resolvePendingsOf: aTracedFrame atLine: line.
	aReason = 'function breakpoint' ifFalse: [
		self recordLine: aFrame in: aTracedFrame ].
	self registerConstructsAtLine: line of: aTracedFrame frame: aFrame.
	aTracedFrame
		lastLine: line;
		markStarted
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

{ #category : 'assignments' }
DAPTraceCollector >> pushBindingsOf: aSourceConstruct in: aTracedFrame frame: aFrame loop: aLoopConstructOrNil [
	"Loop variables are resolved by the loop decision. The aliases of with and except are
	 bound only if the frame enters their body."

	aSourceConstruct targets do: [ :target |
		aTracedFrame pendingAssignments add: ((self
				  newPendingFor: target
				  kind: #assignment
				  construct: aSourceConstruct
				  in: aTracedFrame
				  frame: aFrame)
				 loopConstruct: aLoopConstructOrNil;
				 bodyConstruct: (aSourceConstruct kind = #assignment
						  ifTrue: [ nil ]
						  ifFalse: [ aSourceConstruct ]);
				 yourself) ]
]

{ #category : 'assignments' }
DAPTraceCollector >> pushDeletionsOf: aSourceConstruct in: aTracedFrame frame: aFrame [

	aSourceConstruct targets do: [ :target |
		aTracedFrame pendingAssignments add: (self
				 newPendingFor: target
				 kind: #deletion
				 construct: aSourceConstruct
				 in: aTracedFrame
				 frame: aFrame) ]
]

{ #category : 'agent' }
DAPTraceCollector >> readWithAgent: anExpression in: aFrameId [

	| answer |
	answer := [
	          STONJSON fromString: ((clientDap
			            evaluate: (supportedLanguage agentReadExpressionFor:
					             (STONJSON toString: { anExpression }))
			            frameId: aFrameId
			            context: 'clipboard') at: 'result') ]
		          on: Error
		          do: [ :ex | ^ nil ].
	^ self valueFromAgent: (answer at: anExpression ifAbsent: [ nil ])
]

{ #category : 'frames' }
DAPTraceCollector >> receiverOfFrame: aFrameOrNil [

	| variable |
	aFrameOrNil ifNil: [ ^ nil ].
	variable := (self variablesOfFrame: (aFrameOrNil at: 'id'))
		            detect: [ :each |
		            (each at: 'name') = clientDap backend instanceName ]
		            ifNone: [ ^ nil ].
	^ self hashVariable: variable in: (aFrameOrNil at: 'id')
]

{ #category : 'native calls' }
DAPTraceCollector >> recordAgentEvent: aDictionary [
	"An event recorded by the agent between two stops: a native call (traced), the call of a
	 Python function (its frame is traced by the debugger: only its call site is kept, for the
	 column of its message), a yield of a generator"

	| kind |
	kind := aDictionary at: 'kind' ifAbsent: [ 'native' ].
	kind = 'python' ifTrue: [ ^ pythonCallSites add: aDictionary ].
	kind = 'yield' ifTrue: [ ^ self recordYield: aDictionary ].
	self recordNativeCall: aDictionary.
	(supportedLanguage isOutputCallName: (aDictionary at: 'name')) ifTrue: [
		self recordOutputs ]
]

{ #category : 'decisions' }
DAPTraceCollector >> recordBranch: aSourceConstruct of: aTracedFrame outcome: anObject [

	self addTrace: ((self newTrace: 'branch' in: aTracedFrame)
			 at: 'kind' put: aSourceConstruct kind asString;
			 at: 'condition' put: aSourceConstruct condition;
			 at: 'outcome' put: anObject;
			 at: 'executed_code' put: (self executedCodeOf: aSourceConstruct in: aTracedFrame);
			 at: 'depth' put: aTracedFrame depth;
			 yourself)
]

{ #category : 'frames' }
DAPTraceCollector >> recordCallOf: aTracedFrame frame: aFrame parent: aParentOrNil senderFrame: aSenderFrameOrNil [
	"Trace the call which created aFrame: a message, plus a method if aFrame is traced"

	| frameId arguments callerReceiver sender callSite message |
	frameId := aFrame at: 'id'.
	callerReceiver := nil.
	(agentAnswer notNil and: [
		 agentFrameId = frameId and: [ agentAnswer includesKey: 'receiver' ] ])
		ifTrue: [
			"the receiver of a function is its module (or its class for a static method)"
			| receiver |
			receiver := self valueFromAgent: (agentAnswer at: 'receiver').
			aTracedFrame
				receiver: receiver;
				receiverClassName:
					(receiver ifNotNil: [ receiver at: 'class' ifAbsent: [ nil ] ]).
			arguments := (agentAnswer at: 'args' ifAbsent: [ #(  ) ]) collect: [
				             :pair |
				             Dictionary new
					             at: 'name' put: pair first;
					             at: 'value' put: (self valueFromAgent: pair second);
					             yourself ].
			callerReceiver := self valueFromAgent:
				                  (agentAnswer at: 'caller_receiver' ifAbsent: [ nil ]) ]
		ifFalse: [ arguments := self argumentsAndReceiverOf: aTracedFrame frame: aFrame ].
	sender := aParentOrNil
		          ifNotNil: [ aParentOrNil receiver ]
		          ifNil: [
		          callerReceiver ifNil: [ self receiverOfFrame: aSenderFrameOrNil ] ].

	callSite := self callSiteIn: aParentOrNil senderFrame: aSenderFrameOrNil.
	"the column tells apart the calls of a line, as in f(g(x))"
	(callSite notNil and: [ aParentOrNil notNil ]) ifTrue: [
		(self takeCallSiteColumnOf: aTracedFrame) ifNotNil: [ :column |
			callSite at: 'column' put: column ] ].
	message := self newTrace: 'message' in: aParentOrNil.
	message
		at: 'message_name' put: aTracedFrame name;
		at: 'sender' put: sender;
		at: 'receiver' put: aTracedFrame receiver;
		at: 'args' put: arguments asArray;
		at: 'executed_code' put: callSite;
		at: 'depth' put: aTracedFrame depth.
	aTracedFrame isSkipped ifTrue: [ message at: 'traced' put: false ].
	aTracedFrame isImport ifTrue: [ message at: 'import' put: true ].
	aTracedFrame isResumed ifTrue: [
		message
			at: 'resume' put: true;
			at: 'resumes' put: aTracedFrame firstCallId ].
	self addTrace: message.
	aTracedFrame callId: (message at: 'id').
	"a resumed generator goes on: no new method"
	(aTracedFrame isSkipped or: [ aTracedFrame isResumed ]) ifTrue: [ ^ self ].

	self addTrace: ((self newTrace: 'method' in: aTracedFrame)
			 at: 'sender' put: sender;
			 at: 'receiver' put: aTracedFrame receiver;
			 at: 'method_name' put: aTracedFrame name;
			 at: 'executed_code' put: (self executedCodeForFrame: aFrame);
			 at: 'depth' put: aTracedFrame depth;
			 yourself)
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
DAPTraceCollector >> recordImport: aSourceConstruct of: aTracedFrame [

	self addTrace: ((self newTrace: 'import' in: aTracedFrame)
			 at: 'statement' put: aSourceConstruct condition;
			 at: 'executed_code' put: (self executedCodeOf: aSourceConstruct in: aTracedFrame);
			 at: 'depth' put: aTracedFrame depth;
			 yourself)
]

{ #category : 'traces' }
DAPTraceCollector >> recordLine: aFrame in: aTracedFrame [

	self addTrace: ((self newTrace: 'line' in: aTracedFrame)
			 at: 'executed_code' put: (self executedCodeForFrame: aFrame);
			 at: 'depth' put: aTracedFrame depth;
			 yourself)
]

{ #category : 'decisions' }
DAPTraceCollector >> recordLoopExit: aSourceConstruct of: aTracedFrame reason: aString [

	self addTrace: ((self newTrace: 'loop' in: aTracedFrame)
			 at: 'kind' put: aSourceConstruct kind asString;
			 at: 'event' put: 'exit';
			 at: 'iterations'
			 put: (aTracedFrame loopCountFor: aSourceConstruct);
			 at: 'exit_reason' put: aString;
			 at: 'condition' put: aSourceConstruct condition;
			 at: 'executed_code' put: (self executedCodeOf: aSourceConstruct in: aTracedFrame);
			 at: 'depth' put: aTracedFrame depth;
			 yourself).
	aTracedFrame removeLoop: aSourceConstruct
]

{ #category : 'native calls' }
DAPTraceCollector >> recordNativeCall: aDictionary [
	"Trace a call to native code, collected in the debuggee by the native call collector"

	| caller name receiver arguments message |
	caller := self frameAtDepth: (aDictionary at: 'depth').
	name := aDictionary at: 'name'.
	receiver := self valueFromAgent: (aDictionary at: 'recv' ifAbsent: [ nil ]).
	arguments := (aDictionary at: 'arg0' ifAbsent: [ nil ])
		             ifNil: [ #(  ) ]
		             ifNotNil: [ :value |
			             {
				             (Dictionary new
					              at: 'name' put: 'arg0';
					              at: 'value' put: (self valueFromAgent: value);
					              yourself) } ].
	message := self newTrace: 'message' in: caller.
	"a Python function of a file where the debugger never stops is not native: it is hidden.
	 Neither has a return entry."
	(aDictionary at: 'hidden' ifAbsent: [ false ])
		ifTrue: [
			message
				at: 'hidden' put: true;
				at: 'traced' put: false ]
		ifFalse: [ message at: 'native' put: true ].
	message
		at: 'message_name' put: name;
		at: 'sender' put: (caller ifNotNil: [ caller receiver ]);
		at: 'receiver' put: receiver;
		at: 'args' put: arguments;
		at: 'executed_code' put: ((self
				  executedCodeAt: (aDictionary at: 'file')
				  line: (aDictionary at: 'line'))
				 at: 'column' put: (aDictionary at: 'column' ifAbsent: [ nil ]);
				 yourself);
		at: 'depth' put: (aDictionary at: 'depth') + 1.
	self addTrace: message.

	(supportedLanguage isMutatorName: name) ifFalse: [ ^ self ].
	"the receiver of a builtin function (setattr) is its module: the object is its argument"
	self addTrace: ((self newTrace: 'mutation' in: caller)
			 at: 'object' put: ((receiver notNil and: [
						   (receiver at: 'class' ifAbsent: [ nil ]) ~= 'module' ])
					  ifTrue: [ receiver ]
					  ifFalse: [
						  arguments
							  ifEmpty: [ nil ]
							  ifNotEmpty: [ arguments first at: 'value' ] ]);
			 at: 'method' put: name;
			 at: 'message_id' put: (message at: 'id');
			 at: 'executed_code' put: (message at: 'executed_code');
			 at: 'depth' put: (aDictionary at: 'depth');
			 yourself)
]

{ #category : 'native calls' }
DAPTraceCollector >> recordNativeCalls: aCollection from: aDepth [
	"Trace, in their order, the native calls made at aDepth or deeper, and remove them from aCollection"

	| remaining |
	remaining := OrderedCollection new.
	aCollection do: [ :each |
		(each at: 'depth') >= aDepth
			ifTrue: [ self recordAgentEvent: each ]
			ifFalse: [ remaining add: each ] ].
	aCollection
		removeAll;
		addAll: remaining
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

{ #category : 'assignments' }
DAPTraceCollector >> recordPending: aPendingAssignment of: aTracedFrame frameGone: aBoolean inFrame: aFrameOrNil [
	"The statement binding aPendingAssignment completed. If aTracedFrame is gone (the
	 statement was the last of its function), only an attribute of an object can still be
	 read, from aFrameOrNil: a local variable is not available anymore."

	| frameId newValue entry |
	aPendingAssignment kind = #deletion ifTrue: [
		^ self addTrace: ((self newTrace: 'deletion' in: aTracedFrame)
				   at: 'object' put: aPendingAssignment object;
				   at: 'variable' put: aPendingAssignment targetExpression;
				   at: 'old_value' put: aPendingAssignment oldValue;
				   at: 'executed_code' put: (self executedCodeOfPending: aPendingAssignment);
				   at: 'depth' put: aPendingAssignment stackDepth;
				   yourself) ].

	"read in the frame of the statement, once it completed: at the next line of that frame,
	 or by the agent when the frame returned right after the statement"
	newValue := aBoolean
		            ifTrue: [ self lateValueOf: aPendingAssignment of: aTracedFrame ]
		            ifFalse: [
		            self valueOf: aPendingAssignment expression in: aTracedFrame frameId ].

	entry := self newTrace: 'assignment' in: aTracedFrame.
	entry
		at: 'object' put: aPendingAssignment object;
		at: 'variable' put: aPendingAssignment targetExpression;
		at: 'old_value' put: aPendingAssignment oldValue;
		at: 'new_value' put: newValue;
		at: 'executed_code' put: (self executedCodeOfPending: aPendingAssignment);
		at: 'depth' put: aPendingAssignment stackDepth.
	(aBoolean and: [ newValue isNil ]) ifTrue: [
		entry at: 'new_value_unavailable' put: true ].
	self addTrace: entry
]

{ #category : 'exceptions' }
DAPTraceCollector >> recordRaise: anInfo at: aFrame in: aTracedFrame [

	| entry |
	entry := (self newTrace: 'exception' in: aTracedFrame)
		         at: 'exception_class'
		         put: (anInfo at: 'exceptionId' ifAbsent: [ nil ]);
		         at: 'description'
		         put: (anInfo at: 'description' ifAbsent: [ nil ]);
		         at: 'executed_code' put: (self executedCodeForFrame: aFrame);
		         at: 'depth' put: aTracedFrame depth;
		         yourself.
	inFlightException ifNotNil: [
		entry at: 'during_exception_id' put: (inFlightException at: 'id') ].
	self addTrace: entry.
	inFlightException := Dictionary new
		                     at: 'id' put: (entry at: 'id');
		                     at: 'class' put: (entry at: 'exception_class');
		                     at: 'depth' put: aTracedFrame depth;
		                     at: 'line' put: (aFrame at: 'line');
		                     yourself
]

{ #category : 'exceptions' }
DAPTraceCollector >> recordUncaughtException: anInfo [
	"Nothing caught the exception: the program is about to end. Unwind the shadow stack
	 and let the debuggee run until its end."

	| rawId className |
	rawId := (anInfo at: 'exceptionId' ifAbsent: [ '' ]) asString.
	className := rawId substrings ifEmpty: [ nil ] ifNotEmpty: [ :words | words first ].
	inFlightException ifNil: [
		| entry |
		entry := self addTrace: ((self
				           newTrace: 'exception'
				           in: (frames ifEmpty: [ nil ] ifNotEmpty: [ frames last ]))
				          at: 'exception_class' put: className;
				          at: 'description'
				          put: (anInfo at: 'description' ifAbsent: [ nil ]);
				          at: 'executed_code' put: nil;
				          at: 'depth' put: nil;
				          yourself).
		inFlightException := Dictionary new
			                     at: 'id' put: (entry at: 'id');
			                     at: 'class' put: className;
			                     at: 'depth' put: 0;
			                     at: 'line' put: 0;
			                     yourself ].
	[ frames notEmpty ] whileTrue: [
		self leaveFrameReturningTo: nil depth: 0 via: 'exception' ].
	self addTrace: ((self newTrace: 'exception_uncaught' in: nil)
			 at: 'exception_id' put: (inFlightException at: 'id');
			 at: 'exception_class' put: (inFlightException at: 'class');
			 at: 'description'
			 put: (anInfo at: 'description' ifAbsent: [ nil ]);
			 yourself).
	finishing := true
]

{ #category : 'generators' }
DAPTraceCollector >> recordYield: aDictionary [

	| frameId generator value |
	frameId := aDictionary at: 'frame'.
	generator := frames
		             detect: [ :each | each frameId printString = frameId ]
		             ifNone: [ self frameAtDepth: (aDictionary at: 'depth') ].
	value := self valueFromAgent: (aDictionary at: 'value' ifAbsent: [ nil ]).
	generator ifNotNil: [ generator yielded: value atStep: stepCount ].
	self addTrace: ((self newTrace: 'yield' in: generator)
			 at: 'value' put: value;
			 at: 'executed_code' put: ((self
					   executedCodeAt: (aDictionary at: 'file')
					   line: (aDictionary at: 'line'))
					  at: 'column' put: (aDictionary at: 'column' ifAbsent: [ nil ]);
					  yourself);
			 at: 'depth' put: (aDictionary at: 'depth');
			 yourself)
]

{ #category : 'stepping' }
DAPTraceCollector >> registerConstructsAtLine: aLine of: aTracedFrame frame: aFrame [
	"Note what the line about to be executed will decide or bind"

	| index constructs |
	index := self indexForFile: aTracedFrame file.
	constructs := (index isNil or: [
		               supportedLanguage isExpressionFrameName: aTracedFrame name ])
		              ifTrue: [ #(  ) ]
		              ifFalse: [ index constructsAtLine: aLine ].
	aTracedFrame lastConstructs: constructs.
	constructs do: [ :each |
		each isDecision ifTrue: [ aTracedFrame pendingDecision: each ].
		(each kind = #import and: [ (self isInProgress: each in: aTracedFrame) not ])
			ifTrue: [ self recordImport: each of: aTracedFrame ].
		(withAssignments and: [ (self isInProgress: each in: aTracedFrame) not ]) ifTrue: [
			each isBinding ifTrue: [
				self
					pushBindingsOf: each
					in: aTracedFrame
					frame: aFrame
					loop: nil ].
			each kind = #for ifTrue: [
				self
					pushBindingsOf: each
					in: aTracedFrame
					frame: aFrame
					loop: each ].
			each kind = #delete ifTrue: [
				self pushDeletionsOf: each in: aTracedFrame frame: aFrame ] ] ]
]

{ #category : 'decisions' }
DAPTraceCollector >> resolveDecision: aSourceConstruct of: aTracedFrame atLine: aLineOrNil [
	"aLineOrNil is the next line executed by the frame after the header of aSourceConstruct,
	 nil if the frame returned"

	aSourceConstruct isLoop ifTrue: [
		^ self resolveLoop: aSourceConstruct of: aTracedFrame atLine: aLineOrNil ].
	aSourceConstruct kind = #match ifTrue: [
		^ self resolveMatch: aSourceConstruct of: aTracedFrame atLine: aLineOrNil ].
	self
		recordBranch: aSourceConstruct
		of: aTracedFrame
		outcome: (aSourceConstruct isSingleLine
				 ifTrue: [ 'unknown' ]
				 ifFalse: [
					 aLineOrNil notNil and: [
						 aSourceConstruct bodyIncludesLine: aLineOrNil ] ])
]

{ #category : 'decisions' }
DAPTraceCollector >> resolveLoop: aSourceConstruct of: aTracedFrame atLine: aLineOrNil [

	| iterates |
	aSourceConstruct isSingleLine ifTrue: [
		aTracedFrame pendingAssignments removeAllSuchThat: [ :each |
			each loopConstruct == aSourceConstruct ].
		^ self
			  recordLoopExit: aSourceConstruct
			  of: aTracedFrame
			  reason: 'unknown' ].
	iterates := aLineOrNil notNil and: [
		            aSourceConstruct bodyIncludesLine: aLineOrNil ].
	iterates ifFalse: [
		aTracedFrame pendingAssignments removeAllSuchThat: [ :each |
			each loopConstruct == aSourceConstruct ].
		^ self
			  recordLoopExit: aSourceConstruct
			  of: aTracedFrame
			  reason: (aSourceConstruct kind = #for
					   ifTrue: [ 'exhausted' ]
					   ifFalse: [ 'condition' ]) ].

	self addTrace: ((self newTrace: 'loop' in: aTracedFrame)
			 at: 'kind' put: aSourceConstruct kind asString;
			 at: 'event' put: 'iteration';
			 at: 'iteration' put: (aTracedFrame incrementLoop: aSourceConstruct);
			 at: 'condition' put: aSourceConstruct condition;
			 at: 'executed_code' put: (self executedCodeOf: aSourceConstruct in: aTracedFrame);
			 at: 'depth' put: aTracedFrame depth;
			 yourself).
	"the loop variables are bound at each iteration"
	(aTracedFrame pendingAssignments select: [ :each |
		 each loopConstruct == aSourceConstruct ]) do: [ :pending |
		aTracedFrame pendingAssignments remove: pending.
		self
			recordPending: pending
			of: aTracedFrame
			frameGone: false
			inFrame: nil ]
]

{ #category : 'decisions' }
DAPTraceCollector >> resolveMatch: aSourceConstruct of: aTracedFrame atLine: aLineOrNil [

	| index |
	index := aLineOrNil
		         ifNil: [ 0 ]
		         ifNotNil: [
			         aSourceConstruct alternatives findFirst: [ :case |
				         case bodyIncludesLine: aLineOrNil ] ].
	self addTrace: ((self newTrace: 'branch' in: aTracedFrame)
			 at: 'kind' put: 'match';
			 at: 'condition' put: aSourceConstruct condition;
			 at: 'outcome' put: (index = 0
					  ifTrue: [ false ]
					  ifFalse: [ index ]);
			 at: 'pattern' put: (index = 0
					  ifTrue: [ nil ]
					  ifFalse: [ (aSourceConstruct alternatives at: index) condition ]);
			 at: 'executed_code' put: (self executedCodeOf: aSourceConstruct in: aTracedFrame);
			 at: 'depth' put: aTracedFrame depth;
			 yourself)
]

{ #category : 'stepping' }
DAPTraceCollector >> resolvePendingsOf: aTracedFrame atLine: aLine [
	"aTracedFrame executes aLine, a new line: what its previous line was waiting for is known"

	"1. the bindings of the previous statement"
	aTracedFrame pendingAssignments copy do: [ :pending |
		(pending loopConstruct isNil and: [ pending isDoneAtLine: aLine ])
			ifTrue: [
				aTracedFrame pendingAssignments remove: pending.
				(pending isBoundAtLine: aLine) ifTrue: [
					self
						recordPending: pending
						of: aTracedFrame
						frameGone: false
						inFrame: nil ] ] ].

	"2. the condition or the loop header of the previous line"
	aTracedFrame pendingDecision ifNotNil: [ :decision |
		(self isDecision: decision stillPendingAt: aLine) ifFalse: [
			aTracedFrame pendingDecision: nil.
			self resolveDecision: decision of: aTracedFrame atLine: aLine ] ].

	"3. the loops left without going through their header"
	aTracedFrame activeLoops reverse do: [ :each |
		(each key loopIncludesLine: aLine) ifFalse: [
			self
				recordLoopExit: each key
				of: aTracedFrame
				reason: (aTracedFrame lastLineWasBreak
						 ifTrue: [ 'break' ]
						 ifFalse: [
							 exceptionHandledNow
								 ifTrue: [ 'exception' ]
								 ifFalse: [ 'jump' ] ]) ] ]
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

{ #category : 'frames' }
DAPTraceCollector >> returnValueOf: aTracedFrame inFrame: aFrame depth: aDepth [
	"The agent reads the value when the frame returns. Otherwise, the adapter exposes it in
	 its caller (debugpy showReturnValue), so only for a return to the current frame."

	| variable |
	(agentAnswer notNil and: [
		 (agentAnswer at: 'tracks_returns' ifAbsent: [ false ]) == true ])
		ifTrue: [
			^ self valueFromAgent: ((agentAnswer at: 'returned') at: aTracedFrame frameId printString ifAbsent: [ nil ]) ].
	aTracedFrame depth = (aDepth + 1) ifFalse: [ ^ nil ].
	(agentAnswer notNil and: [ agentFrameId = (aFrame at: 'id') ]) ifTrue: [
		(agentAnswer at: 'returns' ifAbsent: [ nil ]) ifNotNil: [ :returns |
			variable := supportedLanguage
				            returnValueVariableIn: (returns keys collect: [ :key |
						             Dictionary new
							             at: 'name' put: '(return) ' , key;
							             at: 'key' put: key;
							             yourself ])
				            forFrameNamed: aTracedFrame name
				            receiverClass: aTracedFrame receiverClassName.
			^ variable ifNotNil: [
				  self valueFromAgent: (returns at: (variable at: 'key')) ] ] ].
	variable := supportedLanguage
		            returnValueVariableIn: (self variablesOfFrame: (aFrame at: 'id'))
		            forFrameNamed: aTracedFrame name
		            receiverClass: aTracedFrame receiverClassName.
	^ variable ifNotNil: [ self hashVariable: variable in: (aFrame at: 'id') ]
]

{ #category : 'frames' }
DAPTraceCollector >> shouldSkipFrame: aFrame [
	"Answer true if the frame aFrame is outside the trace scope"

	| path |
	path := aFrame at: 'source' at: 'path' ifAbsent: [ ^ true ].
	^ supportedLanguage shouldSkipForPath: path inProject: projectPath fullName
]

{ #category : 'frames' }
DAPTraceCollector >> shouldTraceCallOf: aTracedFrame parent: aParentOrNil [

	aTracedFrame isOuter ifTrue: [ ^ false ].
	"the root of the trace"
	aParentOrNil ifNil: [ ^ started not ].
	^ aParentOrNil isSkipped not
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

{ #category : 'generators' }
DAPTraceCollector >> suspendedGeneratorResumedBy: aFrame [
	"Answer the suspended generator frame that aFrame resumes, as told by the agent, nil if
	 aFrame is a new frame"

	| previous |
	(agentAnswer notNil and: [ agentFrameId = (aFrame at: 'id') ]) ifFalse: [
		^ nil ].
	previous := agentAnswer at: 'resumed_from' ifAbsent: [ ^ nil ].
	^ suspendedGenerators
		  detect: [ :each | each frameId printString = previous ]
		  ifFound: [ :each |
			  suspendedGenerators remove: each.
			  each ]
		  ifNone: [ nil ]
]

{ #category : 'stepping' }
DAPTraceCollector >> synchronizeFramesWith: aFrame depth: aDepth reason: aReason [
	"Align the shadow stack with the debuggee, suspended in aFrame at aDepth: trace the
	 returns of the frames left since the previous stop, interleaved with the native calls
	 made in them, then the calls of the new frames."

	| natives via |
	natives := self nativeCallsFromAgent.
	via := (inFlightException notNil or: [ aReason = 'exception' ])
		       ifTrue: [ 'exception' ]
		       ifFalse: [ 'return' ].
	[ frames notEmpty and: [ frames last depth > aDepth ] ] whileTrue: [
		self recordNativeCalls: natives from: frames last depth.
		self leaveFrameReturningTo: aFrame depth: aDepth via: via ].
	(frames notEmpty and: [
		 frames last depth = aDepth and: [
			 frames last frameId ~= (aFrame at: 'id') ] ]) ifTrue: [
		self recordNativeCalls: natives from: aDepth.
		self leaveFrameReturningTo: nil depth: aDepth via: via ].
	self recordNativeCalls: natives from: 0.
	(frames isEmpty or: [ frames last depth < aDepth ]) ifTrue: [
		self enterFramesUpTo: aFrame depth: aDepth ]
]

{ #category : 'native calls' }
DAPTraceCollector >> takeCallSiteColumnOf: aTracedFrame [
	"The column of the call which created aTracedFrame, noted by the agent in its caller"

	| site |
	site := pythonCallSites reverse
		        detect: [ :each |
			        (each at: 'depth') = (aTracedFrame depth - 1) and: [
				        (each at: 'name' ifAbsent: [ nil ]) = aTracedFrame name ] ]
		        ifNone: [ ^ nil ].
	pythonCallSites remove: site.
	^ site at: 'column' ifAbsent: [ nil ]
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

{ #category : 'agent' }
DAPTraceCollector >> valueFromAgent: aDictionary [
	"The agent describes a value as {class, hash, value}, {missing: true} when it has no value
	 (yet), {unreadable: reason} when reading it would have run user code"

	aDictionary ifNil: [ ^ nil ].
	(aDictionary at: 'missing' ifAbsent: [ false ]) == true ifTrue: [ ^ nil ].
	^ aDictionary
]

{ #category : 'agent' }
DAPTraceCollector >> valueOf: anExpression in: aFrameId [
	"Answer the description {class, hash, value} of the value of anExpression in the frame
	 aFrameId, nil if it has no value. The agent reads it without running any user code;
	 without agent it is evaluated through the adapter."

	(agentAnswer notNil and: [ agentFrameId = aFrameId ]) ifTrue: [
		(agentAnswer at: 'reads' ifAbsent: [ Dictionary new ])
			at: anExpression
			ifPresent: [ :read | ^ self valueFromAgent: read ] ].
	agentEnabled ifTrue: [ ^ self readWithAgent: anExpression in: aFrameId ].
	^ self hashExpression: anExpression in: aFrameId
]

{ #category : 'frames' }
DAPTraceCollector >> variablesOfFrame: aFrameId [
	"Answer the local variables of a frame, read once per stop"

	^ stopCache at: aFrameId ifAbsentPut: [
		  [
		  | scopes |
		  scopes := clientDap scopesForFrame: aFrameId.
		  scopes
			  ifEmpty: [ #(  ) ]
			  ifNotEmpty: [
			  clientDap variablesForReference:
				  (scopes first at: 'variablesReference') ] ]
			  on: RequestFailedError
			  do: [ :ex | #(  ) ] ]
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
