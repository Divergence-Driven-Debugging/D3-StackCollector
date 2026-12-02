"
I am the collector's view of one frame of the debuggee, alive between the stop where it was entered and the stop where it is left. The DAPTraceCollector keeps a stack of my instances, the shadow of the debuggee stack, which is how it knows that a frame returned, how deep an exception went, and to which call an event belongs.

- `kind` is `#traced` (its lines are traced), `#skipped` (a call into code outside the trace scope: stepped out, only its boundary is traced) or `#outer` (a frame below the root of the trace, met when the root returns);
- `callId` is the id of the `message` trace of my call, nil if my call was not traced;
- `pendingAssignments` are the bindings of the current statement, waiting for it to complete;
- `pendingDecision` is the condition or loop header of the current line, resolved by the next line executed in this frame;
- `activeLoops` are the loops being iterated, with their iteration count.
"
Class {
	#name : 'TracedFrame',
	#superclass : 'Object',
	#instVars : [
		'frameId',
		'name',
		'depth',
		'file',
		'callId',
		'kind',
		'receiver',
		'receiverClassName',
		'lastLine',
		'started',
		'inImport',
		'isImport',
		'pendingAssignments',
		'pendingDecision',
		'activeLoops',
		'lastConstructs',
		'interrupted',
		'lastYield',
		'lastYieldStep',
		'firstCallId'
	],
	#category : 'StackCollector',
	#package : 'StackCollector'
}

