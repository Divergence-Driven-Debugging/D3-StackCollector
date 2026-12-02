"
I am a D3 execution trace rebuilt as objects, from its JSON (a file written by the collector) or from the dictionaries answered by `TraceCollector` in the image. I follow Echo's `EchoTraceModel`:

```
model := D3TraceModel fromFile: 'traces/demo.json'.
model treeString.                 ""the tree of the calls""
(model traceAt: 12) call.         ""the D3MessageTrace of the call of entry 12""
model objectsAt: 40.              ""the state of the objects at entry 40""
model historyOf: (model traceAt: 11) receiver.   ""the entries about an object""
model first next nextInCall.      ""walking the trace (see D3TraceEntry)""
```

Reading is done in two passes: one entry per dictionary, of the class of its type (`D3TraceEntry class>>#fromJson:classes:`), then the ids the entries refer to (`call_id`, `resumes`, `message_id`, `exception_id`) are replaced by these entries. The tree of the calls follows: each entry is a child of its call; the entries without a call (the first call, the outputs, the end) are the `roots`.

`asJsonArray` answers the JSON the model was read from, unchanged.

I can take the place of an `EchoTraceModel` in Echo's analysis and in the D3 web API server: `methods`, `assignments`, `traces`, `objectsByOidAt:`, `codebase` and `symbolsToJSON` are what `EchoDivergenceAnalysis`, `EchoAPI`, `EchoD3Response` and `EchoObjectsResponse` use:

```
ref := D3TraceModel fromFile: 'traces/v1.json' sourceDir: '/path/to/v1'.
mod := D3TraceModel fromFile: 'traces/v2.json' sourceDir: '/path/to/v2'.
analyseur := EchoDivergenceAnalysis reference: ref modified: mod. analyseur analyse.
api := EchoAPI new model: analyseur; yourself.
server := D3WebAPIServer start.
server debugger: (api buildPages; yourself)
```
"
Class {
	#name : 'D3TraceModel',
	#superclass : 'Object',
	#instVars : [
		'traces',
		'byId',
		'roots',
		'codebase'
	],
	#category : 'StackCollector-Model-Model',
	#package : 'StackCollector-Model',
	#tag : 'Model'
}

