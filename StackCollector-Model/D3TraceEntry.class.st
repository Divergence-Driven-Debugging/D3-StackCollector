"
I am one entry of a D3 execution trace, rebuilt from the JSON written by the `DAPTraceCollector` (its class comment describes the format). I follow the Echo trace model (`EchoTrace`), extended to all the entry types.

Each type of entry (the key `type`: `message`, `method`, `return`, `assignment`...) is one of my subclasses, which answers it on its class side (`type`). `D3TraceEntry fromJson: aDictionary` builds the entry of the right class; `D3TraceModel` builds them all and links them.

I read the keys common to all the entries:
- `id`: my position in the trace (1, 2...), `step`: the debugger stop where I was recorded;
- `call`: the `D3MessageTrace` of the call I belong to (`call_id` in the JSON), nil at the root; it is also my `parent`, and I am one of its `children`;
- `depth`: the depth of that call (the root call is at 1);
- `executedCode`: where I happened, a `D3CodeLocation` (`file`, `line`, `column`);
- `inImport`: true when I happened while a module was being imported.

My subclasses read and write their own keys (`readSpecificFrom:`, `writeSpecificOn:`). The keys that nobody knows are kept in `extra`: `asDictionary` answers the JSON entry I was read from, unchanged.

To compare two runs, as Echo does: `isSimilarTo:` (the same event, other values allowed) and `isEquivalentTo:` (the same event with equivalent values: same class and same structure, whatever their hash).

To move in the trace, forward and backward, as the commands of a debugger:
- `next` / `previous`: the entry just after / before me, whatever its call (step into, and back);
- `nextInCall` / `previousInCall`: the next / previous entry of my call, over what the calls it made did (step over, and back); nil at the ends of my call;
- `nextAfterCall`: the entry of the caller that follows the end of my call (step out); `call` is the way back (the message that started it);
- `nextSatisfying:` / `previousSatisfying:`: the nearest entry after / before me for which a block is true (the next assignment, the previous call of `add`...).
"
Class {
	#name : 'D3TraceEntry',
	#superclass : 'Object',
	#instVars : [
		'id',
		'step',
		'depth',
		'call',
		'executedCode',
		'inImport',
		'children',
		'source',
		'extra',
		'previous',
		'next'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'reading' }
D3TraceEntry class >> classesByType [
	"The value of the key 'type' -> the class of its entries"

	| classes |
	classes := Dictionary new.
	self allSubclassesDo: [ :each |
		each type ifNotNil: [ :type | classes at: type put: each ] ].
	^ classes
]