{ #category : 'loops' }
TracedFrame >> activeLoops [
	"Answer the associations loop construct -> iteration count, outermost first"

	^ activeLoops
]

{ #category : 'accessing' }
TracedFrame >> beOuter [

	kind := #outer
]

{ #category : 'accessing' }
TracedFrame >> beSkipped [

	kind := #skipped
]

{ #category : 'accessing' }
TracedFrame >> callId [

	^ callId
]

{ #category : 'accessing' }
TracedFrame >> callId: aNumber [

	callId := aNumber
]

{ #category : 'accessing' }
TracedFrame >> depth [

	^ depth
]

{ #category : 'accessing' }
TracedFrame >> depth: aNumber [

	depth := aNumber
]

{ #category : 'accessing' }
TracedFrame >> file [

	^ file
]

{ #category : 'accessing' }
TracedFrame >> file: aString [

	file := aString
]

{ #category : 'accessing' }
TracedFrame >> firstCallId [
	"For a generator resumed after a yield: the id of the message which created it"

	^ firstCallId ifNil: [ callId ]
]

{ #category : 'accessing' }
TracedFrame >> firstCallId: aNumber [

	firstCallId := aNumber
]

{ #category : 'accessing' }
TracedFrame >> frameId [

	^ frameId
]

{ #category : 'accessing' }
TracedFrame >> frameId: aNumber [

	frameId := aNumber
]

{ #category : 'testing' }
TracedFrame >> hasStarted [
	"Answer true once a line of this frame has been processed"

	^ started
]

{ #category : 'generators' }
TracedFrame >> hasYieldedAtStep: aNumber [

	^ lastYieldStep = aNumber
]

{ #category : 'accessing' }
TracedFrame >> inImport [

	^ inImport
]

{ #category : 'accessing' }
TracedFrame >> inImport: aBoolean [

	inImport := aBoolean
]

{ #category : 'loops' }
TracedFrame >> incrementLoop: aSourceConstruct [
	"Count a new iteration of aSourceConstruct and answer its number"

	| association |
	association := activeLoops
		               detect: [ :each | each key == aSourceConstruct ]
		               ifNone: [
		               activeLoops add: aSourceConstruct -> 0 ].
	association value: association value + 1.
	^ association value
]

{ #category : 'initialization' }
TracedFrame >> initialize [

	super initialize.
	kind := #traced.
	started := false.
	inImport := false.
	isImport := false.
	pendingAssignments := OrderedCollection new.
	activeLoops := OrderedCollection new.
	lastConstructs := #(  )
]

{ #category : 'accessing' }
TracedFrame >> interrupted: aBoolean [
	"true while the statement of the current line was interrupted by an exception"

	interrupted := aBoolean
]

{ #category : 'accessing' }
TracedFrame >> isImport [

	^ isImport
]

{ #category : 'accessing' }
TracedFrame >> isImport: aBoolean [

	isImport := aBoolean
]

{ #category : 'testing' }
TracedFrame >> isInterrupted [

	^ interrupted = true
]

{ #category : 'testing' }
TracedFrame >> isOuter [

	^ kind = #outer
]

{ #category : 'generators' }
TracedFrame >> isResumed [
	"Answer true if I am a generator frame resumed after a yield to a Python caller"

	^ firstCallId notNil
]

{ #category : 'testing' }
TracedFrame >> isSkipped [

	^ kind = #skipped
]

{ #category : 'accessing' }
TracedFrame >> kind [

	^ kind
]

{ #category : 'accessing' }
TracedFrame >> lastConstructs [
	"Answer the SourceConstruct of the last line processed in this frame"

	^ lastConstructs
]

{ #category : 'accessing' }
TracedFrame >> lastConstructs: aCollection [

	lastConstructs := aCollection
]

{ #category : 'accessing' }
TracedFrame >> lastLine [

	^ lastLine
]

{ #category : 'accessing' }
TracedFrame >> lastLine: aNumber [

	lastLine := aNumber
]

{ #category : 'testing' }
TracedFrame >> lastLineWasBreak [

	^ lastConstructs anySatisfy: [ :each | each kind = #break ]
]

{ #category : 'generators' }
TracedFrame >> lastYield [

	^ lastYield
]

{ #category : 'loops' }
TracedFrame >> loopCountFor: aSourceConstruct [

	^ activeLoops
		  detect: [ :each | each key == aSourceConstruct ]
		  ifFound: [ :each | each value ]
		  ifNone: [ 0 ]
]

{ #category : 'accessing' }
TracedFrame >> markStarted [

	started := true
]

{ #category : 'accessing' }
TracedFrame >> name [

	^ name
]

{ #category : 'accessing' }
TracedFrame >> name: aString [

	name := aString
]

{ #category : 'accessing' }
TracedFrame >> pendingAssignments [

	^ pendingAssignments
]

{ #category : 'accessing' }
TracedFrame >> pendingDecision [

	^ pendingDecision
]

{ #category : 'accessing' }
TracedFrame >> pendingDecision: aSourceConstruct [

	pendingDecision := aSourceConstruct
]

{ #category : 'printing' }
TracedFrame >> printOn: aStream [

	aStream
		nextPutAll: 'TracedFrame(';
		nextPutAll: name asString;
		nextPutAll: ' depth ';
		print: depth;
		nextPutAll: ' ';
		nextPutAll: kind;
		nextPutAll: ')'
]

{ #category : 'accessing' }
TracedFrame >> receiver [
	"Answer the hashed value of the receiver (self/this) of this frame, nil if none"

	^ receiver
]

{ #category : 'accessing' }
TracedFrame >> receiver: aDictionary [

	receiver := aDictionary
]

{ #category : 'accessing' }
TracedFrame >> receiverClassName [

	^ receiverClassName
]

{ #category : 'accessing' }
TracedFrame >> receiverClassName: aString [

	receiverClassName := aString
]

{ #category : 'loops' }
TracedFrame >> removeLoop: aSourceConstruct [

	activeLoops removeAllSuchThat: [ :each | each key == aSourceConstruct ]
]

{ #category : 'generators' }
TracedFrame >> resumeFrom: aSuspendedTracedFrame [
	"I am a generator frame resumed after a yield: take over the state of the frame suspended"

	firstCallId := aSuspendedTracedFrame firstCallId.
	lastLine := aSuspendedTracedFrame lastLine.
	started := aSuspendedTracedFrame hasStarted.
	pendingAssignments := aSuspendedTracedFrame pendingAssignments.
	pendingDecision := aSuspendedTracedFrame pendingDecision.
	activeLoops := aSuspendedTracedFrame activeLoops.
	lastConstructs := aSuspendedTracedFrame lastConstructs
]

{ #category : 'generators' }
TracedFrame >> yielded: aValue atStep: aNumber [

	lastYield := aValue.
	lastYieldStep := aNumber
]
