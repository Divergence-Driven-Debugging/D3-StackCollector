"
I am an answer of `D3TraceDebugger` to the D3 web API server, which writes it with `toJSON`: `contents` is the JSON to send, as dictionaries and arrays (the D3Value in it are written by their `stonOn:`).
"
Class {
	#name : 'D3TraceDebuggerAnswer',
	#superclass : 'Object',
	#instVars : [
		'contents'
	],
	#category : 'StackCollector-WebAPI',
	#package : 'StackCollector-WebAPI'
}

{ #category : 'instance creation' }
D3TraceDebuggerAnswer class >> contents: anObject [

	^ self new
		  setContents: anObject;
		  yourself
]

{ #category : 'accessing' }
D3TraceDebuggerAnswer >> asDictionary [

	^ contents
]

{ #category : 'accessing' }
D3TraceDebuggerAnswer >> contents [

	^ contents
]

{ #category : 'initialization' }
D3TraceDebuggerAnswer >> setContents: anObject [

	contents := anObject
]

{ #category : 'json' }
D3TraceDebuggerAnswer >> toJSON [

	^ STONJSON toStringPretty: contents
]
