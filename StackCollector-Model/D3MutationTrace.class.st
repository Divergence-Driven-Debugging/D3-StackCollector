"
I am the change of an object by a native method (`mutation` in the JSON): `selector` (`list.append`...) changed `object`, by the call `message`.
"
Class {
	#name : 'D3MutationTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'selector',
		'object',
		'message'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3MutationTrace class >> type [

	^ 'mutation'
]

{ #category : 'comparing' }
D3MutationTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ self value: object isEquivalentTo: anEntry object ]
]

{ #category : 'testing' }
D3MutationTrace >> isMutation [

	^ true
]

{ #category : 'comparing' }
D3MutationTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ selector = anEntry selector ]
]

{ #category : 'accessing' }
D3MutationTrace >> message [

	^ message
]

{ #category : 'accessing' }
D3MutationTrace >> object [

	^ object
]

{ #category : 'printing' }
D3MutationTrace >> printDetailsOn: aStream [

	aStream space; nextPutAll: selector; nextPutAll: ' on '; print: object
]

{ #category : 'reading' }
D3MutationTrace >> readSpecificFrom: aDictionary [

	selector := self textAt: 'method' in: aDictionary.
	object := self valueAt: 'object' in: aDictionary.
	message := aDictionary at: 'message_id' ifAbsent: [ nil ]
]

{ #category : 'accessing' }
D3MutationTrace >> referencedValues [
	"The values of the debuggee I refer to"

	^ ({ object }) select: [ :each | each notNil ]
]

{ #category : 'reading' }
D3MutationTrace >> resolveLinksIn: aModel [

	super resolveLinksIn: aModel.
	message := aModel resolve: message
]

{ #category : 'accessing' }
D3MutationTrace >> selector [

	^ selector
]

{ #category : 'writing' }
D3MutationTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'method' put: selector.
	aDictionary at: 'object' put: (self jsonOf: object).
	aDictionary at: 'message_id' put: (self idOf: message)
]
