"
I am the place where an entry of the trace happened (`executed_code` in the JSON): a `file` (relative to the project), a `line` and a `column`, both 1-based. The column is nil when the trace does not know it.
"
Class {
	#name : 'D3CodeLocation',
	#superclass : 'Object',
	#instVars : [
		'file',
		'line',
		'column'
	],
	#category : 'StackCollector-Model-Values',
	#package : 'StackCollector-Model',
	#tag : 'Values'
}

{ #category : 'instance creation' }
D3CodeLocation class >> file: aString line: aLine column: aColumn [

	^ self new
		  setFile: aString line: aLine column: aColumn;
		  yourself
]

{ #category : 'instance creation' }
D3CodeLocation class >> fromJson: aDictionary [

	aDictionary ifNil: [ ^ nil ].
	^ self
		  file: (aDictionary at: 'file' ifAbsent: [ nil ])
		  line: (aDictionary at: 'line' ifAbsent: [ nil ])
		  column: (aDictionary at: 'column' ifAbsent: [ nil ])
]

{ #category : 'comparing' }
D3CodeLocation >> = anObject [

	^ self class = anObject class and: [
		  file = anObject file and: [
			  line = anObject line and: [ column = anObject column ] ] ]
]

{ #category : 'json' }
D3CodeLocation >> asJson [

	| dictionary |
	dictionary := Dictionary new.
	dictionary at: 'file' put: file; at: 'line' put: line.
	column ifNotNil: [ dictionary at: 'column' put: column ].
	^ dictionary
]

{ #category : 'accessing' }
D3CodeLocation >> column [

	^ column
]

{ #category : 'accessing' }
D3CodeLocation >> file [

	^ file
]

{ #category : 'comparing' }
D3CodeLocation >> hash [

	^ (file hash bitXor: line hash) bitXor: column hash
]

{ #category : 'accessing' }
D3CodeLocation >> line [

	^ line
]

{ #category : 'printing' }
D3CodeLocation >> printOn: aStream [

	aStream nextPutAll: (file ifNil: [ '?' ]); nextPut: $:; print: line.
	column ifNotNil: [ aStream nextPut: $:; print: column ]
]

{ #category : 'initialization' }
D3CodeLocation >> setFile: aString line: aLine column: aColumn [

	file := aString.
	line := aLine.
	column := aColumn
]
