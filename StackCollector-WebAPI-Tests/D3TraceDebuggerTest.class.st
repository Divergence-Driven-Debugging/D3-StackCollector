"
I check the back end of the D3 web API on the traces of `resources/model` and `resources/model-v2`: the pages, the answers of the routes, and the server itself.
"
Class {
	#name : 'D3TraceDebuggerTest',
	#superclass : 'TestCase',
	#instVars : [
		'debugger',
		'server',
		'directory'
	],
	#category : 'StackCollector-WebAPI-Tests',
	#package : 'StackCollector-WebAPI-Tests'
}

{ #category : 'accessing' }
D3TraceDebuggerTest class >> samplesDirectory [
	"The directory resources of the D3-StackCollector repository"

	| repository |
	repository := (Smalltalk globals at: #IceRepository ifAbsent: [ nil ])
		              ifNotNil: [ :class |
			              class registry
				              detect: [ :each | each name = 'D3-StackCollector' ]
				              ifNone: [ nil ] ].
	(repository notNil and: [ repository location notNil ]) ifTrue: [
		^ repository location / 'resources' ].
	^ FileLocator imageDirectory
	  / 'pharo-local/iceberg/Divergence-Driven-Debugging/D3-StackCollector/resources'
]

{ #category : 'running' }
D3TraceDebuggerTest >> get: aPath [

	^ ZnClient new
		  url: 'http://localhost:' , self port printString , '/' , aPath;
		  get;
		  response
]

{ #category : 'running' }
D3TraceDebuggerTest >> port [

	^ 13123
]

{ #category : 'running' }
D3TraceDebuggerTest >> setUp [

	super setUp.
	directory := self class samplesDirectory.
	(directory / 'd3-model-v2.json') exists ifFalse: [
		^ self skip: 'the sample traces are not in ' , directory fullName ].
	debugger := D3TraceDebugger
		            reference: (D3TraceModel fromFile: directory / 'd3-model.json' sourceDir: directory / 'model')
		            modified: (D3TraceModel fromFile: directory / 'd3-model-v2.json' sourceDir: directory / 'model-v2')
]

{ #category : 'running' }
D3TraceDebuggerTest >> tearDown [

	server ifNotNil: [ server stop ].
	super tearDown
]

{ #category : 'tests' }
D3TraceDebuggerTest >> testDebugAnswer [

	| json flow state frame |
	json := STONJSON fromString: (debugger debugConfiguration: nil) toJSON.
	self
		assert: json keys asSet
		equals: #( 'metadata' 'flowDivergences' 'stateDivergences' 'v1' 'v2' 'alignment' ) asSet.
	self assert: ((json at: 'v1') at: 'frames') size equals: 116.
	self assert: ((json at: 'v2') at: 'frames') size equals: 138.
	self assert: ((json at: 'metadata') at: 'pages') equals: (Dictionary new
			 at: 'v1' put: 1; at: 'v2' put: 1; at: 'flowDivergences' put: 1; at: 'stateDivergences' put: 1;
			 yourself).
	frame := ((json at: 'v1') at: 'frames') at: 4.
	self assert: (frame at: 'sourceCode') equals: 'import helper'.
	self assert: (frame at: 'fileName') equals: 'main.py'.
	self assert: (frame at: 'line') equals: 20.
	self assert: (json at: 'flowDivergences') size equals: 3.
	self assert: (json at: 'stateDivergences') size equals: 6.
	state := (json at: 'stateDivergences') first.
	self assert: (state at: 'displayName') equals: 'evens(limit)'.
	self assert: (state at: 'reason') equals: 'other argument'.
	self assert: (state at: 'originalPosition') = 19 description: 'the call, entry 20'.
	self assert: (state at: 'modifiedPosition') equals: 19.
	flow := (json at: 'flowDivergences') detect: [ :each | (each at: 'reason') = '3 iterations instead of 2' ].
	self assert: ((flow at: 'originalPosition') at: 'start') = 79 description: 'the exit of the loop, entry 80'.
	self assert: ((flow at: 'originalPosition') at: 'stop') equals: 79.
	self assert: (((flow at: 'modifiedPosition') at: 'stop') between: 85 and: 100).
	self assert: ((json at: 'flowDivergences') allSatisfy: [ :each |
			 ((each at: 'originalPosition') at: 'stop') >= ((each at: 'originalPosition') at: 'start') ]).
	self assert: ((json at: 'alignment') includes: #( 79 101 )) description: 'the exits of the loop: #80 and #102'.
	self assert: ((json at: 'alignment') includes: #( 3 3 )).
	self assert: ((flow at: 'modifiedPosition') at: 'start') = 84 description: 'the third iteration, entry 85'
]

{ #category : 'tests' }
D3TraceDebuggerTest >> testDivergencePages [
	"The route stack gives the page n of the divergences too, as lists"

	| response |
	debugger pageSize: 2; buildPages.
	self assert: (debugger pageCounts at: 'flowDivergences') equals: 2.
	response := D3DebugResponse new.
	debugger requestFramePagesAt: 2 for: response.
	self assert: response flowDivergences size equals: 1.
	self assert: (response flowDivergences first at: 'id') equals: 3.
	self assert: response stateDivergences isArray.
	self assert: (response stateDivergences collect: [ :each | each at: 'id' ]) asArray equals: #( 3 4 ).
	debugger requestFramePagesAt: 4 for: response.
	self assert: response stateDivergences isArray.
	self assert: response stateDivergences isEmpty
]

{ #category : 'tests' }
D3TraceDebuggerTest >> testFramesForTheFront [
	"Each frame says what it is: the front does not parse the displayName"

	| frames frame |
	frames := (((STONJSON fromString: (debugger debugConfiguration: nil) toJSON) at: 'v1') at: 'frames').
	frame := frames at: 4.
	self assert: (frame at: 'kind') equals: 'import'.
	self assert: (frame at: 'displayName') equals: 'import helper'.
	self assert: (frame at: 'depth') equals: 1.
	self assert: (frame at: 'callId') equals: 1.
	self assert: (frame at: 'inImport') equals: false.
	self assert: (frame at: 'step') isInteger.
	self assert: (frame at: 'column') equals: 5.
	frame := frames at: 6.
	self assert: (frame at: 'kind') equals: 'method'.
	self assert: (frame at: 'depth') equals: 2.
	self assert: (frame at: 'callId') equals: 5.
	self assert: (frame at: 'inImport') equals: true.
	self assert: (frame at: 'fileName') equals: 'helper.py'.
	frame := frames at: 11.
	self assert: (frame at: 'kind') equals: 'message'.
	self assert: (frame at: 'selector') equals: '__init__'.
	self assert: ((frame at: 'receiver') beginsWith: 'Counter()#').
	self assert: (frame at: 'displayName') equals: '__init__ (recv: ' , (frame at: 'receiver') , ')'.
	self assert: (frame at: 'native') equals: false.
	frame := frames at: 14.
	self assert: (frame at: 'kind') equals: 'assignment'.
	self assert: (frame at: 'variable') equals: 'count'.
	self assert: ((frame at: 'object') beginsWith: 'Counter()#').
	self assert: ((frame at: 'value') beginsWith: '0#').
	self assert: (frame at: 'displayName') equals: (frame at: 'object') , '.count := ' , (frame at: 'value').
	frame := frames at: 16.
	self assert: (frame at: 'object') isNil.
	self assert: (frame at: 'displayName') equals: 'counter := ' , (frame at: 'value').
	frame := frames at: 34.
	self assert: (frame at: 'native') equals: true.
	self assert: (frame at: 'displayName') equals: 'list.append (recv: ' , (frame at: 'receiver') , ') [native]'.
	frame := frames at: 42.
	self assert: (frame at: 'kind') equals: 'return'.
	self assert: (frame at: 'via') equals: 'return'.
	self assert: ((frame at: 'value') beginsWith: '0#').
	self assert: (((frames at: 37) at: 'arguments') collect: [ :each | each first ]) asArray equals: #( 'self' 'n' ).
	self assert: ((((frames at: 37) at: 'arguments') at: 2) at: 2) equals: '0#4388348856'.
	self assert: ((frames at: 14) at: 'arguments') isNil.
	self assert: ((frames at: 44) at: 'resumes') equals: 20.
	self assert: ((frames at: 20) at: 'resumes') isNil.
	frame := frames at: 3.
	self assert: (frame at: 'displayName') equals: 'line main.py:20'
]

{ #category : 'tests' }
D3TraceDebuggerTest >> testObjects [

	| json counter |
	json := STONJSON fromString:
		        (debugger objectsConfiguration: (ZnRequest get: '/objects?frame=67&version=modified')) toJSON.
	self assert: json size equals: 1.
	counter := json values first.
	self assert: (counter at: 'className') equals: 'Counter'.
	self assert: (counter at: 'slots') equals: (Dictionary new at: 'count' put: 2; yourself)
]

{ #category : 'tests' }
D3TraceDebuggerTest >> testPagesAreFull [
	"page 1 holds the elements 1 to pageSize, page 2 the next ones..."

	| response ids |
	debugger pageSize: 50; buildPages.
	self assert: (debugger pageCounts at: 'v1') equals: 3.
	self assert: (debugger pageCounts at: 'v2') equals: 3.
	response := D3DebugResponse new.
	debugger requestFramePagesAt: 1 for: response.
	self assert: response v1 size equals: 50.
	self assert: response v1 first id equals: 1.
	debugger requestFramePagesAt: '3' for: response.
	self assert: response v1 size equals: 16.
	self assert: response v1 first id equals: 101.
	self assert: response v2 size equals: 38.
	debugger requestFramePagesAt: 4 for: response.
	self assert: response v1 isEmpty.
	ids := (1 to: 3) flatCollect: [ :page |
		       debugger requestFramePagesAt: page for: response.
		       response v1 collect: [ :each | each id ] ].
	self assert: ids asArray equals: (1 to: 116) asArray
]

{ #category : 'tests' }
D3TraceDebuggerTest >> testPagesOfMoreThanFiveHundredEntries [
	"EchoAPI broke there: copyFrom:to: with negative bounds, and the page under 0"

	| big response |
	big := D3TraceModel fromJsonArray: ((1 to: 1200) collect: [ :id |
			        Dictionary new
				        at: 'id' put: id;
				        at: 'step' put: id;
				        at: 'type' put: 'line';
				        at: 'depth' put: 1;
				        at: 'executed_code' put: (Dictionary new at: 'file' put: 'main.py'; at: 'line' put: id; yourself);
				        yourself ]).
	debugger := D3TraceDebugger reference: big modified: big.
	debugger buildPages.
	self assert: (debugger pageCounts at: 'v1') equals: 3.
	response := D3DebugResponse new.
	#( 1 2 3 ) with: #( 500 500 200 ) do: [ :page :size |
		debugger requestFramePagesAt: page for: response.
		self assert: response v1 size equals: size.
		self assert: response v1 first id equals: page - 1 * 500 + 1 ].
	self
		assert: (((STONJSON fromString: (debugger debugConfiguration: nil) toJSON) at: 'v1') at: 'frames') size
		equals: 500
]

{ #category : 'tests' }
D3TraceDebuggerTest >> testServer [

	| answer |
	server := D3WebAPIServer startOn: self port.
	server debugger: (debugger pageSize: 50; buildPages; yourself).
	answer := ZnClient new
		          url: 'http://localhost:' , self port printString , '/debug';
		          entity: (ZnEntity json: '{"userId": "test", "origin": "v1", "modified": "v2"}');
		          post;
		          response.
	self assert: answer isSuccess.
	self assert: (((STONJSON fromString: answer contents) at: 'v1') at: 'frames') size equals: 50.
	answer := self get: 'stack?page=3'.
	self assert: answer isSuccess.
	self assert: ((((STONJSON fromString: answer contents) at: 'v1') first) at: 'kind') = 'return' description: 'the fields are sent by the route stack too'.
	self assert: ((STONJSON fromString: answer contents) at: 'stateDivergences') isArray description: 'a list, not {""@"": []}'.
	self assert: (((STONJSON fromString: answer contents) at: 'v1') collect: [ :each | each at: 'id' ]) asArray equals: (101 to: 116) asArray.
	answer := self get: 'objects?frame=67&version=reference'.
	self assert: answer isSuccess.
	self assert: (answer contents includesSubstring: '"count" : 2').
	answer := self get: 'symbols?version=modified'.
	self assert: answer isSuccess.
	self assert: (STONJSON fromString: answer contents) notEmpty.
	answer := self get: 'codebase?version=modified'.
	self assert: answer isSuccess.
	self assert: (STONJSON fromString: answer contents) equals: (directory / 'model-v2') fullName
]

{ #category : 'tests' }
D3TraceDebuggerTest >> testSymbolsAndCodebase [

	| symbols |
	symbols := STONJSON fromString: (debugger symbols: (ZnRequest get: '/symbols?version=modified')).
	self assert: ((symbols detect: [ :each | (each at: 'name') = 'add' ]) at: 'count') equals: 3.
	self
		assert: (STONJSON fromString: (debugger requestCodeBaseAt: (ZnRequest get: '/codebase?version=reference')))
		equals: (directory / 'model') fullName
]