{ #category : 'instance creation' }
D3TraceModel class >> fromFile: aFileReferenceOrPath [

	^ self fromString: aFileReferenceOrPath asFileReference contents
]

{ #category : 'instance creation' }
D3TraceModel class >> fromFile: aFileReferenceOrPath sourceDir: aDirectory [
	"As EchoTraceModel: the trace, with the source code of its entries, read in aDirectory
	 (the project traced)"

	^ (self fromFile: aFileReferenceOrPath)
		  codebase: aDirectory;
		  yourself
]

{ #category : 'instance creation' }
D3TraceModel class >> fromJsonArray: aCollection [
	"aCollection of dictionaries: the JSON trace parsed, or the result of a TraceCollector"

	^ self new
		  loadFromArray: aCollection;
		  yourself
]

{ #category : 'instance creation' }
D3TraceModel class >> fromString: aString [

	^ self fromJsonArray: (STONJSON fromString: aString)
]

{ #category : 'instance creation' }
D3TraceModel class >> fromTrace: aCollection sourceDir: aDirectory [
	"aCollection is what a TraceCollector has just collected from the DAP adapter: no file.
	 aDirectory is the project traced, where the source code of the entries is read"

	^ (self fromJsonArray: aCollection)
		  codebase: aDirectory;
		  yourself
]

{ #category : 'json' }
D3TraceModel >> asJsonArray [
	"The JSON trace I was read from"

	^ (traces collect: [ :each | each asDictionary ]) asArray
]

{ #category : 'json' }
D3TraceModel >> asJsonString [

	^ STONJSON toStringPretty: self asJsonArray
]

{ #category : 'querying' }
D3TraceModel >> assignments [

	^ self select: [ :each | each isAssignment ]
]

{ #category : 'loading' }
D3TraceModel >> buildTree [
	"Each entry is a child of its call (call_id); the others are the roots"

	roots := OrderedCollection new.
	traces do: [ :each |
		(each call isKindOf: D3TraceEntry)
			ifTrue: [ each call addChild: each ]
			ifFalse: [ roots add: each ] ]
]

{ #category : 'querying' }
D3TraceModel >> calls [
	"As EchoTraceModel: one entry per call"

	^ self messages
]

{ #category : 'sources' }
D3TraceModel >> codebase [
	"The directory of the project traced (a path), served by the D3 web API"

	^ codebase
]

{ #category : 'sources' }
D3TraceModel >> codebase: aDirectory [
	"The directory of the project traced; the source code of the entries is read there"

	codebase := aDirectory ifNotNil: [ aDirectory asFileReference fullName ].
	(aDirectory notNil and: [ aDirectory asFileReference isDirectory ]) ifTrue: [
		self resolveSourcesIn: aDirectory ]
]

{ #category : 'querying' }
D3TraceModel >> countsByKind [
	"kind -> number of entries"

	| counts |
	counts := Dictionary new.
	traces do: [ :each |
		counts at: each kind put: (counts at: each kind ifAbsent: [ 0 ]) + 1 ].
	^ counts
]

{ #category : 'querying' }
D3TraceModel >> end [

	^ traces detect: [ :each | each isEnd ] ifNone: [ nil ]
]

{ #category : 'querying' }
D3TraceModel >> exceptions [

	^ self select: [ :each | each isException ]
]

{ #category : 'accessing' }
D3TraceModel >> first [
	"Where to start walking the trace with next, nextInCall..."

	^ traces ifNotEmpty: [ traces first ] ifEmpty: [ nil ]
]

{ #category : 'accessing' }
D3TraceModel >> last [
	"Where to start walking the trace backward with previous, previousInCall..."

	^ traces ifNotEmpty: [ traces last ] ifEmpty: [ nil ]
]

{ #category : 'loading' }
D3TraceModel >> loadFromArray: aCollection [

	| classes |
	classes := D3TraceEntry classesByType.
	traces := (aCollection collect: [ :each |
		           D3TraceEntry fromJson: each classes: classes ])
		          asOrderedCollection.
	byId := Dictionary new.
	traces do: [ :each | byId at: each id put: each ].
	traces overlappingPairsDo: [ :before :after |
		before next: after.
		after previous: before ].
	traces do: [ :each | each resolveLinksIn: self ].
	self buildTree
]

{ #category : 'querying' }
D3TraceModel >> messages [

	^ self select: [ :each | each isMessage ]
]

{ #category : 'querying' }
D3TraceModel >> methods [

	^ self select: [ :each | each isMethod ]
]

{ #category : 'querying' }
D3TraceModel >> mutations [

	^ self select: [ :each | each isMutation ]
]

{ #category : 'symbols' }
D3TraceModel >> newValueOf: anAssignmentOrDeletion [

	^ anAssignmentOrDeletion isAssignment ifTrue: [ anAssignmentOrDeletion newValue ]
]

{ #category : 'printing' }
D3TraceModel >> printOn: aStream [

	aStream nextPutAll: 'D3TraceModel('; print: traces size; nextPutAll: ' traces)'
]

{ #category : 'printing' }
D3TraceModel >> renderTrace: anEntry indent: anInteger on: aStream [

	anInteger timesRepeat: [ aStream nextPutAll: '--|' ].
	aStream print: anEntry; nextPut: Character lf.
	anEntry children do: [ :each |
		self renderTrace: each indent: anInteger + 1 on: aStream ]
]

{ #category : 'loading' }
D3TraceModel >> resolve: anId [
	"The entry of id anId, or anId itself when the trace has no such entry"

	anId ifNil: [ ^ nil ].
	^ byId at: anId ifAbsent: [ anId ]
]

{ #category : 'sources' }
D3TraceModel >> resolveSourcesIn: aDirectory [
	"Set the source of each entry: its line in its file, relative to aDirectory (the project)"

	| lines |
	lines := Dictionary new.
	traces do: [ :each |
		(each file notNil and: [ each line notNil ]) ifTrue: [
			| fileLines |
			fileLines := lines at: each file ifAbsentPut: [
				             | file |
				             file := aDirectory asFileReference resolveString: each file.
				             file exists
					             ifTrue: [ file contents lines ]
					             ifFalse: [ #(  ) ] ].
			(each line between: 1 and: fileLines size) ifTrue: [
				each source: (fileLines at: each line) trimBoth ] ] ]
]

{ #category : 'querying' }
D3TraceModel >> returns [

	^ self select: [ :each | each isReturn ]
]

{ #category : 'accessing' }
D3TraceModel >> roots [

	^ roots
]

{ #category : 'querying' }
D3TraceModel >> select: aBlock [

	^ traces select: aBlock
]

{ #category : 'accessing' }
D3TraceModel >> size [

	^ traces size
]

{ #category : 'accessing' }
D3TraceModel >> traceAt: anId [

	^ byId at: anId ifAbsent: [ nil ]
]

{ #category : 'accessing' }
D3TraceModel >> traces [

	^ traces
]

{ #category : 'querying' }
D3TraceModel >> tracesOfKind: aString [

	^ self select: [ :each | each kind = aString ]
]

{ #category : 'printing' }
D3TraceModel >> treeString [

	^ String streamContents: [ :stream |
		  roots do: [ :each | self renderTrace: each indent: 0 on: stream ] ]
]

{ #category : 'json' }
D3TraceModel >> writeToFile: aFileReferenceOrPath [
	"Write my JSON trace, that fromFile: reads back. A relative path is relative to the
	 working directory (the directory of the image, when it is opened by Pharo Launcher)"

	| file |
	file := aFileReferenceOrPath asFileReference.
	file parent ensureCreateDirectory.
	file
		ensureDelete;
		writeStreamDo: [ :stream | stream nextPutAll: self asJsonString ].
	^ file
]
