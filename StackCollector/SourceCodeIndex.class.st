"
I parse a whole source file once with tree-sitter and index, by line, what the trace collector needs while stepping:

- the SourceConstruct starting at each line (conditions, loops, handlers, bindings, imports, plain assignments);
- the lines holding a call expression;
- the exception handler (`#except` or `#finally`) enclosing a line.

Parsing the whole file, instead of a single line, gives every node its real context: the default parameters of a signature split over several lines are no assignments, and a statement split over several lines is known as a whole.

The language specific part (node types and fields) is asked to the SupportedLanguage, see `sourceConstructFor:in:`.

```smalltalk
index := SourceCodeIndex source: 'x = 1
if x:
    y = 2' language: PythonLanguage.
index constructsAtLine: 2.
```
"
Class {
	#name : 'SourceCodeIndex',
	#superclass : 'Object',
	#instVars : [
		'language',
		'bytes',
		'constructsByLine',
		'callLines',
		'handlers'
	],
	#category : 'StackCollector',
	#package : 'StackCollector'
}

{ #category : 'instance creation' }
SourceCodeIndex class >> source: aString language: aSupportedLanguage [

	^ self new
		  language: aSupportedLanguage;
		  build: aString;
		  yourself
]

{ #category : 'building' }
SourceCodeIndex >> addCallLinesOf: aNode [

	(self lineOf: aNode) to: (self endLineOf: aNode) do: [ :line |
	callLines add: line ]
]

{ #category : 'building' }
SourceCodeIndex >> addConstruct: aSourceConstruct [

	(constructsByLine
		 at: aSourceConstruct startLine
		 ifAbsentPut: [ OrderedCollection new ]) add: aSourceConstruct.
	(#( #except #finally ) includes: aSourceConstruct kind) ifTrue: [
		handlers add: aSourceConstruct ]
]

{ #category : 'building' }
SourceCodeIndex >> blockOf: aNode [
	"Answer the body block of aNode, named or not"

	^ (self field: 'body' of: aNode) ifNil: [
		  aNode namedChildren
			  detect: [ :each | each type = 'block' ]
			  ifNone: [ nil ] ]
]

{ #category : 'building' }
SourceCodeIndex >> body: aBodyNode of: aSourceConstruct [

	aBodyNode ifNotNil: [
		aSourceConstruct
			bodyStart: (self lineOf: aBodyNode)
			end: (self endLineOf: aBodyNode) ].
	^ aSourceConstruct
]

{ #category : 'building' }
SourceCodeIndex >> build: aString [

	"Like Python, count CR and CR LF as line ends (Pharo method sources use CR)"

	| source root |
	source := aString withUnixLineEndings.
	bytes := source utf8Encoded.
	root := (TSParser new
		         language: language languageToParse;
		         parseString: source) rootNode.
	self visit: root
]

{ #category : 'building' }
SourceCodeIndex >> collectTargetsOf: aNode into: aCollection [

	(language isTerminalTargetNode: aNode) ifTrue: [
		^ aCollection add: (self textOf: aNode) ].
	aNode namedChildren do: [ :each |
		self collectTargetsOf: each into: aCollection ]
]

{ #category : 'accessing' }
SourceCodeIndex >> constructsAtLine: aNumber [
	"Answer the SourceConstruct starting at line aNumber"

	^ constructsByLine at: aNumber ifAbsent: [ #(  ) ]
]

{ #category : 'building' }
SourceCodeIndex >> else: anElseNode of: aSourceConstruct [

	anElseNode ifNotNil: [
		aSourceConstruct
			elseStart: (self lineOf: anElseNode)
			end: (self endLineOf: anElseNode) ].
	^ aSourceConstruct
]

{ #category : 'building' }
SourceCodeIndex >> endLineOf: aNode [
	"1-based line of the last character of aNode. A node ending at the start of a line
	 (column 0) ends on the previous one."

	| start end |
	start := aNode startPoint.
	end := aNode endPoint.
	^ (end column = 0 and: [ end row > start row ])
		  ifTrue: [ end row ]
		  ifFalse: [ end row + 1 ]
]

{ #category : 'building' }
SourceCodeIndex >> field: aFieldName of: aNode [
	"Answer the child of aNode for aFieldName, nil if there is none"

	| child |
	aNode ifNil: [ ^ nil ].
	child := aNode nodeChildByFieldName: aFieldName.
	^ child isNull
		  ifTrue: [ nil ]
		  ifFalse: [ child ]
]

{ #category : 'accessing' }
SourceCodeIndex >> handlerKindAtLine: aNumber [
	"Answer #except or #finally if aNumber is in an exception handler (the innermost one), nil otherwise"

	| innermost |
	innermost := nil.
	handlers do: [ :each |
		((each includesLine: aNumber) and: [
			 innermost isNil or: [ each startLine > innermost startLine ] ])
			ifTrue: [ innermost := each ] ].
	^ innermost ifNotNil: [ innermost kind ]
]

{ #category : 'accessing' }
SourceCodeIndex >> hasCallAtLine: aNumber [

	^ callLines includes: aNumber
]

{ #category : 'initialization' }
SourceCodeIndex >> initialize [

	super initialize.
	constructsByLine := Dictionary new.
	callLines := Set new.
	handlers := OrderedCollection new
]

{ #category : 'accessing' }
SourceCodeIndex >> language: aSupportedLanguage [

	language := aSupportedLanguage
]

{ #category : 'building' }
SourceCodeIndex >> lineOf: aNode [
	"1-based line where aNode starts"

	^ aNode startPoint row + 1
]

{ #category : 'building' }
SourceCodeIndex >> newConstruct: aKind for: aNode [

	^ SourceConstruct new
		  kind: aKind
		  startLine: (self lineOf: aNode)
		  endLine: (self endLineOf: aNode);
		  startColumn: aNode startPoint column + 1;
		  yourself
]

{ #category : 'building' }
SourceCodeIndex >> targetsOf: aNode [
	"Answer the source text of the assignable expressions (identifiers, attributes, subscripts) of aNode"

	| targets |
	aNode ifNil: [ ^ #(  ) ].
	targets := OrderedCollection new.
	self collectTargetsOf: aNode into: targets.
	^ targets asArray
]

{ #category : 'building' }
SourceCodeIndex >> textOf: aNode [
	"Answer the source text of aNode, nil for nil"

	aNode ifNil: [ ^ nil ].
	^ (bytes copyFrom: aNode startByte + 1 to: aNode endByte) utf8Decoded
]

{ #category : 'building' }
SourceCodeIndex >> visit: aNode [

	| construct |
	(language callNodeTypes includes: aNode type) ifTrue: [
		self addCallLinesOf: aNode ].
	(language isAssignmentNode: aNode) ifTrue: [
		| target |
		target := language assignmentTargetNodeFor: aNode.
		(target isNil or: [ target isNull ]) ifFalse: [
			self addConstruct: ((self newConstruct: #assignment for: aNode)
					 targets: (self targetsOf: target);
					 yourself) ] ].
	construct := language sourceConstructFor: aNode in: self.
	construct ifNotNil: [ self addConstruct: construct ].
	aNode namedChildren do: [ :each | self visit: each ]
]
