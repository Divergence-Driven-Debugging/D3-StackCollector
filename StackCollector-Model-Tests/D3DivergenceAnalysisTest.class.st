"
I compare the traces of `resources/model` (reference) and `resources/model-v2` (modified: `evens(5)` instead of `evens(4)`, so one more iteration in the loop of `main` and one more value produced by the generator).
"
Class {
	#name : 'D3DivergenceAnalysisTest',
	#superclass : 'TestCase',
	#instVars : [
		'reference',
		'modified'
	],
	#category : 'StackCollector-Model-Tests',
	#package : 'StackCollector-Model-Tests'
}

{ #category : 'running' }
D3DivergenceAnalysisTest >> analyse: aModifiedModel [

	^ (D3DivergenceAnalysis reference: reference modified: aModifiedModel)
		  analyse;
		  yourself
]

{ #category : 'running' }
D3DivergenceAnalysisTest >> referenceWith: aBlock [
	"A modified run: the reference, whose JSON entries are changed by aBlock"

	| entries |
	entries := STONJSON fromString: D3TraceModelTest sampleFile contents.
	aBlock value: entries.
	^ D3TraceModel fromJsonArray: entries
]

{ #category : 'running' }
D3DivergenceAnalysisTest >> setUp [

	| directory |
	super setUp.
	directory := D3TraceModelTest sampleFile parent.
	(directory / 'd3-model-v2.json') exists ifFalse: [
		^ self skip: 'the sample traces are not in ' , directory fullName ].
	reference := D3TraceModel fromFile: directory / 'd3-model.json'.
	modified := D3TraceModel fromFile: directory / 'd3-model-v2.json'
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testALoopLeftAnotherWayGoesBackToTheNodeAbove [
	"In the last resume of the generator, v1 leaves the loop and returns, v2 iterates once more
	 and suspends on its yield: no exit on both sides, so no reconvergence in the call"

	| analysis loop |
	analysis := self analyse: modified.
	loop := analysis flowDivergences detect: [ :each | each reason = '2 iterations instead of 1' ].
	self assert: loop refAnchor == (reference traceAt: 78) description: 'the exit of the loop of v1'.
	self assert: loop refEnd == (reference traceAt: 79) description: 'the end of the resume: its return'.
	self assert: loop modAnchor == (modified traceAt: 78) description: 'the second iteration of v2'.
	self assert: loop modEnd == (modified traceAt: 84) description: 'the yield'.
	self deny: (analysis flowDivergences anySatisfy: [ :each | each reason = 'missing entries' ])
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testAReceiverIsNotAnArgument [
	"The state of self is checked by the assignments of its attributes: a call on an object
	 in another state is not given another argument"

	| analysis |
	analysis := self analyse: (self referenceWith: [ :entries |
			             | message |
			             message := entries detect: [ :each | (each at: 'id') = 37 ].
			             ((message at: 'args') first at: 'value') at: 'value' put: 'Counter(count=9)' ]).
	self assert: analysis divergences isEmpty
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testAStateDivergenceDoesNotStopTheComparison [

	| analysis divergence |
	analysis := self analyse: (self referenceWith: [ :entries |
			             ((entries detect: [ :each | (each at: 'id') = 67 ]) at: 'new_value')
				             at: 'value'
				             put: '3' ]).
	self assert: analysis flowDivergences isEmpty.
	self assert: analysis stateDivergences size equals: 1.
	divergence := analysis stateDivergences first.
	self assert: divergence isState.
	self assert: divergence ref identicalTo: (reference traceAt: 67).
	self assert: divergence displayName equals: 'Counter.count'.
	self assert: (divergence context beginsWith: 'count : 2#').
	self assert: (divergence context includesSubstring: '| count : 3#').
	self assert: analysis assDivergences = analysis stateDivergences description: 'as EchoDivergenceAnalysis'
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testAlignment [
	"The entries that are the same event in both runs, in order"

	| same analysis pairs |
	same := self analyse: (D3TraceModel fromFile: D3TraceModelTest sampleFile).
	self assert: (same alignment allSatisfy: [ :pair | pair key id = pair value id ]).
	self assert: same alignment size = 113 description: '116 entries, the 4 outputs of stderr are one node'.
	analysis := self analyse: modified.
	pairs := analysis alignment collect: [ :pair | pair key id -> pair value id ].
	self assert: (pairs includes: 4 -> 4).
	self assert: (pairs includes: 20 -> 20).
	self assert: (pairs includes: 80 -> 102) description: 'the exits of the loop of main'.
	self deny: (pairs anySatisfy: [ :pair | pair key = 85 or: [ pair value = 85 ] ]) description: 'the third iteration of v2 has no counterpart'.
	pairs overlappingPairsDo: [ :a :b |
		self assert: a key < b key.
		self assert: a value < b value ]
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testAnArgumentMissingOnOneSide [

	| analysis divergence |
	analysis := self analyse: (self referenceWith: [ :entries |
			             | message |
			             message := entries detect: [ :each | (each at: 'id') = 20 ].
			             (message at: 'args') first at: 'name' put: 'maximum' ]).
	self assert: analysis flowDivergences isEmpty.
	self assert: (analysis stateDivergences collect: [ :each | each displayName ]) asArray equals: #( 'evens(limit)' 'evens(maximum)' ).
	divergence := analysis stateDivergences first.
	self assert: (divergence context beginsWith: 'limit : 4#').
	self assert: (divergence context endsWith: '| limit : (missing)')
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testAnIterationMoreIsOneDivergence [

	| analysis loop |
	analysis := self analyse: modified.
	loop := analysis flowDivergences detect: [ :each |
		        each reason = '3 iterations instead of 2' ].
	self assert: loop isFlow.
	self assert: loop ref isNil description: 'no third iteration in the reference'.
	self assert: loop refAnchor == (reference traceAt: 80) description: 'the exit of the loop'.
	self assert: loop mod isLoop.
	self assert: loop mod iteration equals: 3.
	self assert: (analysis flowDivergences anySatisfy: [ :each |
			 each reason = '2 iterations instead of 1' ]) description: 'the loop of the generator, in its last resume'
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testAnotherBranchGoesBackToTheNodeAbove [
	"After the loop, v2 takes another case of the match: the rest of main is not compared"

	| analysis branch |
	analysis := self analyse: modified.
	branch := analysis flowDivergences last.
	self assert: branch ref identicalTo: (reference traceAt: 84).
	self assert: branch ref isBranch.
	self assert: branch mod call selector equals: 'main'.
	self deny: (analysis flowDivergences anySatisfy: [ :each |
			 each ref notNil and: [ each ref id > 84 ] ])
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testNoShiftedComparison [
	"Lock-step compares double with add, label with n, once v2 iterates more"

	| analysis |
	analysis := self analyse: modified.
	self assert: analysis flowDivergences size equals: 3.
	self assert: analysis stateDivergences size equals: 6.
	self deny: (analysis flowDivergences anySatisfy: [ :each | each displayName includesSubstring: 'double' ]).
	self assert: (analysis stateDivergences allSatisfy: [ :each |
			 each ref stateKey = each mod stateKey ]) description: 'the same variable on both sides'
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testNodesOfALoop [

	| analysis nodes loop |
	analysis := D3DivergenceAnalysis reference: reference modified: modified.
	nodes := analysis nodesOf: (reference traceAt: 1) children.
	loop := nodes detect: [ :each | each isKindOf: D3LoopNode ].
	self assert: loop firstEntry construct equals: 'for'.
	self assert: loop firstEntry condition equals: 'evens(4)'.
	self assert: loop iterations size equals: 2.
	self assert: loop exit identicalTo: (reference traceAt: 80).
	self assert: (loop iterations first first) identicalTo: (reference traceAt: 31).
	self assert: (loop iterations first includes: (reference traceAt: 37)) description: 'add, in the first iteration'.
	self deny: (nodes includes: (reference traceAt: 37))
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testRegionsOfTheDivergences [
	"A flow divergence covers what could not be compared after it"

	| analysis loop branch |
	analysis := self analyse: modified.
	loop := analysis flowDivergences detect: [ :each | each reason = '3 iterations instead of 2' ].
	self assert: loop refEnd == (reference traceAt: 80) description: 'nothing more in the reference: the exit of its loop'.
	self assert: loop modAnchor == (modified traceAt: 85).
	self assert: (loop modEnd id between: 86 and: 101) description: 'the end of the third iteration, before the exit #102'.
	branch := analysis flowDivergences last.
	self assert: branch refEnd == (reference traceAt: 110) description: 'the end of main'.
	self assert: branch modEnd == (modified traceAt: 133).
	self assert: (analysis flowDivergences allSatisfy: [ :each |
			 each refAnchor id <= each refEnd id and: [ each modAnchor id <= each modEnd id ] ]).
	analysis flowDivergences overlappingPairsDo: [ :a :b |
		self assert: a refEnd id <= b refAnchor id description: 'the regions do not overlap'.
		self assert: a modEnd id <= b modAnchor id description: 'the regions do not overlap' ]
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testSameRunsHaveNoDivergence [

	| analysis |
	analysis := self analyse: (D3TraceModel fromFile: D3TraceModelTest sampleFile).
	self assert: analysis divergences isEmpty
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testTheArgumentsOfAMethodAreCompared [

	| analysis divergence |
	analysis := self analyse: (self referenceWith: [ :entries |
			             | message |
			             message := entries detect: [ :each | (each at: 'id') = 37 ].
			             ((message at: 'args') second at: 'value') at: 'value' put: '7' ]).
	self assert: analysis flowDivergences isEmpty.
	self assert: analysis stateDivergences size equals: 1.
	divergence := analysis stateDivergences first.
	self assert: divergence displayName equals: 'Counter.add(n)'.
	self assert: divergence argument equals: 'n'.
	self assert: (divergence context beginsWith: 'n : 0#').
	self assert: (divergence context includesSubstring: '| n : 7#')
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testTheArgumentsOfTheCallsAreCompared [
	"evens(4) | evens(5): the same call, so it is compared in depth, but it is given another
	 value. A resume of the generator is given nothing: limit is not reported again"

	| analysis divergence |
	analysis := self analyse: modified.
	self
		assert: (analysis stateDivergences collect: [ :each | each ref id -> each mod id -> each displayName ]) asArray
		equals: {
				(20 -> 20 -> 'evens(limit)').
				(23 -> 23 -> 'range(arg0)').
				(82 -> 104 -> 'len(arg0)').
				(86 -> 109 -> 'label').
				(88 -> 111 -> 'double(x)').
				(92 -> 115 -> 'print(arg0)') }.
	divergence := analysis stateDivergences first.
	self assert: divergence isState.
	self assert: divergence reason equals: 'other argument'.
	self assert: (divergence context beginsWith: 'limit : 4#').
	self assert: (divergence context includesSubstring: '| limit : 5#').
	self assert: (analysis alignment anySatisfy: [ :pair | pair key id = 20 and: [ pair value id = 20 ] ]) description: 'still the same event'
]

{ #category : 'tests' }
D3DivergenceAnalysisTest >> testTheStateIsCheckedInTheRegions [
	"The match takes case 2 in v1, case _ in v2: label is not assigned by the same line,
	 but it is the same variable"

	| analysis divergence |
	analysis := self analyse: modified.
	divergence := analysis stateDivergences detect: [ :each | each displayName = 'label' ].
	self assert: divergence ref == (reference traceAt: 86).
	self assert: divergence mod == (modified traceAt: 109).
	self assert: (divergence context includesSubstring: 'two').
	self assert: (divergence context includesSubstring: 'many').
	self assert: (analysis flowDivergences last refAnchor id <= 86 and: [ analysis flowDivergences last refEnd id >= 86 ]) description: 'in the region of the match'
]