{ #category : 'reading' }
D3TraceEntry class >> fromJson: aDictionary [
	"The entry of aDictionary (an entry of the JSON trace), of the class of its type"

	^ self fromJson: aDictionary classes: self classesByType
]

{ #category : 'reading' }
D3TraceEntry class >> fromJson: aDictionary classes: aDictionaryOfClasses [

	| type |
	type := aDictionary at: 'type' ifAbsent: [
		        self error: 'An entry of a D3 trace has a type' ].
	^ (aDictionaryOfClasses at: type asString ifAbsent: [ D3UnknownTrace ]) new
		  readFrom: aDictionary;
		  yourself
]

{ #category : 'accessing' }
D3TraceEntry class >> type [
	"The value of the key 'type' of my entries, nil for an abstract class"

	^ nil
]

{ #category : 'accessing' }
D3TraceEntry >> addChild: anEntry [

	self children add: anEntry
]

{ #category : 'comparing' }
D3TraceEntry >> arguments: someArguments equivalentTo: otherArguments [

	someArguments size = otherArguments size ifFalse: [ ^ false ].
	someArguments with: otherArguments do: [ :mine :theirs |
		(mine key = theirs key and: [
			 self value: mine value isEquivalentTo: theirs value ]) ifFalse: [
			^ false ] ].
	^ true
]

{ #category : 'reading' }
D3TraceEntry >> argumentsAt: aKey in: aDictionary [
	"The arguments of a call: name -> D3Value"

	^ ((aDictionary at: aKey ifAbsent: [ #(  ) ]) collect: [ :each |
		   (each at: 'name') -> (D3Value fromJson: (each at: 'value' ifAbsent: [ nil ])) ])
		  asArray
]

{ #category : 'writing' }
D3TraceEntry >> asDictionary [
	"The JSON entry I was read from"

	| dictionary |
	dictionary := Dictionary new.
	dictionary at: 'id' put: id.
	self put: step at: 'step' in: dictionary.
	dictionary at: 'type' put: self kind.
	self put: (self idOf: call) at: 'call_id' in: dictionary.
	self put: depth at: 'depth' in: dictionary.
	self put: (self jsonOf: executedCode) at: 'executed_code' in: dictionary.
	self put: inImport at: 'in_import' in: dictionary.
	self writeSpecificOn: dictionary.
	extra ifNotNil: [ dictionary addAll: extra ].
	^ dictionary
]

{ #category : 'accessing' }
D3TraceEntry >> call [
	"The D3MessageTrace of the call I belong to, nil at the root"

	^ call
]

{ #category : 'navigating' }
D3TraceEntry >> callStack [
	"The calls I am in, the innermost first"

	| calls current |
	calls := OrderedCollection new.
	current := call.
	[ current isKindOf: D3TraceEntry ] whileTrue: [
		calls add: current.
		current := current call ].
	^ calls
]

{ #category : 'accessing' }
D3TraceEntry >> children [
	"The entries of my call, when I am a message"

	^ children ifNil: [ children := OrderedCollection new ]
]

{ #category : 'accessing' }
D3TraceEntry >> column [

	^ executedCode ifNotNil: [ :code | code column ]
]

{ #category : 'accessing' }
D3TraceEntry >> depth [

	^ depth
]

{ #category : 'navigating' }
D3TraceEntry >> enclosingSelector [
	"The selector of the call I am in, as Echo's enclosingMethodOf:"

	^ (call isKindOf: D3TraceEntry)
		  ifTrue: [ call selector ]
		  ifFalse: [ '<module>' ]
]

{ #category : 'accessing' }
D3TraceEntry >> executedCode [
	"Where I happened, a D3CodeLocation"

	^ executedCode
]

{ #category : 'accessing' }
D3TraceEntry >> extra [
	"The keys of my JSON entry that no class of the model knows"

	^ extra ifNil: [ Dictionary new ]
]

{ #category : 'reading' }
D3TraceEntry >> extraAt: aKey put: anObject [

	(extra ifNil: [ extra := Dictionary new ]) at: aKey put: anObject
]

{ #category : 'accessing' }
D3TraceEntry >> file [

	^ executedCode ifNotNil: [ :code | code file ]
]

{ #category : 'accessing' }
D3TraceEntry >> id [

	^ id
]

{ #category : 'writing' }
D3TraceEntry >> idOf: anEntryOrId [

	^ (anEntryOrId isKindOf: D3TraceEntry)
		  ifTrue: [ anEntryOrId id ]
		  ifFalse: [ anEntryOrId ]
]

{ #category : 'testing' }
D3TraceEntry >> isAssignment [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isBranch [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isDeletion [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isEnd [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isEquivalentTo: anEntry [
	"The same event with equivalent values: what two runs of a stable program share"

	^ self isSimilarTo: anEntry
]

{ #category : 'testing' }
D3TraceEntry >> isException [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isExceptionHandled [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isExceptionUncaught [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isImport [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isInImport [

	^ inImport = true
]

{ #category : 'testing' }
D3TraceEntry >> isLine [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isLoop [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isMessage [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isMethod [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isMutation [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isOutput [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isReturn [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isSimilarTo: anEntry [
	"The same kind of event at the same place of the code"

	^ anEntry class = self class and: [
		  self file = anEntry file and: [ self line = anEntry line ] ]
]

{ #category : 'testing' }
D3TraceEntry >> isUnknown [

	^ false
]

{ #category : 'testing' }
D3TraceEntry >> isYield [

	^ false
]

{ #category : 'json' }
D3TraceEntry >> jsonOf: anObject [

	^ anObject ifNotNil: [ anObject asJson ]
]

{ #category : 'json' }
D3TraceEntry >> jsonOfArguments: aCollection [

	^ (aCollection collect: [ :each |
		   Dictionary new
			   at: 'name' put: each key;
			   at: 'value' put: (self jsonOf: each value);
			   yourself ]) asArray
]

{ #category : 'accessing' }
D3TraceEntry >> kind [
	"My type in the JSON: 'message', 'assignment'..."

	^ self class type
]

{ #category : 'accessing' }
D3TraceEntry >> line [

	^ executedCode ifNotNil: [ :code | code line ]
]

{ #category : 'navigating' }
D3TraceEntry >> next [
	"The entry just after me in the trace, whatever its call (step into); nil for the last one"

	^ next
]

{ #category : 'navigating' }
D3TraceEntry >> next: anEntry [
	"Set by D3TraceModel when it loads the trace"

	next := anEntry
]

{ #category : 'navigating' }
D3TraceEntry >> nextAfterCall [
	"The entry of the caller that follows the end of my call (step out); nil at the root"

	^ (call isKindOf: D3TraceEntry) ifTrue: [ call nextInCall ]
]

{ #category : 'navigating' }
D3TraceEntry >> nextInCall [
	"The next entry of my call, after what the calls it made did (step over); nil at its end"

	^ self siblingAt: 1
]

{ #category : 'navigating' }
D3TraceEntry >> nextSatisfying: aBlock [
	"The nearest entry after me for which aBlock is true, nil if none"

	| current |
	current := next.
	[ current isNil or: [ aBlock value: current ] ] whileFalse: [
		current := current next ].
	^ current
]

{ #category : 'accessing' }
D3TraceEntry >> parent [
	"As EchoTrace: the call I belong to"

	^ call
]

{ #category : 'navigating' }
D3TraceEntry >> previous [
	"The entry just before me in the trace, whatever its call (step back); nil for the first one"

	^ previous
]

{ #category : 'navigating' }
D3TraceEntry >> previous: anEntry [
	"Set by D3TraceModel when it loads the trace"

	previous := anEntry
]

{ #category : 'navigating' }
D3TraceEntry >> previousInCall [
	"The previous entry of my call, before what the calls it made did (step back over);
	 nil at its start"

	^ self siblingAt: -1
]

{ #category : 'navigating' }
D3TraceEntry >> previousSatisfying: aBlock [
	"The nearest entry before me for which aBlock is true, nil if none"

	| current |
	current := previous.
	[ current isNil or: [ aBlock value: current ] ] whileFalse: [
		current := current previous ].
	^ current
]

{ #category : 'printing' }
D3TraceEntry >> printDetailsOn: aStream [
]

{ #category : 'printing' }
D3TraceEntry >> printOn: aStream [

	aStream nextPut: $#; print: id; space; nextPutAll: self kind.
	self printDetailsOn: aStream
]

{ #category : 'writing' }
D3TraceEntry >> put: anObject at: aKey in: aDictionary [
	"The optional keys are written only when they have a value"

	anObject ifNotNil: [ aDictionary at: aKey put: anObject ]
]

{ #category : 'reading' }
D3TraceEntry >> readFrom: aDictionary [
	"Read the keys common to all the entries, then mine; keep the others"

	| known |
	id := aDictionary at: 'id'.
	step := aDictionary at: 'step' ifAbsent: [ nil ].
	depth := aDictionary at: 'depth' ifAbsent: [ nil ].
	call := aDictionary at: 'call_id' ifAbsent: [ nil ].
	executedCode := D3CodeLocation fromJson: (aDictionary at: 'executed_code' ifAbsent: [ nil ]).
	inImport := aDictionary at: 'in_import' ifAbsent: [ nil ].
	self readSpecificFrom: aDictionary.
	known := self asDictionary.
	aDictionary keysAndValuesDo: [ :key :value |
		(known includesKey: key) ifFalse: [ self extraAt: key put: value ] ]
]

{ #category : 'reading' }
D3TraceEntry >> readSpecificFrom: aDictionary [
	"Read the keys of my type"
]

{ #category : 'accessing' }
D3TraceEntry >> referencedValues [
	"The values of the debuggee I refer to (D3Value)"

	^ #(  )
]

{ #category : 'reading' }
D3TraceEntry >> resolveLinksIn: aModel [
	"Replace the ids of the entries I refer to by these entries"

	call := aModel resolve: call
]

{ #category : 'navigating' }
D3TraceEntry >> siblingAt: anOffset [
	"The entry of my call anOffset entries after me (before if negative), nil out of it.
	 The entries without call (the roots) are the siblings of each other"

	| siblings index |
	(call isKindOf: D3TraceEntry) ifFalse: [
		| inRoots |
		inRoots := [ :each | (each call isKindOf: D3TraceEntry) not ].
		^ anOffset > 0
			  ifTrue: [ self nextSatisfying: inRoots ]
			  ifFalse: [ self previousSatisfying: inRoots ] ].
	siblings := call children.
	index := (siblings identityIndexOf: self) + anOffset.
	^ (index between: 1 and: siblings size) ifTrue: [ siblings at: index ]
]

{ #category : 'accessing' }
D3TraceEntry >> source [
	"The source code of my line, once read by D3TraceModel>>#resolveSourcesIn:"

	^ source
]

{ #category : 'accessing' }
D3TraceEntry >> source: aString [

	source := aString
]

{ #category : 'comparing' }
D3TraceEntry >> stateKey [
	"What state I set (a variable, the arguments of a call), nil when I set none. Two runs
	 set the same state when the keys are equal"

	^ nil
]

{ #category : 'accessing' }
D3TraceEntry >> step [
	"The debugger stop where I was recorded"

	^ step
]

{ #category : 'reading' }
D3TraceEntry >> textAt: aKey in: aDictionary [
	"A string of the JSON; the dictionaries answered by the collector may hold symbols"

	^ (aDictionary at: aKey ifAbsent: [ nil ]) ifNotNil: [ :text |
		  text isSymbol
			  ifTrue: [ text asString ]
			  ifFalse: [ text ] ]
]

{ #category : 'comparing' }
D3TraceEntry >> value: aValue isEquivalentTo: anotherValue [

	^ aValue isNil
		  ifTrue: [ anotherValue isNil ]
		  ifFalse: [ aValue isEquivalentTo: anotherValue ]
]

{ #category : 'reading' }
D3TraceEntry >> valueAt: aKey in: aDictionary [

	^ D3Value fromJson: (aDictionary at: aKey ifAbsent: [ nil ])
]

{ #category : 'writing' }
D3TraceEntry >> writeSpecificOn: aDictionary [
	"Write the keys of my type"
]
