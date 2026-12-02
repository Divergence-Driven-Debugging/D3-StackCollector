"
I am the handling of an exception (`exception_handled` in the JSON): `exception` (a D3ExceptionTrace), of `exceptionClass`, was caught where I am.
"
Class {
	#name : 'D3ExceptionHandledTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'exceptionClass',
		'exception'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3ExceptionHandledTrace class >> type [

	^ 'exception_handled'
]

{ #category : 'accessing' }
D3ExceptionHandledTrace >> exception [

	^ exception
]

{ #category : 'accessing' }
D3ExceptionHandledTrace >> exceptionClass [

	^ exceptionClass
]

{ #category : 'testing' }
D3ExceptionHandledTrace >> isExceptionHandled [

	^ true
]

{ #category : 'comparing' }
D3ExceptionHandledTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ exceptionClass = anEntry exceptionClass ]
]

{ #category : 'printing' }
D3ExceptionHandledTrace >> printDetailsOn: aStream [

	aStream space; nextPutAll: exceptionClass
]

{ #category : 'reading' }
D3ExceptionHandledTrace >> readSpecificFrom: aDictionary [

	exceptionClass := self textAt: 'exception_class' in: aDictionary.
	exception := aDictionary at: 'exception_id' ifAbsent: [ nil ]
]

{ #category : 'reading' }
D3ExceptionHandledTrace >> resolveLinksIn: aModel [

	super resolveLinksIn: aModel.
	exception := aModel resolve: exception
]

{ #category : 'writing' }
D3ExceptionHandledTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'exception_class' put: exceptionClass.
	aDictionary at: 'exception_id' put: (self idOf: exception)
]
