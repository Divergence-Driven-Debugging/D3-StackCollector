"
I am a value of the debuggee, as the trace saw it: an object of class `className`, of identity `oid` (its hash in the trace, `id()` in Python), whose state was `text`, a structural representation (`Item(name='apple', price=1.5)`, `[1, 2]`, `'two'`) that does not depend on memory addresses.

I play the role of Echo's `EchoReference`, for every value: a string or an integer keeps its hash as well. `literal` answers the Pharo value of a Python literal (int, float, str, bool, None).

When the trace could not read a value without running code of the debuggee (a property...), I only know why: `unreadable`.

Comparing:
- `=` is the identity in the run: the same object (same class and oid), whatever its state at that moment;
- `isEquivalentTo:` compares two runs: same class and same structure, whatever the oid (it differs from one run to the other).
"
Class {
	#name : 'D3Value',
	#superclass : 'Object',
	#instVars : [
		'className',
		'hashString',
		'text',
		'unreadable'
	],
	#category : 'StackCollector-Model-Values',
	#package : 'StackCollector-Model',
	#tag : 'Values'
}

{ #category : 'instance creation' }
D3Value class >> className: aString hash: aHashString text: aText [

	^ self new
		  setClassName: aString hash: aHashString text: aText;
		  yourself
]

{ #category : 'instance creation' }
D3Value class >> fromJson: aDictionary [
	"A value of the JSON trace: {class, hash, value} or {unreadable}; nil for null"

	aDictionary ifNil: [ ^ nil ].
	^ self new
		  readFrom: aDictionary;
		  yourself
]

{ #category : 'comparing' }
D3Value >> = anObject [
	"The same object of the debuggee (same class and oid), whatever its state"

	self == anObject ifTrue: [ ^ true ].
	^ self class = anObject class and: [
		  self oid notNil and: [
			  self oid = anObject oid and: [ className = anObject className ] ] ]
]

{ #category : 'json' }
D3Value >> asJson [

	| dictionary |
	dictionary := Dictionary new.
	className ifNotNil: [ dictionary at: 'class' put: className ].
	hashString ifNotNil: [ dictionary at: 'hash' put: hashString ].
	text ifNotNil: [ dictionary at: 'value' put: text ].
	unreadable ifNotNil: [ dictionary at: 'unreadable' put: unreadable ].
	^ dictionary
]

{ #category : 'accessing' }
D3Value >> className [

	^ className
]

{ #category : 'comparing' }
D3Value >> hash [

	^ self oid hash bitXor: className hash
]

{ #category : 'accessing' }
D3Value >> hashString [
	"The hash as written in the trace"

	^ hashString
]

{ #category : 'testing' }
D3Value >> isEquivalentTo: anObject [
	"The same structure in two runs: same class, same representation (the oids differ)"

	^ (anObject isKindOf: D3Value) and: [
		  className = anObject className and: [
			  text = anObject text and: [ unreadable = anObject unreadable ] ] ]
]

{ #category : 'testing' }
D3Value >> isNone [

	^ className = 'NoneType'
]

{ #category : 'testing' }
D3Value >> isPrimitive [

	^ #( 'int' 'float' 'complex' 'str' 'bytes' 'bool' 'NoneType' ) includes: className
]

{ #category : 'testing' }
D3Value >> isReadable [

	^ unreadable isNil
]

{ #category : 'accessing' }
D3Value >> literal [
	"The Pharo value of a Python literal (int, float, str, bool, None), myself otherwise
	 (an object, or a string truncated by the trace)"

	text ifNil: [ ^ self ].
	className = 'NoneType' ifTrue: [ ^ nil ].
	className = 'bool' ifTrue: [ ^ text = 'True' ].
	className = 'int' ifTrue: [ ^ text asInteger ifNil: [ self ] ].
	className = 'float' ifTrue: [
		^ [ Float readFrom: text ]
			  on: Error
			  do: [ self ] ].
	className = 'str' ifTrue: [ ^ self pythonString ifNil: [ self ] ].
	^ self
]

{ #category : 'accessing' }
D3Value >> oid [
	"The identity of the object in the run, an integer"

	^ hashString isString
		  ifTrue: [ hashString asInteger ]
		  ifFalse: [ hashString ]
]

{ #category : 'printing' }
D3Value >> printOn: aStream [

	unreadable ifNotNil: [
		^ aStream nextPutAll: '<unreadable: '; nextPutAll: unreadable; nextPut: $> ].
	aStream nextPutAll: (text ifNil: [ className ]).
	hashString ifNotNil: [ aStream nextPut: $#; nextPutAll: hashString asString ]
]

{ #category : 'private' }
D3Value >> pythonString [
	"The contents of the repr of a Python string ('it\'s' or ""two""), nil when truncated"

	| quote |
	text size < 2 ifTrue: [ ^ nil ].
	quote := text first.
	((quote = $' or: [ quote = $" ]) and: [ text last = quote ]) ifFalse: [ ^ nil ].
	^ String streamContents: [ :out |
		  | in |
		  in := (text copyFrom: 2 to: text size - 1) readStream.
		  [ in atEnd ] whileFalse: [
			  | char |
			  char := in next.
			  (char = $\ and: [ in atEnd not ])
				  ifTrue: [
					  char := in next.
					  out nextPut: (char = $n
							   ifTrue: [ Character lf ]
							   ifFalse: [
								   char = $t
									   ifTrue: [ Character tab ]
									   ifFalse: [ char ] ]) ]
				  ifFalse: [ out nextPut: char ] ] ]
]

{ #category : 'reading' }
D3Value >> readFrom: aDictionary [

	className := aDictionary at: 'class' ifAbsent: [ nil ].
	hashString := aDictionary at: 'hash' ifAbsent: [ nil ].
	text := aDictionary at: 'value' ifAbsent: [ nil ].
	unreadable := aDictionary at: 'unreadable' ifAbsent: [ nil ]
]

{ #category : 'initialization' }
D3Value >> setClassName: aString hash: aHashString text: aText [

	className := aString.
	hashString := aHashString.
	text := aText
]

{ #category : 'json' }
D3Value >> stonOn: aWriter [
	"STON, and STONJSON, write me as the D3 web API serves a value (EchoObjectsResponse):
	 the literal of a primitive value, a reference {kind, className, oid} for an object.
	 The JSON trace does not use this: it writes asJson"

	| literal |
	unreadable ifNotNil: [
		^ aWriter writeMap: (OrderedDictionary new
				   at: 'kind' put: 'unreadable';
				   at: 'reason' put: unreadable;
				   yourself) ].
	self isPrimitive ifTrue: [
		literal := self literal.
		^ literal == self
			  ifTrue: [ text stonOn: aWriter ]
			  ifFalse: [ literal stonOn: aWriter ] ].
	aWriter writeMap: (OrderedDictionary new
			 at: 'kind' put: 'reference';
			 at: 'className' put: className;
			 at: 'oid' put: self oid;
			 yourself)
]

{ #category : 'accessing' }
D3Value >> text [
	"The structural representation of the value (the key 'value' of the JSON)"

	^ text
]

{ #category : 'accessing' }
D3Value >> unreadable [
	"Why the trace could not read the value, nil when it could"

	^ unreadable
]
