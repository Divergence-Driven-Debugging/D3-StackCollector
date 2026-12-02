"
I am an exception raised (`exception` in the JSON): an instance of `exceptionClass`, with its `description`. The entries `exception_handled` and `exception_uncaught` refer to me.
"
Class {
	#name : 'D3ExceptionTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'exceptionClass',
		'description'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3ExceptionTrace class >> type [

	^ 'exception'
]

{ #category : 'accessing' }
D3ExceptionTrace >> description [

	^ description
]

{ #category : 'accessing' }
D3ExceptionTrace >> exceptionClass [

	^ exceptionClass
]

{ #category : 'comparing' }
D3ExceptionTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ description = anEntry description ]
]

{ #category : 'testing' }
D3ExceptionTrace >> isException [

	^ true
]

{ #category : 'comparing' }
D3ExceptionTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ exceptionClass = anEntry exceptionClass ]
]

{ #category : 'printing' }
D3ExceptionTrace >> printDetailsOn: aStream [

	aStream space; nextPutAll: exceptionClass; nextPutAll: ': '; nextPutAll: description
]

{ #category : 'reading' }
D3ExceptionTrace >> readSpecificFrom: aDictionary [

	exceptionClass := self textAt: 'exception_class' in: aDictionary.
	description := self textAt: 'description' in: aDictionary
]

{ #category : 'writing' }
D3ExceptionTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'exception_class' put: exceptionClass.
	aDictionary at: 'description' put: description
]
