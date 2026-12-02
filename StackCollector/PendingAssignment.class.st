"
Represents a pending assignment detected during stack collection or analysis.

A PendingAssignment captures the state of an assignment that has not yet been
fully resolved. It is created while inspecting execution stacks when there is an assignment.

- `kind` is `#assignment` or `#deletion` (del statement);
- `endLineNumber` is the last line of the statement (or of the header for with/except aliases): the binding is done once the frame executes a line outside `lineNumber` .. `endLineNumber`;
- `loopConstruct` is set for a loop variable: it is bound only if the loop iterates, so the loop decision resolves it, not the next line;
- `bodyConstruct` is set for a with/except alias: it is bound only if the frame enters the body of this construct (the except clause matched, the with block starts, not when the with line runs again for __exit__).
"
Class {
	#name : 'PendingAssignment',
	#superclass : 'Object',
	#instVars : [
		'object',
		'oldValue',
		'targetExpression',
		'objectExpression',
		'stackDepth',
		'lineNumber',
		'filepath',
		'endLineNumber',
		'kind',
		'loopConstruct',
		'bodyConstruct',
		'sourceConstruct',
		'expression'
	],
	#category : 'StackCollector',
	#package : 'StackCollector'
}

{ #category : 'accessing' }
PendingAssignment >> bodyConstruct [

	^ bodyConstruct
]

{ #category : 'accessing' }
PendingAssignment >> bodyConstruct: aSourceConstruct [

	bodyConstruct := aSourceConstruct
]

{ #category : 'accessing' }
PendingAssignment >> endLineNumber [

	^ endLineNumber ifNil: [ lineNumber ]
]

{ #category : 'accessing' }
PendingAssignment >> endLineNumber: aNumber [

	endLineNumber := aNumber
]

{ #category : 'accessing' }
PendingAssignment >> expression [
	"The whole target, as written in the source: self.items[0]. Its value is read in the frame
	 of the statement (targetExpression is only the part after the object: items[0])."

	^ expression ifNil: [ targetExpression ]
]

{ #category : 'accessing' }
PendingAssignment >> expression: aString [

	expression := aString
]

{ #category : 'accessing' }
PendingAssignment >> filepath [

	^ filepath
]

{ #category : 'accessing' }
PendingAssignment >> filepath: anObject [

	filepath := anObject
]

{ #category : 'api' }
PendingAssignment >> hasBeenPassedBy: aStackTrace [
	"Return true if aStackTrace represents an execution point
    after the receiver pending assignment.
	aStackTrace is a Dictionnary, the body of StackTraceResponse"

	| currentDepth currentLine topFrame |
	currentDepth := aStackTrace at: 'totalFrames'.

	currentDepth < stackDepth ifTrue: [ ^ true ].

	currentDepth > stackDepth ifTrue: [ ^ false ].

	topFrame := (aStackTrace at: 'stackFrames') first.
	currentLine := topFrame at: 'line'.

	^ currentLine ~= lineNumber
]

{ #category : 'testing' }
PendingAssignment >> isBoundAtLine: aNumber [
	"Answer true if the statement completed (see isDoneAtLine:) has bound my target when the
	 frame continues at line aNumber"

	^ bodyConstruct isNil or: [ bodyConstruct bodyIncludesLine: aNumber ]
]

{ #category : 'testing' }
PendingAssignment >> isDoneAtLine: aNumber [
	"Answer true if the frame executing line aNumber has completed the statement"

	^ (aNumber between: lineNumber and: self endLineNumber) not
]

{ #category : 'accessing' }
PendingAssignment >> kind [

	^ kind ifNil: [ #assignment ]
]

{ #category : 'accessing' }
PendingAssignment >> kind: aSymbol [

	kind := aSymbol
]

{ #category : 'accessing' }
PendingAssignment >> lineNumber [

	^ lineNumber
]

{ #category : 'accessing' }
PendingAssignment >> lineNumber: anObject [

	lineNumber := anObject
]

{ #category : 'accessing' }
PendingAssignment >> loopConstruct [

	^ loopConstruct
]

{ #category : 'accessing' }
PendingAssignment >> loopConstruct: aSourceConstruct [

	loopConstruct := aSourceConstruct
]

{ #category : 'accessing' }
PendingAssignment >> object [

	^ object
]

{ #category : 'accessing' }
PendingAssignment >> object: anObject [

	object := anObject
]

{ #category : 'accessing' }
PendingAssignment >> objectExpression [

	^ objectExpression
]

{ #category : 'accessing' }
PendingAssignment >> objectExpression: anObject [

	objectExpression := anObject
]

{ #category : 'accessing' }
PendingAssignment >> oldValue [

	^ oldValue
]

{ #category : 'accessing' }
PendingAssignment >> oldValue: anObject [

	oldValue := anObject
]

{ #category : 'accessing' }
PendingAssignment >> sourceConstruct [
	"The SourceConstruct (statement, loop, with, except) which binds my target"

	^ sourceConstruct
]

{ #category : 'accessing' }
PendingAssignment >> sourceConstruct: aSourceConstruct [

	sourceConstruct := aSourceConstruct
]

{ #category : 'accessing' }
PendingAssignment >> stackDepth [

	^ stackDepth
]

{ #category : 'accessing' }
PendingAssignment >> stackDepth: anObject [

	stackDepth := anObject
]

{ #category : 'accessing' }
PendingAssignment >> targetExpression [

	^ targetExpression
]

{ #category : 'accessing' }
PendingAssignment >> targetExpression: anObject [

	targetExpression := anObject
]
