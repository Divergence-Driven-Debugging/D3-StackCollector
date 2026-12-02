"
I am an entry of a trace as the D3 web API sends it to the front (a `D3StackFrame`, as Echo's `EchoStackFrame`). Every entry of the trace is a frame: the front chooses how to show them.

The fields of `D3StackFrame`:
- `id`: the id of the entry (1, 2...); the frame at index i (0-based) has the id i + 1;
- `displayName`: what to show, in the conventions of Echo: `selector (recv: receiver)` for a call, `variable := value` or `object.variable := value` for an assignment, `import helper` for an import, otherwise the type and its details (`line main.py:20`, `loop for (range(limit)) iteration 1`...);
- `sourceCode`: the line of source code of the entry, '' if unknown.

The fields I add, so that the front does not have to parse the displayName:
- `line`, `column`, `fileName`: where the entry happened (fileName relative to the codebase);
- `kind`: the type of the entry: message, method, return, line, assignment, deletion, mutation, branch, loop, yield, import, exception, exception_handled, exception_uncaught, output, end;
- `depth`: the depth of the call the entry belongs to (the root call is 1); a `message` has the depth of the call it opens, its `callId` is the call that sends it;
- `callId`: the id of the `message` of the call the entry belongs to, nil at the root;
- `step`: the debugger stop where the entry was recorded: the entries of the same step happened between the same two stops;
- `inImport`: true while a module is executed by an import;
- `selector`, `receiver`: the method called (message, method, return, mutation) and its receiver;
- `native`: true for a call into native code (message only);
- `resumes`: for a message that resumes a generator, the id of the message of its first activation;
- `arguments`: for a message, its arguments as pairs [name, value] (self included for a method);
- `variable`, `object`: the variable assigned or deleted and, for an attribute or an item, its object (nil for a local variable);
- `value`: the new value (assignment), the value returned (return) or produced (yield);
- `via`: how a call ended (return only): return, exception, yield, end.

The values (`receiver`, `object`, `value`) are strings: their structure and their oid, as `Counter(count=0)#4484898096`.
"
Class {
	#name : 'D3TraceFrame',
	#superclass : 'D3StackFrame',
	#instVars : [
		'line',
		'column',
		'fileName',
		'kind',
		'depth',
		'callId',
		'step',
		'inImport',
		'selector',
		'receiver',
		'native',
		'resumes',
		'arguments',
		'variable',
		'object',
		'value',
		'via'
	],
	#category : 'StackCollector-WebAPI',
	#package : 'StackCollector-WebAPI'
}

