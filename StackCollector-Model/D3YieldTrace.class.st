"
I am a value produced by a generator (`yield` in the JSON): `yieldedValue` (`value` in the JSON).
"
Class {
	#name : 'D3YieldTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'yieldedValue'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3YieldTrace class >> type [

	^ 'yield'
]

{ #category : 'comparing' }
D3YieldTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ self value: yieldedValue isEquivalentTo: anEntry yieldedValue ]
]

{ #category : 'testing' }
D3YieldTrace >> isYield [

	^ true
]

{ #category : 'printing' }
D3YieldTrace >> printDetailsOn: aStream [

	aStream space; print: yieldedValue
]

{ #category : 'reading' }
D3YieldTrace >> readSpecificFrom: aDictionary [

	yieldedValue := self valueAt: 'value' in: aDictionary
]

{ #category : 'accessing' }
D3YieldTrace >> referencedValues [
	"The values of the debuggee I refer to"

	^ ({ yieldedValue }) select: [ :each | each notNil ]
]

{ #category : 'writing' }
D3YieldTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'value' put: (self jsonOf: yieldedValue)
]

{ #category : 'accessing' }
D3YieldTrace >> yieldedValue [

	^ yieldedValue
]
