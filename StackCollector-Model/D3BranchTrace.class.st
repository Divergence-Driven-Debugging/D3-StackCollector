"
I am a decision (`branch` in the JSON): the `construct` (`if`, `elif`, `while`, `match`...) evaluated `condition` and took `outcome`: a boolean, or for a `match` the index of the case taken, whose `pattern` is given.
"
Class {
	#name : 'D3BranchTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'construct',
		'condition',
		'outcome',
		'pattern'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3BranchTrace class >> type [

	^ 'branch'
]

{ #category : 'accessing' }
D3BranchTrace >> condition [

	^ condition
]

{ #category : 'accessing' }
D3BranchTrace >> construct [

	^ construct
]

{ #category : 'testing' }
D3BranchTrace >> isBranch [

	^ true
]

{ #category : 'comparing' }
D3BranchTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ outcome = anEntry outcome ]
]

{ #category : 'accessing' }
D3BranchTrace >> outcome [

	^ outcome
]

{ #category : 'accessing' }
D3BranchTrace >> pattern [

	^ pattern
]

{ #category : 'printing' }
D3BranchTrace >> printDetailsOn: aStream [

	aStream space; nextPutAll: construct; nextPutAll: ' ('; nextPutAll: condition;
		nextPutAll: ') -> '; print: outcome
]

{ #category : 'reading' }
D3BranchTrace >> readSpecificFrom: aDictionary [

	construct := self textAt: 'kind' in: aDictionary.
	condition := self textAt: 'condition' in: aDictionary.
	outcome := aDictionary at: 'outcome' ifAbsent: [ nil ].
	pattern := self textAt: 'pattern' in: aDictionary
]

{ #category : 'writing' }
D3BranchTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'kind' put: construct.
	aDictionary at: 'condition' put: condition.
	aDictionary at: 'outcome' put: outcome.
	self put: pattern at: 'pattern' in: aDictionary
]
