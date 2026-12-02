"
I compare two runs of a program, a `reference` and a `modified` one (two `D3TraceModel`), and find where they diverge (`D3TraceDivergence`). I play the role of Echo's `EchoDivergenceAnalysis` (`reference:modified:`, `analyse`, `flowDivergences`, `assDivergences`), but on the tree of the trace instead of a flat lock-step.

The entries of each call are compared in order, as nodes: an entry, or a loop (`D3LoopNode`) whose iterations are compared one by one. Two nodes match when they are similar (`isSimilarTo:`: the same call, the same line, the same loop...):
- two calls that match are compared in depth, then the comparison goes on with what follows them;
- two assignments that match, of values that are not equivalent, give a state divergence, and the comparison goes on;
- two calls that match, given arguments that are not equivalent, give a state divergence per argument, and the comparison goes on in their depth (the receiver is not an argument, and the resume of a generator is given none);
- two branches that took another way, or two nodes that do not match, give a flow divergence; and since what follows cannot be aligned any more, the comparison goes back to the node above: the call, or the iteration, they belong to. The node above goes on with what follows.

So an iteration more in a loop gives one divergence (the number of iterations), and the comparison goes on after the loop, instead of shifting all that follows: the exits of the two loops are where the runs reconverge. When the runs do not leave the loop the same way (a generator suspended in it on one side only), there is no such exit: the comparison goes back to the node above.

A flow divergence covers a region on each side, from its entry (`refAnchor`, `modAnchor`) to `refEnd`, `modEnd`: what follows it in the node above, that could not be compared (or the iterations in excess).

The state is checked everywhere, in the regions too: their entries are not compared, but their assignments of the same variable, and their calls of the same function by the same function (`D3TraceEntry>>#stateKey`), are paired in order, and two values that are not equivalent give a state divergence.

`alignment` gives the pairs of entries (reference -> modified) that matched: the same event in both runs. Between two runs, the same index does not mean the same moment: the alignment says which entry of a run corresponds to an entry of the other.
"
Class {
	#name : 'D3DivergenceAnalysis',
	#superclass : 'Object',
	#instVars : [
		'reference',
		'modified',
		'flowDivergences',
		'stateDivergences',
		'alignment',
		'refCompared',
		'modCompared'
	],
	#category : 'StackCollector-Model-Divergence',
	#package : 'StackCollector-Model',
	#tag : 'Divergence'
}

