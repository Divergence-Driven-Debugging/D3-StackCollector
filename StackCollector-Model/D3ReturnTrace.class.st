"
I am the end of a call (`return` in the JSON): my `call` is the message that ends. `returnValue` is what it answered (nil when unknown), `via` says how it ended: 'return', 'exception' (an exception left the frame), 'yield' (a generator was suspended) or 'end' (the program ended).
"
Class {
	#name : 'D3ReturnTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'selector',
		'receiver',
		'returnValue',
		'via'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3ReturnTrace class >> type [

	^ 'return'
]

{ #category : 'comparing' }
D3ReturnTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ via = anEntry via and: [
		  self value: returnValue isEquivalentTo: anEntry returnValue ] ]
]

{ #category : 'testing' }
D3ReturnTrace >> isReturn [

	^ true
]

{ #category : 'comparing' }
D3ReturnTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ selector = anEntry selector ]
]

{ #category : 'testing' }
D3ReturnTrace >> isSuspension [
	"True when a yield suspended the frame of a generator, which will be resumed"

	^ via = 'yield'
]

{ #category : 'navigating' }
D3ReturnTrace >> message [
	"The message of the call that ends"

	^ call
]

{ #category : 'printing' }
D3ReturnTrace >> printDetailsOn: aStream [

	aStream space; nextPutAll: selector; nextPutAll: ' -> '; print: returnValue;
		nextPutAll: ' via '; nextPutAll: via
]

{ #category : 'reading' }
D3ReturnTrace >> readSpecificFrom: aDictionary [

	selector := self textAt: 'method_name' in: aDictionary.
	receiver := self valueAt: 'receiver' in: aDictionary.
	returnValue := self valueAt: 'return_value' in: aDictionary.
	via := self textAt: 'via' in: aDictionary
]

{ #category : 'accessing' }
D3ReturnTrace >> receiver [

	^ receiver
]

{ #category : 'accessing' }
D3ReturnTrace >> referencedValues [
	"The values of the debuggee I refer to"

	^ ({ receiver. returnValue }) select: [ :each | each notNil ]
]

{ #category : 'accessing' }
D3ReturnTrace >> returnValue [

	^ returnValue
]

{ #category : 'accessing' }
D3ReturnTrace >> selector [

	^ selector
]

{ #category : 'accessing' }
D3ReturnTrace >> via [

	^ via
]

{ #category : 'writing' }
D3ReturnTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'method_name' put: selector.
	aDictionary at: 'receiver' put: (self jsonOf: receiver).
	aDictionary at: 'return_value' put: (self jsonOf: returnValue).
	aDictionary at: 'via' put: via
]
