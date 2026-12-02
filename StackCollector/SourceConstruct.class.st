"
I describe a construct of the source code that matters for the trace, as found by a SourceCodeIndex:

- a decision: `#if`, `#elif`, `#match` (with its `#case` alternatives), and the loops `#for` and `#while`;
- an exception handler: `#except`, `#finally`;
- a binding which is not a plain assignment: `#assignment` (also walrus), loop variables (`targets` of a `#for`), `#with` and `#except` aliases, `#delete`;
- a statement that changes the control flow or the environment: `#import`, `#break`, `#continue`.

Lines are 1-based, like the lines of the DAP stack frames.
`headerEnd` is the last line of the header (condition, loop clause, `with ... as x:`), before the body.
I am a plain value object, so that the collector never calls tree-sitter while stepping.
"
Class {
	#name : 'SourceConstruct',
	#superclass : 'Object',
	#instVars : [
		'kind',
		'startLine',
		'startColumn',
		'endLine',
		'headerEnd',
		'bodyStart',
		'bodyEnd',
		'elseStart',
		'elseEnd',
		'condition',
		'targets',
		'alternatives'
	],
	#category : 'StackCollector',
	#package : 'StackCollector'
}

{ #category : 'accessing' }
SourceConstruct >> alternatives [

	^ alternatives
]

{ #category : 'accessing' }
SourceConstruct >> alternatives: aCollection [

	alternatives := aCollection asArray
]

{ #category : 'accessing' }
SourceConstruct >> bodyEnd [

	^ bodyEnd
]

{ #category : 'accessing' }
SourceConstruct >> bodyIncludesLine: aNumber [

	^ bodyStart notNil and: [ aNumber between: bodyStart and: bodyEnd ]
]

{ #category : 'accessing' }
SourceConstruct >> bodyStart [

	^ bodyStart
]

{ #category : 'accessing' }
SourceConstruct >> bodyStart: aStartLine end: anEndLine [

	bodyStart := aStartLine.
	bodyEnd := anEndLine.
	headerEnd := (aStartLine - 1) max: startLine
]

{ #category : 'accessing' }
SourceConstruct >> condition [

	^ condition
]

{ #category : 'accessing' }
SourceConstruct >> condition: aString [

	condition := aString
]

{ #category : 'accessing' }
SourceConstruct >> elseEnd [

	^ elseEnd
]

{ #category : 'accessing' }
SourceConstruct >> elseIncludesLine: aNumber [

	^ elseStart notNil and: [ aNumber between: elseStart and: elseEnd ]
]

{ #category : 'accessing' }
SourceConstruct >> elseStart [

	^ elseStart
]

{ #category : 'accessing' }
SourceConstruct >> elseStart: aStartLine end: anEndLine [

	elseStart := aStartLine.
	elseEnd := anEndLine
]

{ #category : 'accessing' }
SourceConstruct >> endLine [

	^ endLine
]

{ #category : 'accessing' }
SourceConstruct >> headerEnd [

	^ headerEnd
]

{ #category : 'accessing' }
SourceConstruct >> headerIncludesLine: aNumber [

	^ aNumber between: startLine and: headerEnd
]

{ #category : 'accessing' }
SourceConstruct >> includesLine: aNumber [

	^ aNumber between: startLine and: endLine
]

{ #category : 'initialization' }
SourceConstruct >> initialize [

	super initialize.
	targets := #(  ).
	alternatives := #(  )
]

{ #category : 'testing' }
SourceConstruct >> isBinding [
	"Answer true if executing my header binds my targets"

	^ #( #assignment #with #except ) includes: kind
]

{ #category : 'testing' }
SourceConstruct >> isDecision [

	^ #( #if #elif #match #for #while ) includes: kind
]

{ #category : 'testing' }
SourceConstruct >> isLoop [

	^ #( #for #while ) includes: kind
]

{ #category : 'testing' }
SourceConstruct >> isSingleLine [
	"Answer true if the body starts on the header line (if x: y). Line stepping cannot tell
	 whether such a body ran."

	^ bodyStart notNil and: [ bodyStart <= headerEnd ]
]

{ #category : 'accessing' }
SourceConstruct >> kind [

	^ kind
]

{ #category : 'accessing' }
SourceConstruct >> kind: aSymbol startLine: aStartLine endLine: anEndLine [

	kind := aSymbol.
	startLine := aStartLine.
	endLine := anEndLine.
	headerEnd := anEndLine
]

{ #category : 'accessing' }
SourceConstruct >> loopIncludesLine: aNumber [
	"Answer true if aNumber is the header or the body of the loop, not its else clause"

	^ aNumber between: startLine and: (bodyEnd ifNil: [ endLine ])
]

{ #category : 'printing' }
SourceConstruct >> printOn: aStream [

	aStream
		nextPutAll: kind;
		nextPutAll: ' ';
		print: startLine;
		nextPutAll: '-';
		print: endLine
]

{ #category : 'accessing' }
SourceConstruct >> startColumn [
	"1-based column where the construct starts, like the columns of the DAP"

	^ startColumn
]

{ #category : 'accessing' }
SourceConstruct >> startColumn: aNumber [

	startColumn := aNumber
]

{ #category : 'accessing' }
SourceConstruct >> startLine [

	^ startLine
]

{ #category : 'accessing' }
SourceConstruct >> targets [

	^ targets
]

{ #category : 'accessing' }
SourceConstruct >> targets: aCollection [

	targets := aCollection asArray
]