{ #category : 'instance creation' }
D3DivergenceAnalysis class >> reference: aReferenceModel modified: aModifiedModel [

	^ self new
		  setReference: aReferenceModel modified: aModifiedModel;
		  yourself
]

{ #category : 'private' }
D3DivergenceAnalysis >> align: aRefEntry with: aModEntry [

	alignment add: aRefEntry -> aModEntry.
	refCompared add: aRefEntry.
	modCompared add: aModEntry
]

{ #category : 'accessing' }
D3DivergenceAnalysis >> alignment [
	"The pairs reference entry -> modified entry that matched, in the order of the runs"

	^ alignment
]

{ #category : 'analysing' }
D3DivergenceAnalysis >> analyse [

	flowDivergences := OrderedCollection new.
	stateDivergences := OrderedCollection new.
	alignment := OrderedCollection new.
	refCompared := IdentitySet new.
	modCompared := IdentitySet new.
	self
		compare: (self nodesOf: reference roots)
		with: (self nodesOf: modified roots)
		refAnchor: nil
		modAnchor: nil
]

{ #category : 'accessing' }
D3DivergenceAnalysis >> assDivergences [
	"As EchoDivergenceAnalysis"

	^ self stateDivergences
]

{ #category : 'analysing' }
D3DivergenceAnalysis >> checkStatesIn: aFlowDivergence [
	"The entries of the region of a flow divergence are not compared, but the state is:
	 the assignments of the same variable (and the calls of the same function) are paired in
	 order, and their values compared"

	| refStates modStates found |
	refStates := self
		             statesFrom: aFlowDivergence refAnchor
		             to: aFlowDivergence refEnd
		             except: refCompared.
	modStates := self
		             statesFrom: aFlowDivergence modAnchor
		             to: aFlowDivergence modEnd
		             except: modCompared.
	found := OrderedCollection new.
	refStates keysAndValuesDo: [ :key :someRefs |
		modStates at: key ifPresent: [ :someMods |
			1 to: (someRefs size min: someMods size) do: [ :index |
				found addAll: (self stateDivergencesOf: (someRefs at: index) with: (someMods at: index)) ] ] ].
	"a stable sort: the arguments of a call stay in order"
	stateDivergences addAll: (found asArray sort: [ :a :b | a ref id <= b ref id ])
]

{ #category : 'analysing' }
D3DivergenceAnalysis >> compare: someRefNodes with: someModNodes refAnchor: aRefEntry modAnchor: aModEntry [
	"Compare two lists of nodes in order. At the first flow divergence, stop: the caller
	 (the node above) goes on. The anchors are the entries above, where an entry missing
	 on one side is shown"

	| count |
	count := someRefNodes size min: someModNodes size.
	1 to: count do: [ :index |
		(self compareNode: (someRefNodes at: index) with: (someModNodes at: index))
			ifFalse: [
				"the rest of the list cannot be compared: it is the region of the divergence"
				self checkStatesIn: (flowDivergences last
						 refEnd: (self lastDeepEntryOf: someRefNodes last);
						 modEnd: (self lastDeepEntryOf: someModNodes last);
						 yourself).
				^ self ] ].
	someRefNodes size = someModNodes size ifTrue: [ ^ self ].
	self checkStatesIn: ((self
		flow: (self entryOf: (someRefNodes at: count + 1 ifAbsent: [ nil ]))
		with: (self entryOf: (someModNodes at: count + 1 ifAbsent: [ nil ]))
		reason: 'missing entries'
		refAnchor: (count = 0
				 ifTrue: [ aRefEntry ]
				 ifFalse: [ self lastEntryOf: (someRefNodes at: count) ])
		modAnchor: (count = 0
				 ifTrue: [ aModEntry ]
				 ifFalse: [ self lastEntryOf: (someModNodes at: count) ]))
		refEnd: (someRefNodes size > count ifTrue: [ self lastDeepEntryOf: someRefNodes last ]);
		modEnd: (someModNodes size > count ifTrue: [ self lastDeepEntryOf: someModNodes last ]);
		yourself)
]

{ #category : 'analysing' }
D3DivergenceAnalysis >> compareLoop: aRefLoop with: aModLoop [
	"Iteration by iteration; a divergence in one goes back here, to the next one.
	 Answer whether the comparison can go on after the loops: their exits are where the
	 runs reconverge. When the runs do not leave the loop the same way, there is no such
	 place: the caller goes back to the node above"

	| count refIterations modIterations bothExit sameEnd divergence |
	refIterations := aRefLoop iterations.
	modIterations := aModLoop iterations.
	count := refIterations size min: modIterations size.
	1 to: count do: [ :index |
		self
			compare: (refIterations at: index)
			with: (modIterations at: index)
			refAnchor: (refIterations at: index) first
			modAnchor: (modIterations at: index) first ].
	bothExit := aRefLoop exit notNil and: [ aModLoop exit notNil ].
	sameEnd := aRefLoop exit isNil = aModLoop exit isNil.
	bothExit ifTrue: [ self align: aRefLoop exit with: aModLoop exit ].
	refIterations size = modIterations size ifTrue: [
		sameEnd ifTrue: [ ^ true ].
		self
			flow: aRefLoop exit
			with: aModLoop exit
			reason: 'loop left on one side only'
			refAnchor: (self lastDeepEntryOf: aRefLoop)
			modAnchor: (self lastDeepEntryOf: aModLoop).
		^ false ].
	divergence := (self
		flow: ((refIterations at: count + 1 ifAbsent: [ nil ]) ifNotNil: [ :iteration | iteration first ])
		with: ((modIterations at: count + 1 ifAbsent: [ nil ]) ifNotNil: [ :iteration | iteration first ])
		reason: modIterations size printString , ' iterations instead of ' , refIterations size printString
		refAnchor: (self lastDeepEntryOf: aRefLoop)
		modAnchor: (self lastDeepEntryOf: aModLoop))
		refEnd: (refIterations size > count ifTrue: [ self lastDeepEntryOf: refIterations last last ]);
		modEnd: (modIterations size > count ifTrue: [ self lastDeepEntryOf: modIterations last last ]);
		yourself.
	bothExit ifFalse: [ ^ false ].
	self checkStatesIn: divergence.
	^ true
]

{ #category : 'analysing' }
D3DivergenceAnalysis >> compareNode: aRefNode with: aModNode [
	"Answer whether the comparison of the list of these nodes can go on"

	((aRefNode isKindOf: D3LoopNode) or: [ aModNode isKindOf: D3LoopNode ]) ifTrue: [
		((aRefNode isKindOf: D3LoopNode) and: [ aRefNode isSimilarTo: aModNode ])
			ifFalse: [
				self flow: (self entryOf: aRefNode) with: (self entryOf: aModNode) reason: 'other event'.
				^ false ].
		^ self compareLoop: aRefNode with: aModNode ].
	(aRefNode isSimilarTo: aModNode) ifFalse: [
		self flow: aRefNode with: aModNode reason: 'other event'.
		^ false ].
	self align: aRefNode with: aModNode.
	aRefNode isMessage ifTrue: [
		stateDivergences addAll: (self stateDivergencesOf: aRefNode with: aModNode).
		self
			compare: (self nodesOf: aRefNode children)
			with: (self nodesOf: aModNode children)
			refAnchor: aRefNode
			modAnchor: aModNode.
		^ true ].
	(aRefNode isBranch and: [ aRefNode outcome ~= aModNode outcome ]) ifTrue: [
		self flow: aRefNode with: aModNode reason: 'other branch'.
		^ false ].
	(aRefNode isReturn and: [ aRefNode via ~= aModNode via ]) ifTrue: [
		self flow: aRefNode with: aModNode reason: 'left another way'.
		^ false ].
	(aRefNode isAssignment and: [ (aRefNode isEquivalentTo: aModNode) not ]) ifTrue: [
		stateDivergences add: (D3TraceDivergence state: aRefNode with: aModNode) ].
	^ true
]

{ #category : 'accessing' }
D3DivergenceAnalysis >> divergences [
	"All the divergences, in the order of the reference run"

	^ (flowDivergences , stateDivergences) asSortedCollection: [ :a :b |
		  (self idOf: a refAnchor) <= (self idOf: b refAnchor) ]
]

{ #category : 'private' }
D3DivergenceAnalysis >> entryOf: aNode [
	"The entry that shows a node"

	aNode ifNil: [ ^ nil ].
	^ (aNode isKindOf: D3LoopNode)
		  ifTrue: [ aNode firstEntry ]
		  ifFalse: [ aNode ]
]

{ #category : 'private' }
D3DivergenceAnalysis >> flow: aRefEntry with: aModEntry reason: aString [

	flowDivergences add: (D3TraceDivergence flow: aRefEntry with: aModEntry reason: aString)
]

{ #category : 'private' }
D3DivergenceAnalysis >> flow: aRefEntry with: aModEntry reason: aString refAnchor: aRefAnchor modAnchor: aModAnchor [
	"Answer the divergence added"

	^ flowDivergences add: ((D3TraceDivergence flow: aRefEntry with: aModEntry reason: aString)
			 refAnchor: (aRefEntry ifNil: [ aRefAnchor ]);
			 modAnchor: (aModEntry ifNil: [ aModAnchor ]);
			 yourself)
]

{ #category : 'accessing' }
D3DivergenceAnalysis >> flowDivergences [

	^ flowDivergences
]

{ #category : 'private' }
D3DivergenceAnalysis >> idOf: anEntry [

	^ anEntry ifNil: [ 0 ] ifNotNil: [ anEntry id ]
]

{ #category : 'private' }
D3DivergenceAnalysis >> isMoreOutput: anEntry after: someNodes [
	"Consecutive outputs on the same stream are one node: how a write is cut in pieces
	 depends on when the stream is flushed, not on the program"

	^ anEntry isOutput and: [
		  someNodes notEmpty and: [
			  (someNodes last isKindOf: D3TraceEntry) and: [
				  someNodes last isOutput and: [ someNodes last category = anEntry category ] ] ] ]
]

{ #category : 'private' }
D3DivergenceAnalysis >> lastDeepEntryOf: aNode [
	"The last entry of a node, in depth: the end of its call, of its loop"

	| entry |
	(aNode isKindOf: D3LoopNode) ifTrue: [
		^ aNode exit ifNil: [ self lastDeepEntryOf: aNode iterations last last ] ].
	entry := aNode.
	[ entry isMessage and: [ entry children notEmpty ] ] whileTrue: [
		entry := entry children last ].
	^ entry
]

{ #category : 'private' }
D3DivergenceAnalysis >> lastEntryOf: aNode [

	^ (aNode isKindOf: D3LoopNode)
		  ifTrue: [ aNode lastEntry ]
		  ifFalse: [ aNode ]
]

{ #category : 'private' }
D3DivergenceAnalysis >> listIn: someOpenLoops default: someNodes [

	^ someOpenLoops
		  ifEmpty: [ someNodes ]
		  ifNotEmpty: [ someOpenLoops last currentIteration ]
]

{ #category : 'accessing' }
D3DivergenceAnalysis >> modified [

	^ modified
]

{ #category : 'analysing' }
D3DivergenceAnalysis >> nodesOf: someEntries [
	"The entries of a call (its children) as nodes: the entries, the loops being gathered in
	 D3LoopNode with the nodes of each iteration"

	| nodes openLoops |
	nodes := OrderedCollection new.
	openLoops := OrderedCollection new.
	someEntries do: [ :entry |
		| loop |
		loop := entry isLoop ifTrue: [
			        openLoops reverse detect: [ :each | each isLoopOf: entry ] ifNone: [ nil ] ].
		loop ifNotNil: [
			"the loops opened in it are over"
			[ openLoops last == loop ] whileFalse: [ openLoops removeLast ] ].
		(entry isLoop and: [ entry event = 'iteration' ])
			ifTrue: [
				loop
					ifNil: [
						loop := D3LoopNode startingWith: entry.
						(self listIn: openLoops default: nodes) add: loop.
						openLoops add: loop ]
					ifNotNil: [ loop addIteration: entry ] ]
			ifFalse: [
				(entry isLoop and: [ entry event = 'exit' and: [ loop notNil ] ])
					ifTrue: [
						loop exit: entry.
						openLoops removeLast ]
					ifFalse: [
						| list |
						list := self listIn: openLoops default: nodes.
						(self isMoreOutput: entry after: list) ifFalse: [ list add: entry ] ] ] ].
	^ nodes
]

{ #category : 'printing' }
D3DivergenceAnalysis >> printOn: aStream [

	aStream nextPutAll: 'D3DivergenceAnalysis('.
	flowDivergences
		ifNil: [ aStream nextPutAll: 'not analysed' ]
		ifNotNil: [
			aStream print: flowDivergences size; nextPutAll: ' flow, ';
				print: stateDivergences size; nextPutAll: ' state' ].
	aStream nextPut: $)
]

{ #category : 'accessing' }
D3DivergenceAnalysis >> reference [

	^ reference
]

{ #category : 'initialization' }
D3DivergenceAnalysis >> setReference: aReferenceModel modified: aModifiedModel [

	reference := aReferenceModel.
	modified := aModifiedModel
]

{ #category : 'accessing' }
D3DivergenceAnalysis >> stateDivergences [

	^ stateDivergences
]

{ #category : 'analysing' }
D3DivergenceAnalysis >> stateDivergencesOf: aRefEntry with: aModEntry [
	"The state divergences between two entries that set the same state: two calls (one
	 divergence per argument), or two assignments"

	aRefEntry isMessage ifTrue: [
		^ (aRefEntry differingArgumentsFrom: aModEntry) collect: [ :name |
			  D3TraceDivergence argument: name of: aRefEntry with: aModEntry ] ].
	^ (aRefEntry hasSameValueAs: aModEntry)
		  ifTrue: [ #(  ) ]
		  ifFalse: [ { (D3TraceDivergence state: aRefEntry with: aModEntry) } ]
]

{ #category : 'private' }
D3DivergenceAnalysis >> statesFrom: aFirstEntry to: aLastEntry except: someEntries [
	"The entries from aFirstEntry to aLastEntry (included) that set a state and were not
	 compared, by stateKey, in order"

	| groups entry |
	groups := OrderedDictionary new.
	(aFirstEntry isNil or: [ aLastEntry isNil ]) ifTrue: [ ^ groups ].
	entry := aFirstEntry.
	[ entry notNil and: [ entry id <= aLastEntry id ] ] whileTrue: [
		(someEntries includes: entry) ifFalse: [
			entry stateKey ifNotNil: [ :key |
				(groups at: key ifAbsentPut: [ OrderedCollection new ]) add: entry ] ].
		entry := entry next ].
	^ groups
]
