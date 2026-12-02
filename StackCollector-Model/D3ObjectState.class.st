"
I am the state of an object of the debuggee at a step of the trace, rebuilt by `D3TraceModel>>#objectsByOidAt:` from the assignments of its attributes and items (as Echo's `EchoObjectState`): `slots` maps each name to its last D3Value.
"
Class {
	#name : 'D3ObjectState',
	#superclass : 'Object',
	#instVars : [
		'oid',
		'className',
		'slots',
		'step'
	],
	#category : 'StackCollector-Model-Model',
	#package : 'StackCollector-Model',
	#tag : 'Model'
}

{ #category : 'instance creation' }
D3ObjectState class >> oid: anInteger className: aString [

	^ self new
		  setOid: anInteger className: aString;
		  yourself
]

{ #category : 'accessing' }
D3ObjectState >> at: aName [

	^ slots at: aName ifAbsent: [ nil ]
]

{ #category : 'accessing' }
D3ObjectState >> at: aName put: aValue [

	^ slots at: aName put: aValue
]

{ #category : 'accessing' }
D3ObjectState >> className [

	^ className
]

{ #category : 'accessing' }
D3ObjectState >> oid [

	^ oid
]

{ #category : 'printing' }
D3ObjectState >> printOn: aStream [

	aStream nextPutAll: className; nextPut: $#; print: oid; space; print: slots
]

{ #category : 'accessing' }
D3ObjectState >> removeSlot: aName [

	slots removeKey: aName ifAbsent: [ nil ]
]

{ #category : 'initialization' }
D3ObjectState >> setOid: anInteger className: aString [

	oid := anInteger.
	className := aString.
	slots := Dictionary new
]

{ #category : 'accessing' }
D3ObjectState >> slotNames [

	^ slots keys
]

{ #category : 'accessing' }
D3ObjectState >> slots [

	^ slots
]

{ #category : 'accessing' }
D3ObjectState >> step [
	"The id of the entry at which I am the state"

	^ step
]

{ #category : 'accessing' }
D3ObjectState >> step: anInteger [

	step := anInteger
]
