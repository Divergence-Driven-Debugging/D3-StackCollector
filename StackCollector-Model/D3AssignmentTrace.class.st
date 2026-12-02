"
I am a binding (`assignment` in the JSON): `variable` went from `oldValue` to `newValue`. `object` is the object whose attribute or item was assigned, nil for a local variable.
"
Class {
	#name : 'D3AssignmentTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'variable',
		'object',
		'oldValue',
		'newValue'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3AssignmentTrace class >> type [

	^ 'assignment'
]

{ #category : 'comparing' }
D3AssignmentTrace >> hasSameValueAs: anAssignment [
	"Equivalent values, wherever the two assignments are in their runs"

	^ (self value: object isEquivalentTo: anAssignment object) and: [
		  self value: newValue isEquivalentTo: anAssignment newValue ]
]

{ #category : 'testing' }
D3AssignmentTrace >> isAssignment [

	^ true
]

{ #category : 'comparing' }
D3AssignmentTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ depth = anEntry depth
		  and: [ (self value: object isEquivalentTo: anEntry object)
		  and: [ self value: newValue isEquivalentTo: anEntry newValue ] ] ]
]

{ #category : 'comparing' }
D3AssignmentTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ variable = anEntry variable ]
]

{ #category : 'accessing' }
D3AssignmentTrace >> newValue [

	^ newValue
]

{ #category : 'accessing' }
D3AssignmentTrace >> object [

	^ object
]

{ #category : 'accessing' }
D3AssignmentTrace >> oldValue [

	^ oldValue
]

{ #category : 'printing' }
D3AssignmentTrace >> printDetailsOn: aStream [

	aStream space.
	object ifNotNil: [ aStream print: object; nextPut: $. ].
	aStream nextPutAll: variable; nextPutAll: ' := '; print: newValue
]

{ #category : 'reading' }
D3AssignmentTrace >> readSpecificFrom: aDictionary [

	variable := self textAt: 'variable' in: aDictionary.
	object := self valueAt: 'object' in: aDictionary.
	oldValue := self valueAt: 'old_value' in: aDictionary.
	newValue := self valueAt: 'new_value' in: aDictionary
]

{ #category : 'accessing' }
D3AssignmentTrace >> referencedValues [
	"The values of the debuggee I refer to"

	^ ({ object. oldValue. newValue }) select: [ :each | each notNil ]
]

{ #category : 'comparing' }
D3AssignmentTrace >> stateKey [
	"What I assign: an attribute of a class of objects, or a variable of a method"

	^ object
		  ifNil: [ self enclosingSelector , '>>' , variable ]
		  ifNotNil: [ :anObject | anObject className , '.' , variable ]
]

{ #category : 'testing' }
D3AssignmentTrace >> targetsObject [
	"True for an attribute or an item of an object, false for a local variable"

	^ object notNil
]

{ #category : 'accessing' }
D3AssignmentTrace >> variable [

	^ variable
]

{ #category : 'writing' }
D3AssignmentTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'variable' put: variable.
	aDictionary at: 'object' put: (self jsonOf: object).
	aDictionary at: 'old_value' put: (self jsonOf: oldValue).
	aDictionary at: 'new_value' put: (self jsonOf: newValue)
]
