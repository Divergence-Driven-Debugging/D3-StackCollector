"
I am an exception that nothing caught (`exception_uncaught` in the JSON): `exception` (a D3ExceptionTrace), of `exceptionClass`, ended the program.
"
Class {
	#name : 'D3ExceptionUncaughtTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'exceptionClass',
		'description',
		'exception'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3ExceptionUncaughtTrace class >> type [

	^ 'exception_uncaught'
]

{ #category : 'accessing' }
D3ExceptionUncaughtTrace >> description [

	^ description
]

{ #category : 'accessing' }
D3ExceptionUncaughtTrace >> exception [

	^ exception
]

{ #category : 'accessing' }
D3ExceptionUncaughtTrace >> exceptionClass [

	^ exceptionClass
]

{ #category : 'comparing' }
D3ExceptionUncaughtTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ description = anEntry description ]
]

{ #category : 'testing' }
D3ExceptionUncaughtTrace >> isExceptionUncaught [

	^ true
]

{ #category : 'comparing' }
D3ExceptionUncaughtTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ exceptionClass = anEntry exceptionClass ]
]

{ #category : 'printing' }
D3ExceptionUncaughtTrace >> printDetailsOn: aStream [

	aStream space; nextPutAll: exceptionClass; nextPutAll: ': '; nextPutAll: description
]

{ #category : 'reading' }
D3ExceptionUncaughtTrace >> readSpecificFrom: aDictionary [

	exceptionClass := self textAt: 'exception_class' in: aDictionary.
	description := self textAt: 'description' in: aDictionary.
	exception := aDictionary at: 'exception_id' ifAbsent: [ nil ]
]

{ #category : 'reading' }
D3ExceptionUncaughtTrace >> resolveLinksIn: aModel [

	super resolveLinksIn: aModel.
	exception := aModel resolve: exception
]

{ #category : 'writing' }
D3ExceptionUncaughtTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'exception_class' put: exceptionClass.
	aDictionary at: 'description' put: description.
	aDictionary at: 'exception_id' put: (self idOf: exception)
]
