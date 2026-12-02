"
I am something the program wrote (`output` in the JSON): `output`, on `category` ('stdout', 'stderr', 'console').
"
Class {
	#name : 'D3OutputTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'category',
		'output'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3OutputTrace class >> type [

	^ 'output'
]

{ #category : 'accessing' }
D3OutputTrace >> category [

	^ category
]

{ #category : 'comparing' }
D3OutputTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ output = anEntry output ]
]

{ #category : 'testing' }
D3OutputTrace >> isOutput [

	^ true
]

{ #category : 'comparing' }
D3OutputTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ category = anEntry category ]
]

{ #category : 'accessing' }
D3OutputTrace >> output [

	^ output
]

{ #category : 'printing' }
D3OutputTrace >> printDetailsOn: aStream [

	aStream nextPutAll: ' ['; nextPutAll: category; nextPutAll: '] '; print: output
]

{ #category : 'reading' }
D3OutputTrace >> readSpecificFrom: aDictionary [

	category := self textAt: 'category' in: aDictionary.
	output := self textAt: 'output' in: aDictionary
]

{ #category : 'writing' }
D3OutputTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'category' put: category.
	aDictionary at: 'output' put: output
]
