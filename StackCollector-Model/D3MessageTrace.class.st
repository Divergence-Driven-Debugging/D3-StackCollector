"
I am the call of a function or a method (`message` in the JSON): `selector` was sent to `receiver` by `sender` with `arguments` (name -> D3Value).

- `native` is true for a call into native code (no frame: `list.append`, `len`, `print`...), `hidden` for a call into a file the debugger never stops in (threading...), `traced` false for a call outside the trace scope;
- `import` is true for the execution of a module by an import;
- `resume` is true when I resume a suspended generator: `resumes` is then the message of its first activation.

The entries of my call are my `children`: my `method` (the activation), its lines, assignments, nested calls, and my `returnTrace`.
"
Class {
	#name : 'D3MessageTrace',
	#superclass : 'D3TraceEntry',
	#instVars : [
		'selector',
		'sender',
		'receiver',
		'arguments',
		'native',
		'hidden',
		'traced',
		'import',
		'resume',
		'resumes'
	],
	#category : 'StackCollector-Model-Entries',
	#package : 'StackCollector-Model',
	#tag : 'Entries'
}

{ #category : 'accessing' }
D3MessageTrace class >> type [

	^ 'message'
]

{ #category : 'comparing' }
D3MessageTrace >> argumentNamed: aString [
	"The value given to an argument, nil if I have none of this name"

	^ self comparedArguments
		  detect: [ :each | each key = aString ]
		  ifFound: [ :each | each value ]
		  ifNone: [ nil ]
]

{ #category : 'accessing' }
D3MessageTrace >> arguments [

	^ arguments
]

{ #category : 'comparing' }
D3MessageTrace >> callName [
	"What is called: Counter.add for a method, evens for a function"

	^ (self isSentToSelf and: [ receiver notNil and: [ arguments first key = 'self' ] ])
		  ifTrue: [ receiver className , '.' , selector ]
		  ifFalse: [ selector ]
]

{ #category : 'navigating' }
D3MessageTrace >> calls [
	"The calls made during my call"

	^ self children select: [ :each | each isMessage ]
]

{ #category : 'comparing' }
D3MessageTrace >> comparedArguments [
	"My arguments, without the receiver (self, cls): its state is what is assigned to its
	 attributes, not what this call was given"

	^ self isSentToSelf
		  ifTrue: [ arguments allButFirst ]
		  ifFalse: [ arguments ]
]

{ #category : 'comparing' }
D3MessageTrace >> differingArgumentsFrom: aMessage [
	"The names of the arguments whose values are not equivalent, or that only one of us has.
	 A resumed generator is given no argument: they are those of its first activation"

	| names |
	(self isResume or: [ aMessage isResume ]) ifTrue: [ ^ #(  ) ].
	names := (self comparedArguments collect: [ :each | each key ]) asOrderedCollection.
	aMessage comparedArguments do: [ :each |
		(names includes: each key) ifFalse: [ names add: each key ] ].
	^ names reject: [ :name |
		  self value: (self argumentNamed: name) isEquivalentTo: (aMessage argumentNamed: name) ]
]

{ #category : 'navigating' }
D3MessageTrace >> firstActivation [
	"The message of the first activation of my generator, myself if I am not a resume"

	^ (resumes isKindOf: D3TraceEntry)
		  ifTrue: [ resumes firstActivation ]
		  ifFalse: [ self ]
]

{ #category : 'accessing' }
D3MessageTrace >> hidden [

	^ hidden
]

{ #category : 'accessing' }
D3MessageTrace >> import [

	^ import
]

{ #category : 'comparing' }
D3MessageTrace >> isEquivalentTo: anEntry [
	"The same event with equivalent values (see D3Value>>#isEquivalentTo:)"

	^ (self isSimilarTo: anEntry) and: [ (self value: receiver isEquivalentTo: anEntry receiver)
		  and: [ self arguments: arguments equivalentTo: anEntry arguments ] ]
]

{ #category : 'testing' }
D3MessageTrace >> isHidden [

	^ hidden = true
]

{ #category : 'testing' }
D3MessageTrace >> isMessage [

	^ true
]

{ #category : 'testing' }
D3MessageTrace >> isModuleImport [

	^ import = true
]

{ #category : 'testing' }
D3MessageTrace >> isNative [

	^ native = true
]

{ #category : 'testing' }
D3MessageTrace >> isResume [

	^ resume = true
]

{ #category : 'testing' }
D3MessageTrace >> isSentToSelf [
	"True when my first argument is the receiver: a method, or a class method"

	^ arguments notEmpty and: [ #( 'self' 'cls' ) includes: arguments first key ]
]

{ #category : 'comparing' }
D3MessageTrace >> isSimilarTo: anEntry [
	"The same event (other values allowed)"

	^ anEntry class = self class and: [ selector = anEntry selector ]
]

{ #category : 'testing' }
D3MessageTrace >> isTraced [
	"False for a call out of the trace scope"

	^ traced ~= false
]

{ #category : 'navigating' }
D3MessageTrace >> method [
	"My activation (the 'method' entry), nil for a native call"

	^ self children detect: [ :each | each isMethod ] ifNone: [ nil ]
]

{ #category : 'accessing' }
D3MessageTrace >> native [

	^ native
]

{ #category : 'printing' }
D3MessageTrace >> printDetailsOn: aStream [

	aStream space; nextPutAll: selector.
	receiver ifNotNil: [ aStream nextPutAll: ' (recv: '; print: receiver; nextPut: $) ].
	self isNative ifTrue: [ aStream nextPutAll: ' native' ].
	(resumes isKindOf: D3TraceEntry) ifTrue: [ aStream nextPutAll: ' resumes #'; print: resumes id ]
]

{ #category : 'reading' }
D3MessageTrace >> readSpecificFrom: aDictionary [

	selector := self textAt: 'message_name' in: aDictionary.
	sender := self valueAt: 'sender' in: aDictionary.
	receiver := self valueAt: 'receiver' in: aDictionary.
	arguments := self argumentsAt: 'args' in: aDictionary.
	native := aDictionary at: 'native' ifAbsent: [ nil ].
	hidden := aDictionary at: 'hidden' ifAbsent: [ nil ].
	traced := aDictionary at: 'traced' ifAbsent: [ nil ].
	import := aDictionary at: 'import' ifAbsent: [ nil ].
	resume := aDictionary at: 'resume' ifAbsent: [ nil ].
	resumes := aDictionary at: 'resumes' ifAbsent: [ nil ]
]

{ #category : 'accessing' }
D3MessageTrace >> receiver [

	^ receiver
]

{ #category : 'accessing' }
D3MessageTrace >> referencedValues [
	"The values of the debuggee I refer to"

	^ ({ sender. receiver } , (arguments collect: [ :each | each value ])) select: [ :each | each notNil ]
]

{ #category : 'reading' }
D3MessageTrace >> resolveLinksIn: aModel [

	super resolveLinksIn: aModel.
	resumes := aModel resolve: resumes
]

{ #category : 'accessing' }
D3MessageTrace >> resume [

	^ resume
]

{ #category : 'accessing' }
D3MessageTrace >> resumes [

	^ resumes
]

{ #category : 'navigating' }
D3MessageTrace >> returnTrace [
	"The 'return' entry of my call, nil if it was never left"

	^ self children reverse detect: [ :each | each isReturn ] ifNone: [ nil ]
]

{ #category : 'navigating' }
D3MessageTrace >> returnValue [
	"What my call answered (a D3Value), nil if unknown"

	^ self returnTrace ifNotNil: [ :return | return returnValue ]
]

{ #category : 'accessing' }
D3MessageTrace >> selector [

	^ selector
]

{ #category : 'accessing' }
D3MessageTrace >> sender [

	^ sender
]

{ #category : 'comparing' }
D3MessageTrace >> stateKey [
	"The state I set: the arguments of a call made by a method. A resume sets none"

	^ self isResume
		  ifTrue: [ nil ]
		  ifFalse: [ self enclosingSelector , '>>' , self callName , '()' ]
]

{ #category : 'accessing' }
D3MessageTrace >> traced [

	^ traced
]

{ #category : 'writing' }
D3MessageTrace >> writeSpecificOn: aDictionary [

	aDictionary at: 'message_name' put: selector.
	aDictionary at: 'sender' put: (self jsonOf: sender).
	aDictionary at: 'receiver' put: (self jsonOf: receiver).
	aDictionary at: 'args' put: (self jsonOfArguments: arguments).
	self put: native at: 'native' in: aDictionary.
	self put: hidden at: 'hidden' in: aDictionary.
	self put: traced at: 'traced' in: aDictionary.
	self put: import at: 'import' in: aDictionary.
	self put: resume at: 'resume' in: aDictionary.
	self put: (self idOf: resumes) at: 'resumes' in: aDictionary
]
