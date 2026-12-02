"
I represent the Python language within the trace collection framework.

I implement the language-specific services required by SupportedLanguage
by:
- launching a Python debug adapter,
- creating a DAP client configured with the Python backend,
- preparing the execution of a Python script for trace collection.

Instances of this class are typically used by TraceCollector to obtain
execution traces from Python programs.
"
Class {
	#name : 'PythonLanguage',
	#superclass : 'SupportedLanguage',
	#classInstVars : [
		'useAgent'
	],
	#category : 'StackCollector',
	#package : 'StackCollector'
}

{ #category : 'accessing - debugger' }
PythonLanguage class >> agentInstallExpressionForProject: aProjectPath [
	"The agent (scripts/d3_agent.py) is executed with exec, in a fresh namespace, so that it
	 adds no variable to the frame where it is evaluated; its code is passed in base64 to
	 avoid any quoting problem. Compiled as '<d3-agent>', it is never stepped into and it
	 ignores itself. It registers itself as sys.modules['_d3_agent']."

	| source |
	source := self agentSource ifNil: [ ^ nil ].
	^ '(lambda ns: (__import__("builtins").exec(__import__("builtins").compile(__import__("base64").b64decode("'
	  , source utf8Encoded base64Encoded
	  , '").decode("utf-8"), "<d3-agent>", "exec"), ns), ns["install"]('
	  , (STONJSON toString: aProjectPath asString) , ', '
	  , (STONJSON toString: self traceScope asString)
	  , '))[1])({"__name__": "_d3_agent_impl"})'
]

{ #category : 'accessing - debugger' }
PythonLanguage class >> agentReadExpressionFor: aJSONArrayOfExpressions [

	^ '__import__("sys").modules["_d3_agent"].read_all(locals(), globals(), '
	  , (STONJSON toString: aJSONArrayOfExpressions) , ')'
]

{ #category : 'accessing - debugger' }
PythonLanguage class >> agentSource [
	"The source of the agent, scripts/d3_agent.py of the D3-StackCollector repository,
	 nil if it cannot be found"

	| file |
	self useAgent ifFalse: [ ^ nil ].
	file := self agentSourceFile.
	^ (file notNil and: [ file exists ]) ifTrue: [ file contents ]
]

{ #category : 'accessing - debugger' }
PythonLanguage class >> agentSourceFile [

	| repository |
	repository := (Smalltalk globals at: #IceRepository ifAbsent: [ nil ])
		              ifNotNil: [ :class |
			              class registry
				              detect: [ :each | each name = 'D3-StackCollector' ]
				              ifNone: [ nil ] ].
	(repository notNil and: [ repository location notNil ]) ifTrue: [
		^ repository location / 'scripts' / 'd3_agent.py' ].
	^ FileLocator imageDirectory
	  / 'pharo-local/iceberg/Divergence-Driven-Debugging/D3-StackCollector/scripts/d3_agent.py'
]

{ #category : 'accessing - debugger' }
PythonLanguage class >> agentStepExpressionFor: aJSONRequest [

	^ '__import__("sys").modules["_d3_agent"].step(locals(), globals(), '
	  , (STONJSON toString: aJSONRequest) , ')'
]

{ #category : 'accessing - source' }
PythonLanguage class >> aliasTargetsOf: aNode in: aSourceCodeIndex [
	"Answer the names bound by the 'as' clauses of a with statement or an except clause,
	 without looking into its body."

	| targets |
	targets := OrderedCollection new.
	self collectAliasTargetsOf: aNode in: aSourceCodeIndex into: targets.
	^ targets asArray
]

{ #category : 'accessing' }
PythonLanguage class >> assignmentTargetNodeFor: aNode [
	"Answer the AST node corresponding to the assignment target of the given assignment node.
	Answer nil if the assignment node has no target."

	^ aNode nodeChildByFieldName: 'left'
]

{ #category : 'accessing - source' }
PythonLanguage class >> callNodeTypes [

	^ #( 'call' )
]

{ #category : 'accessing - source' }
PythonLanguage class >> collectAliasTargetsOf: aNode in: aSourceCodeIndex into: aCollection [

	aNode type = 'block' ifTrue: [ ^ self ].
	aNode type = 'as_pattern_target' ifTrue: [
		^ aCollection addAll: (aSourceCodeIndex targetsOf: aNode) ].
	aNode namedChildren do: [ :each |
		self collectAliasTargetsOf: each in: aSourceCodeIndex into: aCollection ]
]

{ #category : 'actions' }
PythonLanguage class >> createClientForProject: aProjectPath withEntryPoint: aFilePath atPort: aNumber [


	| builder arguments |
	arguments := Dictionary new
		             at: 'program' put: aFilePath;
		             at: 'justMyCode' put: self justMyCode;
		             at: 'showReturnValue' put: self agentSource isNil;
		             yourself.

	builder := DAPClientBuilder newSindarinClient
		           port: aNumber;
		           adapterID: 'python';
		           backend: DAPBackendPython new;
		           yourself.

	(self entryFunctionNameFor: aFilePath)
		ifNotNil: [ :functionName | builder functionBreakpoint: functionName ]
		ifNil: [ arguments at: 'stopOnEntry' put: true ].

	builder arguments: arguments.

	^ builder startClientSession
]

{ #category : 'accessing' }
PythonLanguage class >> entryFunctionNameFor: aFilePath [

	| reference |
	reference := aFilePath asFileReference.
	reference exists ifFalse: [ ^ nil ].

	^ (reference contents lines anySatisfy: [ :line |
			   (line beginsWith: 'def main(') or: [
				   line beginsWith: 'async def main(' ] ]) ifTrue: [ 'main' ]
]

{ #category : 'accessing - debugger' }
PythonLanguage class >> exceptionBreakpointFilters [
	"debugpy: 'raised' suspends where an exception is raised and in each frame it goes
	 through, 'uncaught' once more, with breakMode 'unhandled', when nothing catches it."

	^ #( 'raised' 'uncaught' )
]

{ #category : 'testing' }
PythonLanguage class >> isAssignmentNode: aNode [
	"Answer whether or not aNode an assignment for the target language."

	^ #( 'assignment' 'augmented_assignment' ) includes: aNode type
]

{ #category : 'testing' }
PythonLanguage class >> isExpressionFrameName: aString [
	"<genexpr>, <lambda>, <listcomp>... hold no statement: the constructs of their line
	 belong to the enclosing function"

	^ (aString beginsWith: '<') and: [ (self isModuleFrameName: aString) not ]
]

{ #category : 'testing' }
PythonLanguage class >> isModuleFrameName: aString [

	^ aString = '<module>'
]

{ #category : 'testing' }
PythonLanguage class >> isOutputCallName: aString [

	| shortName |
	shortName := (aString includes: $.)
		             ifTrue: [ aString copyAfterLast: $. ]
		             ifFalse: [ aString ].
	^ #( 'print' 'write' 'writelines' ) includes: shortName
]

{ #category : 'testing' }
PythonLanguage class >> isTerminalTargetNode: aNode [
	"Answer whether or not aNode an assignment for the target language."

	^ #( 'identifier' 'attribute' 'subscript' ) includes: aNode type
]

{ #category : 'accessing' }
PythonLanguage class >> justMyCode [


	^ false
]

{ #category : 'accessing' }
PythonLanguage class >> languageToParse [
	"Return a TSLanguage"

	^ TSLanguage python
]

{ #category : 'actions' }
PythonLanguage class >> launchAdapterAtPort: aNumber onProject: aProjectPath [
	"Start the python adapter configured to accept connections at port aNumber and on project at aProjectPath."

	AdapterLauncher launchPythonAdapterAtPort: aNumber onProject: aProjectPath
]

{ #category : 'accessing - source' }
PythonLanguage class >> matchConstructFor: aNode in: aSourceCodeIndex [

	| construct body |
	construct := aSourceCodeIndex newConstruct: #match for: aNode.
	construct condition:
		(aSourceCodeIndex textOf: (aSourceCodeIndex field: 'subject' of: aNode)).
	body := aSourceCodeIndex field: 'body' of: aNode.
	body ifNil: [ ^ construct ].
	aSourceCodeIndex body: body of: construct.
	construct alternatives:
		((body namedChildren select: [ :each | each type = 'case_clause' ])
			 collect: [ :clause |
				 | case |
				 case := aSourceCodeIndex newConstruct: #case for: clause.
				 case condition:
					 (aSourceCodeIndex textOf: clause namedChildren first).
				 aSourceCodeIndex
					 body: (aSourceCodeIndex field: 'consequence' of: clause)
					 of: case ]).
	^ construct
]

{ #category : 'accessing - debugger' }
PythonLanguage class >> mutatorMethodNames [

	^ #( 'append' 'extend' 'insert' 'remove' 'pop' 'clear' 'sort' 'reverse'
	     'update' 'setdefault' 'popitem' 'add' 'discard' 'difference_update'
	     'intersection_update' 'symmetric_difference_update' 'appendleft'
	     'extendleft' 'popleft' 'rotate' '__setitem__' '__delitem__'
	     'setattr' 'delattr' )
]

{ #category : 'accessing - debugger' }
PythonLanguage class >> returnValueVariableIn: aCollectionOfVariables forFrameNamed: aFrameName receiverClass: aClassName [
	"With showReturnValue, debugpy adds to the caller locals a variable
	 '(return) <qualified name>' per function that returned to it, e.g. '(return) Cart.total'.
	 They accumulate: pick the one of aFrameName, preferring aClassName.aFrameName."

	| prefix candidates |
	prefix := '(return) '.
	candidates := aCollectionOfVariables select: [ :each |
		              | name qualifiedName |
		              name := each at: 'name' ifAbsent: [ '' ].
		              (name beginsWith: prefix) and: [
			              qualifiedName := name allButFirst: prefix size.
			              qualifiedName = aFrameName or: [
				              qualifiedName endsWith: '.' , aFrameName ] ] ].
	candidates ifEmpty: [ ^ nil ].
	aClassName ifNotNil: [
		candidates
			detect: [ :each |
			(each at: 'name') = (prefix , aClassName , '.' , aFrameName) ]
			ifFound: [ :each | ^ each ] ].
	^ candidates first
]

{ #category : 'asserting' }
PythonLanguage class >> shouldSkipForPath: aPath [
	"Answer true if aPath should be ignored when collecting traces."

	^ aPath includesSubstring: 'runpy.py'
]

{ #category : 'asserting' }
PythonLanguage class >> shouldSkipForPath: aPath inProject: aProjectPath [

	| path project |
	path := aPath asString.

	"runpy is the module launcher of the adapter, never interesting"
	(path includesSubstring: 'runpy.py') ifTrue: [ ^ true ].

	self traceScope = #everything ifTrue: [ ^ false ].

	"the files of the project itself are always traced"
	project := aProjectPath asString.
	((path beginsWith: project) and: [
		 (path includesSubstring: 'site-packages') not ]) ifTrue: [ ^ false ].

	self traceScope = #project ifTrue: [ ^ true ].

	"#projectAndLibraries: third party packages yes, standard library no"
	^ (path includesSubstring: 'site-packages') not and: [
		  (path includesSubstring: 'dist-packages') not ]
]

{ #category : 'accessing - source' }
PythonLanguage class >> sourceConstructFor: aNode in: anIndex [
	"Map the tree-sitter-python node types to SourceConstruct kinds."

	| type construct |
	type := aNode type.
	(#( 'if_statement' 'elif_clause' ) includes: type) ifTrue: [
		construct := anIndex
			             newConstruct: (type = 'if_statement'
					              ifTrue: [ #if ]
					              ifFalse: [ #elif ])
			             for: aNode.
		construct condition:
			(anIndex textOf: (anIndex field: 'condition' of: aNode)).
		^ anIndex body: (anIndex field: 'consequence' of: aNode) of: construct ].

	(#( 'for_statement' 'while_statement' ) includes: type) ifTrue: [
		| isFor |
		isFor := type = 'for_statement'.
		construct := anIndex
			             newConstruct: (isFor
					              ifTrue: [ #for ]
					              ifFalse: [ #while ])
			             for: aNode.
		construct condition: (anIndex textOf: (anIndex
					  field: (isFor
							   ifTrue: [ 'right' ]
							   ifFalse: [ 'condition' ])
					  of: aNode)).
		isFor ifTrue: [
			construct targets:
				(anIndex targetsOf: (anIndex field: 'left' of: aNode)) ].
		anIndex else: (anIndex field: 'alternative' of: aNode) of: construct.
		^ anIndex body: (anIndex field: 'body' of: aNode) of: construct ].

	type = 'match_statement' ifTrue: [
		^ self matchConstructFor: aNode in: anIndex ].

	(#( 'except_clause' 'with_statement' ) includes: type) ifTrue: [
		construct := anIndex
			             newConstruct: (type = 'except_clause'
					              ifTrue: [ #except ]
					              ifFalse: [ #with ])
			             for: aNode.
		construct targets: (self aliasTargetsOf: aNode in: anIndex).
		^ anIndex body: (anIndex blockOf: aNode) of: construct ].

	type = 'finally_clause' ifTrue: [
		^ anIndex
			  body: (anIndex blockOf: aNode)
			  of: (anIndex newConstruct: #finally for: aNode) ].

	type = 'named_expression' ifTrue: [
		^ (anIndex newConstruct: #assignment for: aNode)
			  targets: (anIndex targetsOf: (anIndex field: 'name' of: aNode));
			  yourself ].

	type = 'delete_statement' ifTrue: [
		^ (anIndex newConstruct: #delete for: aNode)
			  targets: (anIndex targetsOf: aNode);
			  yourself ].

	(#( 'import_statement' 'import_from_statement' 'future_import_statement' )
		 includes: type) ifTrue: [
		^ (anIndex newConstruct: #import for: aNode)
			  condition: (anIndex textOf: aNode);
			  yourself ].

	type = 'break_statement' ifTrue: [
		^ anIndex newConstruct: #break for: aNode ].
	type = 'continue_statement' ifTrue: [
		^ anIndex newConstruct: #continue for: aNode ].
	^ nil
]

{ #category : 'accessing' }
PythonLanguage class >> traceScope [

	^ #projectAndLibraries
]

{ #category : 'settings' }
PythonLanguage class >> useAgent [
	"true (default): the agent scripts/d3_agent.py is injected in the debuggee.
	 false: the trace is collected through the DAP requests only."

	^ useAgent ifNil: [ true ]
]

{ #category : 'settings' }
PythonLanguage class >> useAgent: aBoolean [

	useAgent := aBoolean
]
