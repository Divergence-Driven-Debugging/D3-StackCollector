"
I am the back end of the D3 web API server (`D3WebAPIServer`, trait `D3TDebugger`) for two runs traced by the collector: a `D3DivergenceAnalysis` of a reference and a modified `D3TraceModel`. I play the role of Echo's `EchoAPI`, with the same JSON for the front:

```
debugger := D3TraceDebugger reference: (D3TraceModel fromFile: 'traces/v1.json' sourceDir: '/path/to/v1')
	modified: (D3TraceModel fromFile: 'traces/v2.json' sourceDir: '/path/to/v2').
server := D3WebAPIServer start.
server debugger: (debugger buildPages; yourself)
```

The routes:
- POST `debug`: the first page of the frames of both runs and of the divergences (`debugConfiguration:`);
- GET `stack?page=n`: the page n of the frames (`D3TraceFrame`);
- GET `objects?frame=id&version=reference|modified`: the state of the objects at an entry;
- GET `symbols?version=...`, `codebase?version=...`: the names seen in a run, the directory of its sources (a JSON string).

The pages hold `pageSize` elements (500 by default): page 1 holds the elements 1 to 500, page 2 the elements 501 to 1000, and so on; a page can be asked by its number or by a string ('2'). `pageCounts` tells how many pages there are, and is given to the front in the metadata of `debug`. The route `stack?page=n` answers the page n of the frames and of the divergences.

The positions are the indexes (0-based) of the frames in the whole list of their run. A flow divergence covers the frames start to stop (included) on each side. `debug` also gives the `alignment`: the pairs [reference position, modified position] of the entries that are the same event in both runs.
"
Class {
	#name : 'D3TraceDebugger',
	#superclass : 'Object',
	#traits : 'D3TDebugger',
	#classTraits : 'D3TDebugger classTrait',
	#instVars : [
		'analysis',
		'pageSize',
		'lastDivergenceFilter',
		'positions'
	],
	#category : 'StackCollector-WebAPI',
	#package : 'StackCollector-WebAPI'
}

