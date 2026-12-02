"
I am the end of the program (`end` in the JSON): its `reason` ('exited', 'terminated'...), its `exitCode`, the number of debugger `steps` of the collection and the `message` of the debugger, if any.
"
Class {
	#name : 'D3EndTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'reason',
		'exitCode',
		'steps',
		'message'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3EndTrace class >> type [

	^ 'end'
]

{ #category : 'accessing' }
D3EndTrace >> exitCode [

	^ exitCode
]

{ #category : 'testing' }
D3EndTrace >> isEnd [

	^ true
]

{ #category : 'comparing' }
D3EndTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ reason = anEntry reason and: [ exitCode = anEntry exitCode ] ]
]

{ #category : 'comparing' }
D3EndTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ true ]
]

{ #category : 'accessing' }
D3EndTrace >> message [

	^ message
]

{ #category : 'printing' }
D3EndTrace >> printDetailsOn: aStream [

	aStream space; nextPutAll: reason; nextPutAll: ' (exit code '; print: exitCode; nextPut: $)
]

{ #category : 'reading' }
D3EndTrace >> readSpecificFrom: aDictionary [

	reason := self textAt: 'reason' in: aDictionary.
	exitCode := aDictionary at: 'exit_code' ifAbsent: [ nil ].
	steps := aDictionary at: 'steps' ifAbsent: [ nil ].
	message := aDictionary at: 'message' ifAbsent: [ nil ]
]

{ #category : 'accessing' }
D3EndTrace >> reason [

	^ reason
]

{ #category : 'accessing' }
D3EndTrace >> steps [

	^ steps
]

{ #category : 'writing' }
D3EndTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'reason' put: reason.
	aDictionary at: 'exit_code' put: exitCode.
	aDictionary at: 'steps' put: steps.
	aDictionary at: 'message' put: message
]
