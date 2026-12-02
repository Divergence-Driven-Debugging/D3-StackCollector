"
I am an entry of a type that the model does not know (a newer collector, another language). I keep my type and all my keys (`extra`), so that the trace is written back unchanged.
"
Class {
	#name : 'D3UnknownTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'type'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'testing' }
D3UnknownTrace >> isUnknown [

	^ true
]

{ #category : 'accessing' }
D3UnknownTrace >> kind [

	^ type
]

{ #category : 'reading' }
D3UnknownTrace >> readSpecificFrom: aDictionary [

	type := self textAt: 'type' in: aDictionary
]
