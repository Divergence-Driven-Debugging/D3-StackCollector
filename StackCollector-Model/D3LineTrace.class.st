"
I am the execution of a line (`line` in the JSON), at `executedCode`.
"
Class {
	#name : 'D3LineTrace',
	#superclass : 'D3TraceEntry',
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3LineTrace class >> type [

	^ 'line'
]

{ #category : 'testing' }
D3LineTrace >> isLine [

	^ true
]

{ #category : 'printing' }
D3LineTrace >> printDetailsOn: aStream [

	executedCode ifNotNil: [ aStream space; print: executedCode ]
]
