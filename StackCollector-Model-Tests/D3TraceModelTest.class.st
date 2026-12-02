"
I rebuild the model of the trace `resources/d3-model.json` (the trace of `resources/model/main.py`, which has the 16 types of entry) and check the objects, their links and that the model writes the JSON back unchanged.
"
Class {
	#name : 'D3TraceModelTest',
	#superclass : 'TestCase',
	#instVars : [
		'json',
		'model'
	],
	#category : 'StackCollector-Model-Tests',
	#package : 'StackCollector-Model-Tests'
}

{ #category : 'accessing' }
D3TraceModelTest class >> sampleFile [
	"resources/d3-model.json of the D3-StackCollector repository"

	| repository |
	repository := (Smalltalk globals at: #IceRepository ifAbsent: [ nil ])
		              ifNotNil: [ :class |
			              class registry
				              detect: [ :each | each name = 'D3-StackCollector' ]
				              ifNone: [ nil ] ].
	(repository notNil and: [ repository location notNil ]) ifTrue: [
		^ repository location / 'resources' / 'd3-model.json' ].
	^ FileLocator imageDirectory
	  / 'pharo-local/iceberg/Divergence-Driven-Debugging/D3-StackCollector/resources/d3-model.json'
]

{ #category : 'running' }
D3TraceModelTest >> setUp [

	| file |
	super setUp.
	file := self class sampleFile.
	file exists ifFalse: [ ^ self skip: 'the sample trace is not in ' , file fullName ].
	json := file contents.
	model := D3TraceModel fromString: json
]

{ #category : 'tests' }
D3TraceModelTest >> testCallsAreLinked [

	| init |
	init := model traceAt: 11.
	self assert: init selector equals: '__init__'.
	self assert: init call identicalTo: (model traceAt: 1).
	self assert: init method identicalTo: (model traceAt: 12).
	self assert: (model traceAt: 12) call identicalTo: init.
	self assert: init returnTrace identicalTo: (model traceAt: 15).
	self assert: init returnValue isNone.
	self assert: ((model traceAt: 14) callStack collect: [ :each | each id ]) asArray equals: #( 11 1 ).
	self assert: (model traceAt: 14) enclosingSelector equals: '__init__'.
	self assert: (model traceAt: 1) enclosingSelector equals: '<module>'
]

{ #category : 'tests' }
D3TraceModelTest >> testCodebase [
	"As EchoTraceModel: the directory of the project, where the sources are read"

	model := D3TraceModel fromFile: self class sampleFile sourceDir: self class sampleFile parent / 'model'.
	self assert: model codebase equals: (self class sampleFile parent / 'model') fullName.
	self assert: (model traceAt: 4) source equals: 'import helper'
]

{ #category : 'tests' }
D3TraceModelTest >> testDictionariesOfTheCollector [
	"TraceCollector answers dictionaries which may hold symbols"

	| loop |
	model := D3TraceModel fromJsonArray: {
			         (Dictionary new
				          at: 'id' put: 1;
				          at: 'step' put: 0;
				          at: 'type' put: #loop;
				          at: 'kind' put: #for;
				          at: 'event' put: #iteration;
				          at: 'condition' put: 'range(3)';
				          at: 'iteration' put: 1;
				          yourself) }.
	loop := model traceAt: 1.
	self assert: loop class equals: D3LoopTrace.
	self assert: loop construct equals: 'for'.
	self assert: loop event equals: 'iteration'.
	self assert: loop iteration equals: 1
]

{ #category : 'tests' }
D3TraceModelTest >> testEquivalenceAcrossRuns [
	"Another run: the same events and values, with other hashes"

	| other |
	other := D3TraceModel fromString: (json copyReplaceAll: '"hash" : "44' with: '"hash" : "99').
	self deny: (model traceAt: 37) receiver equals: (other traceAt: 37) receiver.
	self assert: ((model traceAt: 37) isEquivalentTo: (other traceAt: 37)).
	self assert: ((model traceAt: 67) isEquivalentTo: (other traceAt: 67)).
	self deny: ((model traceAt: 37) isEquivalentTo: (model traceAt: 64)) description: 'add(0) and add(2)'.
	self assert: ((model traceAt: 37) isSimilarTo: (model traceAt: 64)).
	self deny: ((model traceAt: 27) isEquivalentTo: (model traceAt: 49)) description: 'True then False'
]

{ #category : 'tests' }
D3TraceModelTest >> testEveryTypeHasItsClass [

	| expected |
	expected := Dictionary new
		            at: 'message' put: D3MessageTrace;
		            at: 'method' put: D3MethodTrace;
		            at: 'return' put: D3ReturnTrace;
		            at: 'assignment' put: D3AssignmentTrace;
		            at: 'deletion' put: D3DeletionTrace;
		            at: 'mutation' put: D3MutationTrace;
		            at: 'line' put: D3LineTrace;
		            at: 'branch' put: D3BranchTrace;
		            at: 'loop' put: D3LoopTrace;
		            at: 'yield' put: D3YieldTrace;
		            at: 'import' put: D3ImportTrace;
		            at: 'exception' put: D3ExceptionTrace;
		            at: 'exception_handled' put: D3ExceptionHandledTrace;
		            at: 'exception_uncaught' put: D3ExceptionUncaughtTrace;
		            at: 'output' put: D3OutputTrace;
		            at: 'end' put: D3EndTrace;
		            yourself.
	self assert: model size equals: 116.
	self assert: model countsByKind keys asSet equals: expected keys asSet.
	model traces do: [ :each |
		self assert: each class equals: (expected at: each kind) ].
	self assert: D3TraceEntry classesByType equals: expected
]

{ #category : 'tests' }
D3TraceModelTest >> testExceptions [

	| raised handled uncaught |
	raised := model traceAt: 100.
	self assert: raised exceptionClass equals: 'ValueError'.
	self assert: raised description equals: 'expected'.
	self assert: (model traceAt: 101) via equals: 'exception'.
	handled := model traceAt: 102.
	self assert: handled exception identicalTo: raised.
	uncaught := model traceAt: 111.
	self assert: uncaught exception identicalTo: (model traceAt: 109).
	self assert: uncaught exceptionClass equals: 'KeyError'.
	self assert: model end exitCode equals: 1.
	self assert: model exceptions size equals: 2
]

{ #category : 'tests' }
D3TraceModelTest >> testFromTrace [
	"The result of a TraceCollector: the same dictionaries as the JSON, with no file"

	| live directory |
	directory := (self class sampleFile parent / 'model') fullName.
	live := D3TraceModel fromTrace: model asJsonArray sourceDir: directory.
	self assert: live traces size equals: model traces size.
	self assert: live codebase equals: directory.
	self assert: ((D3DivergenceAnalysis reference: model modified: live)
			 analyse;
			 divergences) isEmpty
]

{ #category : 'tests' }
D3TraceModelTest >> testGenerators [

	| first resume |
	first := model traceAt: 20.
	resume := model traceAt: 44.
	self assert: resume isResume.
	self assert: resume resumes identicalTo: first.
	self assert: resume firstActivation identicalTo: first.
	self assert: (model traceAt: 29) yieldedValue literal equals: 0.
	self assert: (model traceAt: 30) isSuspension.
	self assert: first returnTrace identicalTo: (model traceAt: 30)
]

{ #category : 'tests' }
D3TraceModelTest >> testHistoryOfAnObject [

	| counter history |
	counter := (model traceAt: 11) receiver.
	history := model historyOf: counter.
	self assert: (history includes: (model traceAt: 14)).
	self assert: (history includes: (model traceAt: 16)).
	self assert: (history includes: (model traceAt: 67)).
	self assert: (history allSatisfy: [ :each | each referencedValues includes: counter ]).
	self deny: (history includes: (model traceAt: 20))
]

{ #category : 'tests' }
D3TraceModelTest >> testImports [

	| import module |
	import := model traceAt: 4.
	self assert: import statement equals: 'import helper'.
	module := model traceAt: 5.
	self assert: module isModuleImport.
	self assert: (model traceAt: 6) isInImport.
	self deny: (model traceAt: 2) isInImport
]

{ #category : 'tests' }
D3TraceModelTest >> testLocations [

	| location |
	location := (model traceAt: 4) executedCode.
	self assert: location file equals: 'main.py'.
	self assert: location line equals: 20.
	self assert: location column equals: 5.
	self assert: (model traceAt: 4) printString equals: '#4 import import helper'.
	self assert: (model traceAt: 6) file equals: 'helper.py'
]

{ #category : 'tests' }
D3TraceModelTest >> testMovingForwardAndBackward [
	"next and previous go through every entry, in the order of the trace"

	| entry seen |
	self assert: model first identicalTo: (model traceAt: 1).
	self assert: model first previous isNil.
	self assert: model last identicalTo: model end.
	self assert: model last next isNil.
	self assert: (model traceAt: 11) next identicalTo: (model traceAt: 12).
	self assert: (model traceAt: 12) previous identicalTo: (model traceAt: 11).
	seen := OrderedCollection new.
	entry := model first.
	[ entry notNil ] whileTrue: [
		seen add: entry.
		entry := entry next ].
	self assert: seen asArray equals: model traces asArray.
	entry := model last.
	[ entry previous notNil ] whileTrue: [ entry := entry previous ].
	self assert: entry identicalTo: model first.
	self assert: (model traces allSatisfy: [ :each |
			 each next isNil or: [ each next previous == each ] ])
]

{ #category : 'tests' }
D3TraceModelTest >> testMovingInACall [
	"nextInCall and previousInCall stay in the call, over the calls it made"

	| init |
	init := model traceAt: 11.
	self assert: init nextInCall == (model traceAt: 16) description: 'over __init__'.
	self assert: (model traceAt: 16) previousInCall identicalTo: init.
	self assert: (model traceAt: 12) previousInCall isNil description: 'the start of __init__'.
	self assert: (model traceAt: 15) nextInCall isNil description: 'the end of __init__'.
	self assert: (model traceAt: 13) nextAfterCall == (model traceAt: 16) description: 'out of __init__'.
	self assert: (model traceAt: 13) call == init description: 'back to the start of __init__'.
	self assert: (model traceAt: 1) nextInCall identicalTo: model roots second.
	self assert: model end previousInCall identicalTo: (model roots at: model roots size - 1).
	self assert: (model traceAt: 1) nextAfterCall isNil
]

{ #category : 'tests' }
D3TraceModelTest >> testMovingToTheNearest [

	self
		assert: (model first nextSatisfying: [ :each | each isAssignment ])
		identicalTo: (model traceAt: 14).
	self
		assert: ((model traceAt: 67) previousSatisfying: [ :each |
				 each isMessage and: [ each selector = 'add' ] ])
		identicalTo: (model traceAt: 64).
	self assert: (model first previousSatisfying: [ :each | true ]) isNil.
	self assert: (model last nextSatisfying: [ :each | true ]) isNil
]

{ #category : 'tests' }
D3TraceModelTest >> testNativeCallsAndMutations [

	| append mutation |
	append := model traceAt: 34.
	self assert: append isNative.
	self assert: append method isNil.
	self assert: append receiver text equals: '[0]'.
	mutation := model traceAt: 35.
	self assert: mutation selector equals: 'list.append'.
	self assert: mutation message identicalTo: append.
	self assert: mutation object equals: append receiver
]

{ #category : 'tests' }
D3TraceModelTest >> testObjectsAtAStep [

	| counter |
	counter := (model traceAt: 11) receiver.
	self assert: ((model objectWithOid: counter oid at: 14) at: 'count') literal equals: 0.
	self assert: ((model objectWithOid: counter oid at: 67) at: 'count') literal equals: 2.
	self assert: (model objectWithOid: counter oid at: 13) isNil.
	self assert: (model objectsAt: 116) size equals: 1
]

{ #category : 'tests' }
D3TraceModelTest >> testRoundTrip [

	self assert: model asJsonArray equals: (STONJSON fromString: json).
	self assert: (STONJSON fromString: model asJsonString) equals: (STONJSON fromString: json)
]

{ #category : 'tests' }
D3TraceModelTest >> testSources [

	model resolveSourcesIn: self class sampleFile parent / 'model'.
	self assert: (model traceAt: 4) source equals: 'import helper'.
	self assert: (model traceAt: 6) source equals: 'def double(x):'
]

{ #category : 'tests' }
D3TraceModelTest >> testSymbols [
	"As EchoTraceModel, for the route symbols of the D3 web API"

	| symbols add json |
	symbols := model symbols.
	self assert: (symbols at: 'add') equals: #( #method ) asSet.
	self assert: (symbols at: 'count') equals: #( #instanceVariable ) asSet.
	self assert: (symbols at: 'counter') equals: #( #localVariable ) asSet.
	self assert: ((symbols at: 'Counter') includes: #class).
	self assert: ((symbols at: 'n') includes: #argument).
	add := model symbolOccurrences detect: [ :each | each name = 'add' ].
	self assert: add method equals: 'main'.
	self assert: add count equals: 2.
	self assert: add traceIds equals: #( 37 64 ).
	self assert: ((model symbolsInMethod: '__init__') collect: [ :each | each name ]) asSet
		equals: #( 'count' 'Counter' 'self' ) asSet.
	json := STONJSON fromString: model symbolsToJSON.
	self assert: json size equals: model symbolOccurrences size.
	self assert: (json first keys asSet) equals: #( 'name' 'nature' 'method' 'valueClasses' 'count' 'traceIds' ) asSet
]

{ #category : 'tests' }
D3TraceModelTest >> testTree [

	| main |
	main := model traceAt: 1.
	self assert: model roots first identicalTo: main.
	self assert: (model roots allSatisfy: [ :each | each call isNil ]).
	self assert: (model roots includes: model end).
	self assert: main children first identicalTo: (model traceAt: 2).
	self
		assert: (main calls collect: [ :each | each selector ]) asSet
			= #( '<module>' '__init__' 'evens' 'list.append' 'add' 'len' 'double' 'print' 'fail' 'KeyError' ) asSet
		description: 'range is called by evens, not by main'.
	self assert: (model treeString lines first beginsWith: '#1 message main').
	self assert: (model treeString lines second beginsWith: '--|#2 method main')
]

{ #category : 'tests' }
D3TraceModelTest >> testUnknownTypesAndKeysAreKept [

	| entries other |
	entries := STONJSON fromString: '[
		{"id": 1, "step": 0, "type": "message", "depth": 1, "message_name": "main", "sender": null, "receiver": null, "args": [], "new_key": [1, 2]},
		{"id": 2, "step": 1, "type": "breakpoint", "call_id": 1, "depth": 1, "condition": "x > 1"}]'.
	other := D3TraceModel fromJsonArray: entries.
	self assert: (other traceAt: 2) isUnknown.
	self assert: (other traceAt: 2) kind equals: 'breakpoint'.
	self assert: (other traceAt: 2) call identicalTo: (other traceAt: 1).
	self assert: ((other traceAt: 1) extra at: 'new_key') equals: #( 1 2 ).
	self assert: other asJsonArray equals: entries
]

{ #category : 'tests' }
D3TraceModelTest >> testValuesForTheWebAPI [
	"STONJSON writes a value as the D3 web API serves it (objects of EchoObjectsResponse)"

	| counter |
	counter := (model traceAt: 11) receiver.
	self
		assert: (STONJSON fromString: (STONJSON toString: counter))
		equals: (Dictionary new
				 at: 'kind' put: 'reference';
				 at: 'className' put: 'Counter';
				 at: 'oid' put: counter oid;
				 yourself).
	self assert: (STONJSON toString: (model traceAt: 14) newValue) equals: '0'.
	self assert: (STONJSON toString: (model traceAt: 86) newValue) equals: '"two"'.
	self assert: (STONJSON toString: (model traceAt: 15) returnValue) equals: 'null'.
	self
		assert: (STONJSON fromString: (STONJSON toString: (model objectsByOidAt: 67) values first slots))
		equals: (Dictionary new at: 'count' put: 2; yourself)
]

{ #category : 'tests' }
D3TraceModelTest >> testValuesKeepTheirHash [

	| label counter |
	label := (model traceAt: 86) newValue.
	self assert: label className equals: 'str'.
	self assert: label literal equals: 'two'.
	self assert: label oid equals: 4485128976.
	self deny: (model traceAt: 86) targetsObject.
	counter := (model traceAt: 14) object.
	self assert: (model traceAt: 14) targetsObject.
	self assert: counter text equals: 'Counter()'.
	self assert: (model traceAt: 16) newValue text equals: 'Counter(count=0)'.
	self assert: (model traceAt: 16) newValue = counter description: 'same object, other state'.
	self deny: ((model traceAt: 16) newValue isEquivalentTo: counter).
	self assert: (model traceAt: 15) returnValue literal isNil.
	self assert: (model traceAt: 84) outcome equals: 1.
	self assert: (model traceAt: 84) pattern equals: '2'
]

{ #category : 'tests' }
D3TraceModelTest >> testWriteToFileAndReadBack [
	"The directory of the file is created; the file read back gives the same trace"

	| file back |
	file := FileSystem memory root / 'traces' / 'demo.json'.
	self assert: (model writeToFile: file) equals: file.
	back := D3TraceModel fromFile: file.
	self assert: back size equals: model size.
	self assert: back asJsonArray equals: model asJsonArray.
	self assert: (back traceAt: 35) message identicalTo: (back traceAt: 34)
]
