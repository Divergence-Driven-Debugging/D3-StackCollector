"
I am an import statement (`import` in the JSON): `statement`. The execution of the module imported is the next message, marked `import`.
"
Class {
	#name : 'D3ImportTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'statement'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3ImportTrace class >> type [

	^ 'import'
]

{ #category : 'testing' }
D3ImportTrace >> isImport [

	^ true
]

{ #category : 'comparing' }
D3ImportTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ statement = anEntry statement ]
]

{ #category : 'printing' }
D3ImportTrace >> printDetailsOn: aStream [

	aStream space; nextPutAll: statement
]

{ #category : 'reading' }
D3ImportTrace >> readSpecificFrom: aDictionary [

	statement := self textAt: 'statement' in: aDictionary
]

{ #category : 'accessing' }
D3ImportTrace >> statement [

	^ statement
]

{ #category : 'writing' }
D3ImportTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'statement' put: statement
]
