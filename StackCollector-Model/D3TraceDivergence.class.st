"
I am a divergence between two runs, found by `D3DivergenceAnalysis`:
- of `kind` #flow: the runs did not do the same thing (another call, another branch, another number of iterations, an entry missing on one side);
- of `kind` #state: they did the same assignment, or the same call, with values that are not equivalent. For a call, `argument` is the name of the argument that differs: there is one divergence per argument.

`ref` and `mod` are the entries of the reference and of the modified run; one of them is nil when an entry is missing on its side, and its `refAnchor` (or `modAnchor`) is then the entry of that run where the missing entry should be. `reason` says what differs.

A flow divergence covers, on each side, the entries from its anchor to `refEnd` (`modEnd`): what could not be compared after it. When nothing is missing on a side, the region is the anchor alone.
"
Class {
	#name : 'D3TraceDivergence',
	#superclass : 'Object',
	#instVars : [
		'kind',
		'ref',
		'mod',
		'refAnchor',
		'modAnchor',
		'refEnd',
		'modEnd',
		'reason',
		'argument'
	],
	#category : 'StackCollector-Model-Divergence',
	#package : 'StackCollector-Model',
	#tag : 'Divergence'
}

{ #category : 'instance creation' }
D3TraceDivergence class >> argument: aString of: aRefMessage with: aModMessage [
	"The same call, given another value for the argument aString"

	^ self new
		  setKind: #state ref: aRefMessage mod: aModMessage reason: 'other argument';
		  setArgument: aString;
		  yourself
]

{ #category : 'instance creation' }
D3TraceDivergence class >> flow: aRefEntry with: aModEntry reason: aString [

	^ self new
		  setKind: #flow ref: aRefEntry mod: aModEntry reason: aString;
		  yourself
]

{ #category : 'instance creation' }
D3TraceDivergence class >> state: aRefEntry with: aModEntry [

	^ self new
		  setKind: #state ref: aRefEntry mod: aModEntry reason: 'other value';
		  yourself
]

{ #category : 'accessing' }
D3TraceDivergence >> argument [
	"The name of the argument that differs, nil when I am not about a call"

	^ argument
]

{ #category : 'printing' }
D3TraceDivergence >> context [
	"For a state divergence: 'variable : value | variable : value' (as Echo)"

	^ (self sideOf: ref) , ' | ' , (self sideOf: mod)
]

{ #category : 'printing' }
D3TraceDivergence >> displayName [

	kind = #state ifTrue: [ ^ self stateName ].
	^ (self nameOf: ref) , ' / ' , (self nameOf: mod)
]

{ #category : 'testing' }
D3TraceDivergence >> isFlow [

	^ kind = #flow
]

{ #category : 'testing' }
D3TraceDivergence >> isState [

	^ kind = #state
]

{ #category : 'accessing' }
D3TraceDivergence >> kind [

	^ kind
]

{ #category : 'accessing' }
D3TraceDivergence >> mod [
	"The entry of the modified run, nil if it is missing"

	^ mod
]

{ #category : 'accessing' }
D3TraceDivergence >> modAnchor [
	"The entry of the modified run to show"

	^ modAnchor ifNil: [ mod ]
]

{ #category : 'accessing' }
D3TraceDivergence >> modAnchor: anEntry [

	modAnchor := anEntry
]

{ #category : 'accessing' }
D3TraceDivergence >> modEnd [
	"The last entry of the region of the modified run"

	^ modEnd ifNil: [ self modAnchor ]
]

{ #category : 'accessing' }
D3TraceDivergence >> modEnd: anEntry [

	modEnd := anEntry
]

{ #category : 'printing' }
D3TraceDivergence >> nameOf: anEntry [

	anEntry ifNil: [ ^ '(missing)' ].
	(anEntry isMessage or: [ anEntry isMethod or: [ anEntry isReturn ] ]) ifTrue: [
		^ anEntry selector ].
	anEntry isLoop ifTrue: [
		^ anEntry construct , ' (' , anEntry condition , ') ' , anEntry event ].
	anEntry isBranch ifTrue: [
		^ anEntry construct , ' (' , anEntry condition , ') -> ' , anEntry outcome printString ].
	(anEntry isAssignment or: [ anEntry isDeletion ]) ifTrue: [ ^ anEntry variable ].
	(anEntry isException or: [ anEntry isExceptionHandled or: [ anEntry isExceptionUncaught ] ])
		ifTrue: [ ^ anEntry kind , ' ' , anEntry exceptionClass ].
	anEntry isOutput ifTrue: [ ^ 'output [' , anEntry category , ']' ].
	anEntry isEnd ifTrue: [ ^ 'end' ].
	^ anEntry executedCode
		  ifNil: [ anEntry kind ]
		  ifNotNil: [ :code | anEntry kind , ' ' , code printString ]
]

{ #category : 'printing' }
D3TraceDivergence >> printOn: aStream [

	aStream nextPutAll: kind; space; nextPutAll: self displayName; nextPutAll: ' ('; nextPutAll: reason; nextPut: $)
]

{ #category : 'accessing' }
D3TraceDivergence >> reason [

	^ reason
]

{ #category : 'accessing' }
D3TraceDivergence >> ref [
	"The entry of the reference run, nil if it is missing"

	^ ref
]

{ #category : 'accessing' }
D3TraceDivergence >> refAnchor [
	"The entry of the reference run to show"

	^ refAnchor ifNil: [ ref ]
]

{ #category : 'accessing' }
D3TraceDivergence >> refAnchor: anEntry [

	refAnchor := anEntry
]

{ #category : 'accessing' }
D3TraceDivergence >> refEnd [
	"The last entry of the region of the reference run"

	^ refEnd ifNil: [ self refAnchor ]
]

{ #category : 'accessing' }
D3TraceDivergence >> refEnd: anEntry [

	refEnd := anEntry
]

{ #category : 'initialization' }
D3TraceDivergence >> setArgument: aString [

	argument := aString
]

{ #category : 'initialization' }
D3TraceDivergence >> setKind: aSymbol ref: aRefEntry mod: aModEntry reason: aString [

	kind := aSymbol.
	ref := aRefEntry.
	mod := aModEntry.
	reason := aString
]

{ #category : 'printing' }
D3TraceDivergence >> sideOf: anEntry [

	anEntry ifNil: [ ^ '(missing)' ].
	argument ifNotNil: [
		^ argument , ' : ' , ((anEntry argumentNamed: argument)
			   ifNil: [ '(missing)' ]
			   ifNotNil: [ :value | value printString ]) ].
	^ anEntry variable , ' : ' , anEntry newValue printString
]

{ #category : 'printing' }
D3TraceDivergence >> stateName [
	"The attribute (Class.name) or the variable assigned, or the argument (function(name))"

	| assignment |
	argument ifNotNil: [ ^ ref callName , '(' , argument , ')' ].
	assignment := ref ifNil: [ mod ].
	assignment ifNil: [ ^ '?' ].
	^ assignment object
		  ifNil: [ assignment variable ]
		  ifNotNil: [ :object | object className , '.' , assignment variable ]
]