{ #category : 'instance creation' }
D3TraceFrame class >> entry: anEntry [

	^ self new
		  setEntry: anEntry;
		  yourself
]

{ #category : 'accessing' }
D3TraceFrame >> arguments [
	"The arguments of a message: pairs { name. value }"

	^ arguments
]

{ #category : 'converting' }
D3TraceFrame >> asDictionary [

	^ OrderedDictionary new
		  at: 'id' put: self id;
		  at: 'displayName' put: self displayName;
		  at: 'sourceCode' put: self sourceCode;
		  at: 'line' put: line;
		  at: 'column' put: column;
		  at: 'fileName' put: fileName;
		  at: 'kind' put: kind;
		  at: 'depth' put: depth;
		  at: 'callId' put: callId;
		  at: 'step' put: step;
		  at: 'inImport' put: inImport;
		  at: 'selector' put: selector;
		  at: 'receiver' put: receiver;
		  at: 'native' put: native;
		  at: 'resumes' put: resumes;
		  at: 'arguments' put: arguments;
		  at: 'variable' put: variable;
		  at: 'object' put: object;
		  at: 'value' put: value;
		  at: 'via' put: via;
		  yourself
]

{ #category : 'accessing' }
D3TraceFrame >> callId [

	^ callId
]

{ #category : 'accessing' }
D3TraceFrame >> column [

	^ column
]

{ #category : 'accessing' }
D3TraceFrame >> depth [

	^ depth
]

{ #category : 'private' }
D3TraceFrame >> displayNameOf: anEntry [
	"In the conventions of Echo, that the front knows"

	(anEntry isMessage or: [ anEntry isMethod ]) ifTrue: [
		^ String streamContents: [ :stream |
			  stream nextPutAll: selector.
			  receiver ifNotNil: [ stream nextPutAll: ' (recv: '; nextPutAll: receiver; nextPut: $) ].
			  native = true ifTrue: [ stream nextPutAll: ' [native]' ] ] ].
	anEntry isAssignment ifTrue: [
		^ (object ifNil: [ '' ] ifNotNil: [ object , '.' ]) , variable , ' := ' , (value ifNil: [ '?' ]) ].
	anEntry isImport ifTrue: [ ^ anEntry statement ].
	"the printString without its id: 'line main.py:20', 'return add -> 0#... via return'..."
	^ anEntry printString copyAfter: Character space
]

{ #category : 'accessing' }
D3TraceFrame >> fileName [

	^ fileName
]

{ #category : 'accessing' }
D3TraceFrame >> inImport [

	^ inImport
]

{ #category : 'accessing' }
D3TraceFrame >> kind [

	^ kind
]

{ #category : 'accessing' }
D3TraceFrame >> line [

	^ line
]

{ #category : 'accessing' }
D3TraceFrame >> native [

	^ native
]

{ #category : 'accessing' }
D3TraceFrame >> object [

	^ object
]

{ #category : 'accessing' }
D3TraceFrame >> receiver [

	^ receiver
]

{ #category : 'accessing' }
D3TraceFrame >> resumes [

	^ resumes
]

{ #category : 'accessing' }
D3TraceFrame >> selector [

	^ selector
]

{ #category : 'initialization' }
D3TraceFrame >> setEntry: anEntry [

	self
		id: anEntry id;
		sourceCode: (anEntry source ifNil: [ '' ]).
	line := anEntry line.
	column := anEntry column.
	fileName := anEntry file.
	kind := anEntry kind.
	depth := anEntry depth.
	callId := anEntry idOf: anEntry call.
	step := anEntry step.
	inImport := anEntry isInImport.
	(anEntry isMessage or: [ anEntry isMethod or: [ anEntry isReturn or: [ anEntry isMutation ] ] ])
		ifTrue: [ selector := anEntry selector ].
	(anEntry isMessage or: [ anEntry isMethod or: [ anEntry isReturn ] ]) ifTrue: [
		receiver := self textOf: anEntry receiver ].
	anEntry isMessage ifTrue: [
		native := anEntry isNative.
		resumes := anEntry idOf: anEntry resumes.
		arguments := (anEntry arguments collect: [ :each |
			              { each key. self textOf: each value } ]) asArray ].
	(anEntry isAssignment or: [ anEntry isDeletion ]) ifTrue: [ variable := anEntry variable ].
	(anEntry isAssignment or: [ anEntry isDeletion or: [ anEntry isMutation ] ]) ifTrue: [
		object := self textOf: anEntry object ].
	anEntry isAssignment ifTrue: [ value := self textOf: anEntry newValue ].
	anEntry isReturn ifTrue: [
		value := self textOf: anEntry returnValue.
		via := anEntry via ].
	anEntry isYield ifTrue: [ value := self textOf: anEntry yieldedValue ].
	self displayName: (self displayNameOf: anEntry)
]

{ #category : 'accessing' }
D3TraceFrame >> step [

	^ step
]

{ #category : 'private' }
D3TraceFrame >> textOf: aValue [

	^ aValue ifNotNil: [ aValue printString ]
]

{ #category : 'accessing' }
D3TraceFrame >> value [
	"The new value, the value returned or produced, as a string"

	^ value
]

{ #category : 'accessing' }
D3TraceFrame >> variable [

	^ variable
]

{ #category : 'accessing' }
D3TraceFrame >> via [

	^ via
]
