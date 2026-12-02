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

{ #category : 'testing' }
SupportedLanguage class >> isAssignmentNode: aNode [
	"Answer whether or not aNode an assignment for the target language."

	^ self subclassResponsibility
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
