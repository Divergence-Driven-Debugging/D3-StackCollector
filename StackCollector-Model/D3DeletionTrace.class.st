"
I am the deletion of a binding (`deletion` in the JSON, `del` in Python): `variable` was bound to `oldValue`. `object` is the object whose attribute or item was deleted, nil for a local variable.
"
Class {
	#name : 'D3DeletionTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'variable',
		'object',
		'oldValue'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3DeletionTrace class >> type [

	^ 'deletion'
]

{ #category : 'testing' }
D3DeletionTrace >> isDeletion [

	^ true
]

{ #category : 'comparing' }
D3DeletionTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ self value: object isEquivalentTo: anEntry object ]
]

{ #category : 'comparing' }
D3DeletionTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ variable = anEntry variable ]
]

{ #category : 'accessing' }
D3DeletionTrace >> object [

	^ object
]

{ #category : 'accessing' }
D3DeletionTrace >> oldValue [

	^ oldValue
]

{ #category : 'printing' }
D3DeletionTrace >> printDetailsOn: aStream [

	aStream nextPutAll: ' del '.
	object ifNotNil: [ aStream print: object; nextPut: $. ].
	aStream nextPutAll: variable
]

{ #category : 'reading' }
D3DeletionTrace >> readSpecificFrom: aDictionary [

	variable := self textAt: 'variable' in: aDictionary.
	object := self valueAt: 'object' in: aDictionary.
	oldValue := self valueAt: 'old_value' in: aDictionary
]

{ #category : 'accessing' }
D3DeletionTrace >> referencedValues [
	"The values of the debuggee I refer to"

	^ ({ object. oldValue }) select: [ :each | each notNil ]
]

{ #category : 'testing' }
D3DeletionTrace >> targetsObject [
	"True for an attribute or an item of an object, false for a local variable"

	^ object notNil
]

{ #category : 'accessing' }
D3DeletionTrace >> variable [

	^ variable
]

{ #category : 'writing' }
D3DeletionTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'variable' put: variable.
	aDictionary at: 'object' put: (self jsonOf: object).
	aDictionary at: 'old_value' put: (self jsonOf: oldValue)
]
