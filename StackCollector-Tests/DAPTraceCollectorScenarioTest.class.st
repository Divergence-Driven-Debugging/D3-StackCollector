"
I test DAPTraceCollector without a debug adapter: a ScriptedDAPClient replays the stops that debugpy would send for a small Python file, written in a temporary directory so that the collector can parse it.
"
Class {
	#name : 'DAPTraceCollectorScenarioTest',
	#superclass : 'TestCase',
	#instVars : [
		'file',
		'client'
	],
	#category : 'StackCollector-Tests',
	#package : 'StackCollector-Tests'
}

{ #category : 'helpers' }
DAPTraceCollectorScenarioTest >> checkCallsLoopsBranchesAndReturns [

	| traces root loops branches fMessage fReturn mainReturn end |
	self writeSource: 'def main():
    x = 0
    for i in range(2):
        x += i
    if x > 0:
        y = f(x)
    return x


def f(v):
    if v > 5:
        raise ValueError(v)
    return v
'.
	{ 1. 2. 3. 4. 3. 4. 3. 5. 6 } doWithIndex: [ :line :step |
		client
			addStop: (step = 1
					 ifTrue: [ 'function breakpoint' ]
					 ifFalse: [ 'step' ])
			frames: {
					(self frame: 10 named: 'main' line: line variables: #(  )).
					(self module: 20) } ].
	client addStop: 'step' frames: {
			(self frame: 11 named: 'f' line: 11 variables: #( 'v' )).
			(self frame: 10 named: 'main' line: 6 variables: #(  )).
			(self module: 20) }.
	client addStop: 'step' frames: {
			(self frame: 11 named: 'f' line: 13 variables: #( 'v' )).
			(self frame: 10 named: 'main' line: 6 variables: #(  )).
			(self module: 20) }.
	client addStop: 'step' frames: {
			(self frame: 10 named: 'main' line: 6 variables: #( '(return) f' )).
			(self module: 20) }.
	client addStop: 'step' frames: {
			(self frame: 10 named: 'main' line: 7 variables: #(  )).
			(self module: 20) }.
	client addStop: 'step' frames: { (self frame: 9 named: '<module>' line: 20 variables: #( '(return) main' )) }.

	traces := self collect.

	root := traces first.
	self assert: (root at: 'type') equals: 'message'.
	self assert: (root at: 'message_name') equals: 'main'.
	self deny: (root includesKey: 'call_id').
	self assert: ((root at: 'executed_code') at: 'line') equals: 20.

	loops := self entriesOf: 'loop' in: traces.
	self
		assert: (loops collect: [ :each | each at: 'event' ]) asArray
		equals: #( 'iteration' 'iteration' 'exit' ).
	self assert: (loops last at: 'iterations') equals: 2.
	self assert: (loops last at: 'exit_reason') equals: 'exhausted'.
	self assert: ((traces select: [ :each |
			   (each at: 'type') = 'assignment' and: [ (each at: 'variable') = 'i' ] ])
			 size) equals: 2.

	branches := self entriesOf: 'branch' in: traces.
	self
		assert: (branches collect: [ :each | each at: 'condition' ]) asArray
		equals: #( 'x > 0' 'v > 5' ).
	self
		assert: (branches collect: [ :each | each at: 'outcome' ]) asArray
		equals: #( true false ).

	fMessage := (self entriesOf: 'message' in: traces) detect: [ :each |
		            (each at: 'message_name') = 'f' ].
	self assert: (fMessage at: 'call_id') equals: (root at: 'id').
	fReturn := (self entriesOf: 'return' in: traces) first.
	self assert: (fReturn at: 'call_id') equals: (fMessage at: 'id').
	self assert: (fReturn at: 'via') equals: 'return'.
	self
		assert: ((fReturn at: 'return_value') at: 'hash')
		equals: (self returnHashOf: 'f').
	self assert: (traces anySatisfy: [ :each |
			 (each at: 'type') = 'assignment' and: [
				 (each at: 'variable') = 'y' and: [
					 ((each at: 'new_value') at: 'hash') = 'H(y)' ] ] ]).

	mainReturn := (self entriesOf: 'return' in: traces) last.
	self assert: (mainReturn at: 'call_id') equals: (root at: 'id').
	self
		assert: ((mainReturn at: 'return_value') at: 'hash')
		equals: (self returnHashOf: 'main').

	end := traces last.
	self assert: (end at: 'type') equals: 'end'.
	self assert: (end at: 'reason') equals: 'exited'.
	self assert: (end at: 'exit_code') equals: 0.
	self assert: (traces collect: [ :each | each at: 'id' ]) asArray equals: (1 to: traces size) asArray.

	"depths relative to the module of the entry point, whatever the frames below it"
	self assert: (root at: 'depth') equals: 1.
	self assert: (fMessage at: 'depth') equals: 2.
	"each entry knows the stop which produced it"
	self assert: (traces first at: 'step') equals: 0.
	self assert: ((traces collect: [ :each | each at: 'step' ]) asArray
			 = ((traces collect: [ :each | each at: 'step' ]) asArray sort: [ :a :b | a <= b ])).
	self assert: (end at: 'step') > 0.
	"the column of a condition comes from the source"
	self
		assert: ((branches first at: 'executed_code') at: 'column')
		equals: 5.
	^ traces
]

{ #category : 'helpers' }
DAPTraceCollectorScenarioTest >> collect [

	^ DAPTraceCollector new
		  clientDap: client;
		  supportedLanguage: PythonLanguage;
		  projectPath: file parent fullName;
		  getExecutionTraces
]

{ #category : 'helpers' }
DAPTraceCollectorScenarioTest >> entriesOf: aType in: aCollection [

	^ aCollection select: [ :each | (each at: 'type') = aType ]
]

{ #category : 'helpers' }
DAPTraceCollectorScenarioTest >> frame: anId named: aName line: aLine variables: aCollection [

	^ {
		  anId.
		  aName.
		  aLine.
		  file fullName.
		  (aCollection collect: [ :each | self variable: each ]) }
]

{ #category : 'helpers' }
DAPTraceCollectorScenarioTest >> keyErrorRaised [

	^ Dictionary new
		  at: 'exceptionId' put: 'KeyError';
		  at: 'description' put: '''k''';
		  at: 'breakMode' put: 'always';
		  yourself
]

{ #category : 'helpers' }
DAPTraceCollectorScenarioTest >> module: aLine [

	^ self frame: 9 named: '<module>' line: aLine variables: #(  )
]

{ #category : 'helpers' }
DAPTraceCollectorScenarioTest >> returnHashOf: aFunctionName [
	"With the agent the value is read when the frame returns; without, the adapter shows it
	 in the variables of the caller"

	^ client agentAvailable
		  ifTrue: [ 'R(' , aFunctionName , ')' ]
		  ifFalse: [ 'H(__pydevd_ret_val_dict[''' , aFunctionName , '''])' ]
]

{ #category : 'running' }
DAPTraceCollectorScenarioTest >> setUp [

	super setUp.
	client := ScriptedDAPClient new
]

{ #category : 'running' }
DAPTraceCollectorScenarioTest >> tearDown [

	file ifNotNil: [ file ensureDelete ].
	super tearDown
]

{ #category : 'tests' }
DAPTraceCollectorScenarioTest >> testAssignmentOnTheLastLineIsReadWhenTheFrameReturns [
	"The adapter stops again only in the caller: the agent reads the new value at the return"

	| traces assignment |
	self writeSource: 'def main():
    r = f(1)
    return r


def f(v):
    w = v + 1
'.
	client addStop: 'function breakpoint' frames: {
			(self frame: 10 named: 'main' line: 1 variables: #(  )).
			(self module: 20) }.
	client addStop: 'step' frames: {
			(self frame: 10 named: 'main' line: 2 variables: #(  )).
			(self module: 20) }.
	client addStop: 'step' frames: {
			(self frame: 11 named: 'f' line: 7 variables: #( 'v' )).
			(self frame: 10 named: 'main' line: 2 variables: #(  )).
			(self module: 20) }.
	client addStop: 'step' frames: {
			(self frame: 10 named: 'main' line: 2 variables: #( '(return) f' )).
			(self module: 20) }.
	client addStop: 'step' frames: {
			(self frame: 10 named: 'main' line: 3 variables: #(  )).
			(self module: 20) }.

	traces := self collect.

	assignment := (self entriesOf: 'assignment' in: traces) detect: [ :each |
		              (each at: 'variable') = 'w' ].
	self assert: ((assignment at: 'new_value') at: 'hash') equals: 'L(w)'.
	self deny: (assignment includesKey: 'new_value_unavailable').
	"it comes before the return of f"
	self
		assert: (assignment at: 'id')
		< ((self entriesOf: 'return' in: traces) first at: 'id')
]

{ #category : 'tests' }
DAPTraceCollectorScenarioTest >> testCallsLoopsBranchesAndReturns [

	| traces root fMessage |
	traces := self checkCallsLoopsBranchesAndReturns.

	"with the agent, a function is received by its module"
	root := traces first.
	self assert: ((root at: 'sender') at: 'class') equals: 'module'.
	fMessage := (self entriesOf: 'message' in: traces) detect: [ :each |
		            (each at: 'message_name') = 'f' ].
	self assert: ((fMessage at: 'receiver') at: 'class') equals: 'module'.
	self assert: ((fMessage at: 'sender') at: 'class') equals: 'module'.
	self assert: (((fMessage at: 'args') first at: 'value') includesKey: 'value')
]

{ #category : 'tests' }
DAPTraceCollectorScenarioTest >> testCallsLoopsBranchesAndReturnsWithoutAgent [

	| traces |
	client agentAvailable: false.
	traces := self checkCallsLoopsBranchesAndReturns.
	self assert: (traces first at: 'sender') isNil
]

{ #category : 'tests' }
DAPTraceCollectorScenarioTest >> testExceptionHandled [

	| traces raise hReturn handled |
	self writeSource: self tryExceptSource.
	client addStop: 'function breakpoint' frames: {
			(self frame: 10 named: 'g' line: 1 variables: #(  )).
			(self module: 20) }.
	#( 2 3 ) do: [ :line |
		client addStop: 'step' frames: {
				(self frame: 10 named: 'g' line: line variables: #(  )).
				(self module: 20) } ].
	client addStop: 'step' frames: {
			(self frame: 11 named: 'h' line: 10 variables: #(  )).
			(self frame: 10 named: 'g' line: 3 variables: #(  )).
			(self module: 20) }.
	client
		addStop: 'exception'
		frames: {
				(self frame: 11 named: 'h' line: 10 variables: #(  )).
				(self frame: 10 named: 'g' line: 3 variables: #(  )).
				(self module: 20) }
		exception: self keyErrorRaised.
	client
		addStop: 'exception'
		frames: {
				(self frame: 10 named: 'g' line: 3 variables: #(  )).
				(self module: 20) }
		exception: self keyErrorRaised.
	#( 4 5 6 ) do: [ :line |
		client addStop: 'step' frames: {
				(self frame: 10 named: 'g' line: line variables: #(  )).
				(self module: 20) } ].

	traces := self collect.

	raise := (self entriesOf: 'exception' in: traces) first.
	self assert: (self entriesOf: 'exception' in: traces) size equals: 1.
	self assert: (raise at: 'exception_class') equals: 'KeyError'.
	self assert: ((raise at: 'executed_code') at: 'line') equals: 10.
	hReturn := (self entriesOf: 'return' in: traces) first.
	self assert: (hReturn at: 'method_name') equals: 'h'.
	self assert: (hReturn at: 'via') equals: 'exception'.
	self assert: (hReturn at: 'return_value') isNil.
	handled := (self entriesOf: 'exception_handled' in: traces) first.
	self assert: (handled at: 'exception_id') equals: (raise at: 'id').
	self assert: ((handled at: 'executed_code') at: 'line') equals: 4.
	self assert: ((self entriesOf: 'assignment' in: traces) collect: [ :each |
			 each at: 'variable' ]) asArray equals: #( 'e' 'r' )
]

{ #category : 'tests' }
DAPTraceCollectorScenarioTest >> testExceptionUncaught [

	| traces raise returns uncaught |
	self writeSource: self tryExceptSource.
	client addStop: 'function breakpoint' frames: {
			(self frame: 11 named: 'h' line: 9 variables: #(  )).
			(self module: 20) }.
	client addStop: 'step' frames: {
			(self frame: 11 named: 'h' line: 10 variables: #(  )).
			(self module: 20) }.
	client
		addStop: 'exception'
		frames: {
				(self frame: 11 named: 'h' line: 10 variables: #(  )).
				(self module: 20) }
		exception: self keyErrorRaised.
	client
		addStop: 'exception'
		frames: {
				(self frame: 11 named: 'h' line: 10 variables: #(  )).
				(self module: 20) }
		exception: (self keyErrorRaised
				 at: 'breakMode' put: 'unhandled';
				 yourself).
	client exitCode: 1.

	traces := self collect.

	raise := (self entriesOf: 'exception' in: traces) first.
	returns := self entriesOf: 'return' in: traces.
	self assert: returns size equals: 1.
	self assert: (returns first at: 'via') equals: 'exception'.
	uncaught := (self entriesOf: 'exception_uncaught' in: traces) first.
	self assert: (uncaught at: 'exception_id') equals: (raise at: 'id').
	self assert: (traces last at: 'reason') equals: 'exited'.
	self assert: (traces last at: 'exit_code') equals: 1
]

{ #category : 'helpers' }
DAPTraceCollectorScenarioTest >> tryExceptSource [

	^ 'def g():
    try:
        h()
    except KeyError as e:
        r = 1
    return r


def h():
    raise KeyError("k")
'
]

{ #category : 'helpers' }
DAPTraceCollectorScenarioTest >> variable: aName [

	^ Dictionary new
		  at: 'name' put: aName;
		  at: 'type' put: 'int';
		  at: 'evaluateName' put: ((aName beginsWith: '(return) ')
				   ifTrue: [
					   '__pydevd_ret_val_dict[''' , (aName allButFirst: 9) , ''']' ]
				   ifFalse: [ aName ]);
		  yourself
]

{ #category : 'helpers' }
DAPTraceCollectorScenarioTest >> writeSource: aString [

	file := FileReference newTempFilePrefix: 'd3-scenario-' suffix: '.py'.
	file writeStreamDo: [ :stream | stream nextPutAll: aString ]
]
