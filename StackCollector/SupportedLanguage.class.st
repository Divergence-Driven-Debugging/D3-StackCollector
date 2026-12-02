"
I represent a programming language supported by the trace collection framework.

My subclasses are responsible for providing the language-specific
configuration required to communicate through the Debug Adapter Protocol (DAP).

Subclasses must implement:
- `launchAdapterAtPort:` to start the appropriate DAP adapter,
- `createClientFor:atPort:` to create and configure a DAP client for a given source file.
"
Class {
	#name : 'SupportedLanguage',
	#superclass : 'Object',
	#category : 'StackCollector',
	#package : 'StackCollector'
}

{ #category : 'accessing - debugger' }
SupportedLanguage class >> agentInstallExpressionForProject: aProjectPath [
	"Answer an expression which, evaluated once in the debuggee (context 'clipboard'),
	 installs an agent reading values, receivers and native calls without running user code,
	 and answers {""native_calls"": boolean, ""depth"": n} as JSON. nil if the language has
	 none: values are then read by evaluating expressions through the adapter.
	 See PythonLanguage and scripts/d3_agent.py."

	^ nil
]

{ #category : 'accessing - debugger' }
SupportedLanguage class >> agentReadExpressionFor: aJSONArrayOfExpressions [
	"Answer an expression asking the agent to read the expressions, see agentInstallExpressionForProject:"

	^ self subclassResponsibility
]

{ #category : 'accessing - debugger' }
SupportedLanguage class >> agentStepExpressionFor: aJSONRequest [
	"Answer an expression sending a request to the agent at a stop, see agentInstallExpressionForProject:"

	^ self subclassResponsibility
]

{ #category : 'accessing' }
SupportedLanguage class >> assignmentTargetNodeFor: aNode [
	"Answer the AST node corresponding to the assignment target of the given assignment node.
	Answer nil if the assignment node has no target."

	^ self subclassResponsibility
]

{ #category : 'accessing - source' }
SupportedLanguage class >> callNodeTypes [
	"Answer the AST node types of a call expression. A line holding one of them may call
	 native code, invisible to the debugger, see agentInstallExpressionForProject:"

	^ #(  )
]

{ #category : 'actions' }
SupportedLanguage class >> createClientForProject: aProjectPath withEntryPoint: aFilePath atPort: aNumber [
	"Create a DAP client configured to debug the source located at aProjectPath with entry point at aFilePath
	through the adapter listening on aNumber.

	Subclasses must provide a language-specific implementation."

	^ self subclassResponsibility
]

{ #category : 'accessing - debugger' }
SupportedLanguage class >> exceptionBreakpointFilters [
	"Answer the exception breakpoint filters (setExceptionBreakpoints request) installed when
	 the collection starts, so that raised exceptions suspend the debuggee.
	 Default: none, exceptions are not traced."

	^ #(  )
]

{ #category : 'testing' }
SupportedLanguage class >> isAssignmentNode: aNode [
	"Answer whether or not aNode an assignment for the target language."

	^ self subclassResponsibility
]

{ #category : 'testing' }
SupportedLanguage class >> isExpressionFrameName: aString [
	"Answer true if a frame named aString runs an expression (lambda, generator expression)
	 rather than a function body: it has no statement of its own."

	^ false
]

{ #category : 'testing' }
SupportedLanguage class >> isModuleFrameName: aString [
	"Answer true if a frame named aString runs the top level code of a module, i.e. an import."

	^ false
]

{ #category : 'testing' }
SupportedLanguage class >> isMutatorName: aString [
	"Answer true if a native call named aString (qualified name, e.g. 'list.append')
	 modifies its receiver."

	| shortName |
	shortName := (aString includes: $.)
		             ifTrue: [ aString copyAfterLast: $. ]
		             ifFalse: [ aString ].
	^ self mutatorMethodNames includes: shortName
]

{ #category : 'testing' }
SupportedLanguage class >> isOutputCallName: aString [
	"Answer true if a native call named aString writes to the output of the program: the
	 outputs received so far are traced right after it."

	^ false
]

{ #category : 'testing' }
SupportedLanguage class >> isTerminalTargetNode: aNode [
	"Answer whether or not aNode an assignment for the target language."

	^ self subclassResponsibility
]

{ #category : 'accessing' }
SupportedLanguage class >> languageToParse [
	"Return the target language, a TSLanguage"

	^ self subclassResponsibility
]

{ #category : 'actions' }
SupportedLanguage class >> launchAdapterAtPort: aNumber onProject: aProjectPath [
	"Start the language-specific DAP adapter configured to accept connections at port aNumber and on project at aProjectPath.

	Subclasses must implement the adapter startup procedure."

	^ self subclassResponsibility
]

{ #category : 'accessing - debugger' }
SupportedLanguage class >> mutatorMethodNames [
	"Answer the names of the native methods which modify their receiver (or their first
	 argument for functions such as setattr). Their calls are traced as mutations."

	^ #(  )
]

{ #category : 'accessing - debugger' }
SupportedLanguage class >> returnValueVariableIn: aCollectionOfVariables forFrameNamed: aFrameName receiverClass: aClassName [
	"Answer the DAP variable holding the value just returned by the frame named aFrameName,
	 among the variables of its caller, or nil if the adapter does not expose it."

	^ nil
]

{ #category : 'asserting' }
SupportedLanguage class >> shouldSkipForPath: aPath [
	"Answer true if aPath should be ignored when collecting traces."

	^ self subclassResponsibility
]

{ #category : 'asserting' }
SupportedLanguage class >> shouldSkipForPath: aPath inProject: aProjectPath [
	"Answer true if the frame whose source file is aPath must be stepped over
	 instead of stepped into, for a collection running on aProjectPath.

	 Default: ignore the project and answer as the one argument version, so that
	 languages which do not override this keep their previous behaviour."

	^ self shouldSkipForPath: aPath
]

{ #category : 'accessing - source' }
SupportedLanguage class >> sourceConstructFor: aNode in: aSourceCodeIndex [
	"Answer a SourceConstruct describing aNode if it is a control flow construct (condition,
	 loop, match, exception handler) or a binding other than a plain assignment (loop
	 variable, with/except alias, deletion, import). Answer nil otherwise.
	 Default: no construct, only plain assignments are detected."

	^ nil
]