{ #category : 'instance creation' }
D3TraceDebugger class >> reference: aReferenceModel modified: aModifiedModel [

	^ self new
		  model: ((D3DivergenceAnalysis reference: aReferenceModel modified: aModifiedModel)
				   analyse;
				   yourself);
		  yourself
]

{ #category : 'json' }
D3TraceDebugger >> alignmentPositions [
	"The pairs [reference position, modified position] of the entries that matched"

	^ (analysis alignment collect: [ :pair |
		   {
			   (self positionOf: pair key in: analysis reference).
			   (self positionOf: pair value in: analysis modified) } ]) asArray
]

{ #category : 'accessing' }
D3TraceDebugger >> analysis [

	^ analysis
]

{ #category : 'pagination' }
D3TraceDebugger >> buildFlowDivergencesPages [

	flowDivergencesPages := self pagesOf:
		                        (analysis flowDivergences withIndexCollect: [ :each :index |
			                         self flowDivergence: each id: index ])
]

{ #category : 'pagination' }
D3TraceDebugger >> buildMetadata [

	^ D3DebugResponseMetaData new
		  language: 'python';
		  yourself
]

{ #category : 'pagination' }
D3TraceDebugger >> buildPages [

	self buildFlowDivergencesPages.
	self buildStateDivergencesPages.
	self buildV1FramePages.
	self buildV2FramePages
]

{ #category : 'pagination' }
D3TraceDebugger >> buildStateDivergencesPages [

	stateDivergencesPages := self pagesOf:
		                         (analysis stateDivergences withIndexCollect: [ :each :index |
			                          self stateDivergence: each id: index ])
]

{ #category : 'pagination' }
D3TraceDebugger >> buildV1FramePages [

	v1FramePages := self pagesOf: (analysis reference traces collect: [ :each | D3TraceFrame entry: each ])
]

{ #category : 'pagination' }
D3TraceDebugger >> buildV2FramePages [

	v2FramePages := self pagesOf: (analysis modified traces collect: [ :each | D3TraceFrame entry: each ])
]

{ #category : 'json' }
D3TraceDebugger >> callStack: someFrames id: anInteger [
	"D3CallStack {id, frames}, for STON"

	^ OrderedDictionary new
		  at: 'id' put: anInteger;
		  at: 'frames' put: (someFrames collect: [ :each | each asDictionary ]) asArray;
		  yourself
]

{ #category : 'routes' }
D3TraceDebugger >> debugConfiguration: aD3DebugConfiguration [
	"POST debug: the first pages"

	flowDivergencesPages ifNil: [ self buildPages ].
	^ D3TraceDebuggerAnswer contents: (OrderedDictionary new
			   at: 'metadata' put: (OrderedDictionary new
					    at: 'language' put: 'python';
					    at: 'pageSize' put: self pageSize;
					    at: 'pages' put: self pageCounts;
					    yourself);
			   at: 'flowDivergences' put: (self page: 1 in: flowDivergencesPages);
			   at: 'stateDivergences' put: (self page: 1 in: stateDivergencesPages);
			   at: 'v1' put: (self callStack: (self page: 1 in: v1FramePages) id: 1);
			   at: 'v2' put: (self callStack: (self page: 1 in: v2FramePages) id: 2);
			   at: 'alignment' put: self alignmentPositions;
			   yourself)
]

{ #category : 'json' }
D3TraceDebugger >> flowDivergence: aDivergence id: anInteger [
	"D3FlowDivergence: the positions are ranges {start, stop}"

	^ OrderedDictionary new
		  at: 'id' put: anInteger;
		  at: 'displayName' put: aDivergence displayName;
		  at: 'reason' put: aDivergence reason;
		  at: 'originalPosition' put: (OrderedDictionary new
				   at: 'start' put: (self positionOf: aDivergence refAnchor in: analysis reference);
				   at: 'stop' put: (self positionOf: aDivergence refEnd in: analysis reference);
				   yourself);
		  at: 'modifiedPosition' put: (OrderedDictionary new
				   at: 'start' put: (self positionOf: aDivergence modAnchor in: analysis modified);
				   at: 'stop' put: (self positionOf: aDivergence modEnd in: analysis modified);
				   yourself);
		  yourself
]

{ #category : 'accessing' }
D3TraceDebugger >> lastDivergenceFilter [

	^ lastDivergenceFilter
]

{ #category : 'accessing' }
D3TraceDebugger >> model [
	"As EchoAPI: the analysis"

	^ analysis
]

{ #category : 'accessing' }
D3TraceDebugger >> model: aDivergenceAnalysis [
	"As EchoAPI: the analysis of the two runs (analysed)"

	analysis := aDivergenceAnalysis.
	flowDivergencesPages := nil.
	positions := nil
]

{ #category : 'routes' }
D3TraceDebugger >> modelOfVersion: aString [
	"'reference' (or 'v1', 'original', 'origin') for the reference run, the modified one otherwise"

	^ (#( 'reference' 'v1' 'original' 'origin' ) includes: aString)
		  ifTrue: [ analysis reference ]
		  ifFalse: [ analysis modified ]
]

{ #category : 'routes' }
D3TraceDebugger >> objectsConfiguration: aRequest [
	"GET objects?frame=id&version=...: the state of the objects at the entry id, as
	 EchoObjectsResponse"

	| query model objects |
	query := aRequest uri query ifNil: [ Dictionary new ].
	model := self modelOfVersion: (query at: 'version' ifAbsent: [ 'reference' ]).
	objects := OrderedDictionary new.
	(model objectsByOidAt: (query at: 'frame' ifAbsent: [ '0' ]) asNumber) valuesDo: [ :state |
		objects
			at: state className , '#' , state oid printString
			put: (OrderedDictionary new
					 at: 'className' put: state className;
					 at: 'oid' put: state oid;
					 at: 'slots' put: state slots;
					 yourself) ].
	^ D3TraceDebuggerAnswer contents: objects
]

{ #category : 'pagination' }
D3TraceDebugger >> page: aPage in: somePages [
	"The page aPage (a number, or a string: the query of the front), empty if there is none"

	somePages ifNil: [ ^ Array new ].
	^ somePages at: aPage asString asNumber ifAbsent: [ Array new ]
]

{ #category : 'pagination' }
D3TraceDebugger >> pageCounts [

	flowDivergencesPages ifNil: [ self buildPages ].
	^ OrderedDictionary new
		  at: 'v1' put: v1FramePages size;
		  at: 'v2' put: v2FramePages size;
		  at: 'flowDivergences' put: flowDivergencesPages size;
		  at: 'stateDivergences' put: stateDivergencesPages size;
		  yourself
]

{ #category : 'pagination' }
D3TraceDebugger >> pageSize [

	^ pageSize ifNil: [ 500 ]
]

{ #category : 'pagination' }
D3TraceDebugger >> pageSize: anInteger [

	pageSize := anInteger.
	flowDivergencesPages := nil
]

{ #category : 'pagination' }
D3TraceDebugger >> pagesOf: aCollection [
	"page number (1, 2...) -> its elements, pageSize per page; one empty page when there is
	 no element"

	| pages |
	pages := Dictionary new.
	aCollection isEmpty ifTrue: [
		pages at: 1 put: Array new. "a new array per page: STON refuses a shared one"
		^ pages ].
	1 to: aCollection size by: self pageSize do: [ :start |
		pages
			at: start - 1 // self pageSize + 1
			put: (aCollection copyFrom: start to: (start + self pageSize - 1 min: aCollection size)) asArray ].
	^ pages
]

{ #category : 'json' }
D3TraceDebugger >> positionOf: anEntry in: aModel [
	"The index of the frame of anEntry, 0-based: what the front highlights"

	anEntry ifNil: [ ^ 0 ].
	^ (self positionsIn: aModel) at: anEntry ifAbsent: [ 0 ]
]

{ #category : 'json' }
D3TraceDebugger >> positionsIn: aModel [
	"entry -> its index (0-based) in the frames of its run"

	positions ifNil: [ positions := IdentityDictionary new ].
	^ positions at: aModel ifAbsentPut: [
		  | table |
		  table := IdentityDictionary new.
		  aModel traces doWithIndex: [ :each :index | table at: each put: index - 1 ].
		  table ]
]

{ #category : 'routes' }
D3TraceDebugger >> requestCodeBaseAt: aRequest [
	"GET codebase?version=...: the directory of the sources of the run, as a JSON string
	 (the front reads it with response.json() and opens its LSP session on it)"

	^ STONJSON toString: ((self modelOfVersion: ((aRequest uri query ifNil: [ Dictionary new ])
				    at: 'version'
				    ifAbsent: [ 'reference' ])) codebase ifNil: [ '' ])
]

{ #category : 'routes' }
D3TraceDebugger >> requestDivergences: aD3DivergenceFilter [

	lastDivergenceFilter := aD3DivergenceFilter
]

{ #category : 'pagination' }
D3TraceDebugger >> requestFlowDivergencesPagesAt: aPage for: aDebugResponse [

	aDebugResponse flowDivergences: (self page: aPage in: flowDivergencesPages)
]

{ #category : 'pagination' }
D3TraceDebugger >> requestFramePagesAt: aPage for: aDebugResponse [
	"GET stack?page=n"

	aDebugResponse v1: (self page: aPage in: v1FramePages).
	aDebugResponse v2: (self page: aPage in: v2FramePages).
	"the route stack also gives the divergences of the page, as lists"
	aDebugResponse flowDivergences: (self page: aPage in: flowDivergencesPages).
	aDebugResponse stateDivergences: (self page: aPage in: stateDivergencesPages)
]

{ #category : 'pagination' }
D3TraceDebugger >> requestStateDivergencesPagesAt: aPage for: aDebugResponse [

	aDebugResponse stateDivergences: (self page: aPage in: stateDivergencesPages)
]

{ #category : 'routes' }
D3TraceDebugger >> requestTraces: aD3TraceFilter [

	^ aD3TraceFilter
]

{ #category : 'json' }
D3TraceDebugger >> stateDivergence: aDivergence id: anInteger [
	"D3StateDivergence: the positions are indexes, the context is required"

	^ OrderedDictionary new
		  at: 'id' put: anInteger;
		  at: 'displayName' put: aDivergence displayName;
		  at: 'reason' put: aDivergence reason;
		  at: 'originalPosition' put: (self positionOf: aDivergence refAnchor in: analysis reference);
		  at: 'modifiedPosition' put: (self positionOf: aDivergence modAnchor in: analysis modified);
		  at: 'context' put: aDivergence context;
		  yourself
]

{ #category : 'routes' }
D3TraceDebugger >> symbols: aRequest [
	"GET symbols?version=..."

	^ (self modelOfVersion: ((aRequest uri query ifNil: [ Dictionary new ])
			    at: 'version'
			    ifAbsent: [ 'reference' ])) symbolsToJSON
]
