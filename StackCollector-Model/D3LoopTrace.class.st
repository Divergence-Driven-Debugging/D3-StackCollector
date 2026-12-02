"
I am an event of a loop (`loop` in the JSON): the `construct` (`for`, `while`) over `condition` started an `iteration` (event 'iteration') or ended after `iterations` (event 'exit'), for `exitReason` ('exhausted', 'break', 'return', 'exception').
"
Class {
	#name : 'D3LoopTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'construct',
		'condition',
		'event',
		'iteration',
		'iterations',
		'exitReason'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3LoopTrace class >> type [

	^ 'loop'
]

{ #category : 'accessing' }
D3LoopTrace >> condition [

	^ condition
]

{ #category : 'accessing' }
D3LoopTrace >> construct [

	^ construct
]

{ #category : 'accessing' }
D3LoopTrace >> event [

	^ event
]

{ #category : 'accessing' }
D3LoopTrace >> exitReason [

	^ exitReason
]

{ #category : 'comparing' }
D3LoopTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ iteration = anEntry iteration
		  and: [ iterations = anEntry iterations and: [ exitReason = anEntry exitReason ] ] ]
]

{ #category : 'testing' }
D3LoopTrace >> isLoop [

	^ true
]

{ #category : 'comparing' }
D3LoopTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ self file = anEntry file and: [ self line = anEntry line and: [ event = anEntry event ] ] ]
]

{ #category : 'accessing' }
D3LoopTrace >> iteration [

	^ iteration
]

{ #category : 'accessing' }
D3LoopTrace >> iterations [

	^ iterations
]

{ #category : 'printing' }
D3LoopTrace >> printDetailsOn: aStream [

	aStream space; nextPutAll: construct; nextPutAll: ' ('; nextPutAll: condition;
		nextPutAll: ') '; nextPutAll: event.
	iteration ifNotNil: [ aStream space; print: iteration ].
	exitReason ifNotNil: [ aStream nextPutAll: ' after '; print: iterations; space; nextPutAll: exitReason ]
]

{ #category : 'reading' }
D3LoopTrace >> readSpecificFrom: aDictionary [

	construct := self textAt: 'kind' in: aDictionary.
	condition := self textAt: 'condition' in: aDictionary.
	event := self textAt: 'event' in: aDictionary.
	iteration := aDictionary at: 'iteration' ifAbsent: [ nil ].
	iterations := aDictionary at: 'iterations' ifAbsent: [ nil ].
	exitReason := self textAt: 'exit_reason' in: aDictionary
]

{ #category : 'writing' }
D3LoopTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'kind' put: construct.
	aDictionary at: 'condition' put: condition.
	aDictionary at: 'event' put: event.
	self put: iteration at: 'iteration' in: aDictionary.
	self put: iterations at: 'iterations' in: aDictionary.
	self put: exitReason at: 'exit_reason' in: aDictionary
]
