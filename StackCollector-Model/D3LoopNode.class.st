"
I am a loop of a call, as `D3DivergenceAnalysis` compares it: its `iterations`, each the list of the nodes of one turn (it starts with the `loop` entry of event 'iteration'), and the `exit` entry that ended it (nil if the call was left in the loop).

The trace has no loop entry around the body of a loop, only an entry when an iteration starts and one when the loop is left: I am rebuilt from them by `D3DivergenceAnalysis>>#nodesOf:`.
"
Class {
	#name : 'D3LoopNode',
	#superclass : 'Object',
	#instVars : [
		'iterations',
		'exit'
	],
	#category : 'StackCollector-Model-Divergence',
	#package : 'StackCollector-Model',
	#tag : 'Divergence'
}

{ #category : 'instance creation' }
D3LoopNode class >> startingWith: aLoopEntry [

	^ self new
		  addIteration: aLoopEntry;
		  yourself
]

{ #category : 'building' }
D3LoopNode >> addIteration: aLoopEntry [

	iterations add: (OrderedCollection with: aLoopEntry)
]

{ #category : 'accessing' }
D3LoopNode >> currentIteration [

	^ iterations last
]

{ #category : 'accessing' }
D3LoopNode >> exit [

	^ exit
]

{ #category : 'building' }
D3LoopNode >> exit: aLoopEntry [

	exit := aLoopEntry
]

{ #category : 'accessing' }
D3LoopNode >> firstEntry [
	"The entry that started my first iteration"

	^ iterations first first
]

{ #category : 'initialization' }
D3LoopNode >> initialize [

	super initialize.
	iterations := OrderedCollection new
]

{ #category : 'testing' }
D3LoopNode >> isLoopOf: aLoopEntry [
	"True when aLoopEntry is an event of my loop (same place, same construct)"

	^ self firstEntry executedCode = aLoopEntry executedCode and: [
		  self firstEntry construct = aLoopEntry construct ]
]

{ #category : 'testing' }
D3LoopNode >> isSimilarTo: aNode [
	"The same loop of the code"

	^ (aNode isKindOf: D3LoopNode) and: [
		  self firstEntry isSimilarTo: aNode firstEntry ]
]

{ #category : 'accessing' }
D3LoopNode >> iterations [

	^ iterations
]

{ #category : 'accessing' }
D3LoopNode >> lastEntry [
	"The entry that ended me, or the one that started my last iteration"

	^ exit ifNil: [ iterations last first ]
]

{ #category : 'printing' }
D3LoopNode >> printOn: aStream [

	aStream nextPutAll: 'loop '; nextPutAll: self firstEntry construct; nextPutAll: ' (';
		nextPutAll: self firstEntry condition; nextPutAll: ') '; print: iterations size;
		nextPutAll: ' iterations'
]
