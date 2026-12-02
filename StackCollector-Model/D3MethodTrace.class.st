"
I am the activation of a call (`method` in the JSON): the frame of `selector` started for `receiver`. My `call` is the `D3MessageTrace` I activate.
"
Class {
	#name : 'D3MethodTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'selector',
		'sender',
		'receiver'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3MethodTrace class >> type [

	^ 'method'
]

{ #category : 'comparing' }
D3MethodTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ self value: receiver isEquivalentTo: anEntry receiver ]
]

{ #category : 'testing' }
D3MethodTrace >> isMethod [

	^ true
]

{ #category : 'comparing' }
D3MethodTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ selector = anEntry selector ]
]

{ #category : 'printing' }
D3MethodTrace >> printDetailsOn: aStream [

	aStream space; nextPutAll: selector
]

{ #category : 'reading' }
D3MethodTrace >> readSpecificFrom: aDictionary [

	selector := self textAt: 'method_name' in: aDictionary.
	sender := self valueAt: 'sender' in: aDictionary.
	receiver := self valueAt: 'receiver' in: aDictionary
]

{ #category : 'accessing' }
D3MethodTrace >> receiver [

	^ receiver
]

{ #category : 'accessing' }
D3MethodTrace >> referencedValues [
	"The values of the debuggee I refer to"

	^ ({ sender. receiver }) select: [ :each | each notNil ]
]

{ #category : 'accessing' }
D3MethodTrace >> selector [

	^ selector
]

{ #category : 'accessing' }
D3MethodTrace >> sender [

	^ sender
]

{ #category : 'writing' }
D3MethodTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'method_name' put: selector.
	aDictionary at: 'sender' put: (self jsonOf: sender).
	aDictionary at: 'receiver' put: (self jsonOf: receiver)
]
