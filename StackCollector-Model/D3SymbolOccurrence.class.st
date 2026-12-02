"
I am a name seen in a trace, in a method (as Echo's `EchoSymbolOccurrence`, with the same JSON, served by the D3 web API): `name`, of `nature` (#method, #argument, #localVariable, #instanceVariable, #class), seen `count` times in `method`, in the entries `traceIds`, bound to objects of the classes `valueClasses`.
"
Class {
	#name : 'D3SymbolOccurrence',
	#superclass : 'Object',
	#instVars : [
		'name',
		'nature',
		'method',
		'valueClasses',
		'count',
		'traceIds'
	],
	#category : 'StackCollector-Model-Model',
	#package : 'StackCollector-Model',
	#tag : 'Model'
}

{ #category : 'instance creation' }
D3SymbolOccurrence class >> name: aName nature: aNature method: aMethod [

	^ self new
		  setName: aName nature: aNature method: aMethod;
		  yourself
]

{ #category : 'adding' }
D3SymbolOccurrence >> addTraceId: anId [

	anId ifNotNil: [ traceIds add: anId ]
]

{ #category : 'adding' }
D3SymbolOccurrence >> addValue: aValue [
	"Only the classes of the objects, as Echo"

	(aValue notNil and: [ aValue isPrimitive not and: [ aValue className notNil ] ])
		ifTrue: [ valueClasses add: aValue className ]
]

{ #category : 'json' }
D3SymbolOccurrence >> asJsonDictionary [

	^ OrderedDictionary new
		  at: 'name' put: name;
		  at: 'nature' put: nature asString;
		  at: 'method' put: method;
		  at: 'valueClasses' put: valueClasses asSortedCollection asArray;
		  at: 'count' put: count;
		  at: 'traceIds' put: self traceIds;
		  yourself
]

{ #category : 'accessing' }
D3SymbolOccurrence >> count [

	^ count
]

{ #category : 'adding' }
D3SymbolOccurrence >> countOnce [

	count := count + 1
]

{ #category : 'accessing' }
D3SymbolOccurrence >> method [
	"The selector of the method where I am seen"

	^ method
]

{ #category : 'accessing' }
D3SymbolOccurrence >> name [

	^ name
]

{ #category : 'accessing' }
D3SymbolOccurrence >> nature [

	^ nature
]

{ #category : 'printing' }
D3SymbolOccurrence >> printOn: aStream [

	aStream nextPutAll: name; nextPutAll: ' ('; nextPutAll: nature asString; nextPutAll: ') @'; nextPutAll: method.
	count > 1 ifTrue: [ aStream nextPutAll: '  x'; print: count ].
	valueClasses ifNotEmpty: [
		aStream nextPutAll: '  -> {'; nextPutAll: (', ' join: valueClasses asSortedCollection); nextPut: $} ]
]

{ #category : 'initialization' }
D3SymbolOccurrence >> setName: aName nature: aNature method: aMethod [

	name := aName.
	nature := aNature.
	method := aMethod.
	valueClasses := Set new.
	traceIds := Set new.
	count := 0
]

{ #category : 'json' }
D3SymbolOccurrence >> toJSON [

	^ STONJSON toStringPretty: self asJsonDictionary
]

{ #category : 'accessing' }
D3SymbolOccurrence >> traceIds [
	"The ids of the entries where I am seen, sorted"

	^ traceIds asSortedCollection asArray
]

{ #category : 'accessing' }
D3SymbolOccurrence >> valueClasses [

	^ valueClasses
]
