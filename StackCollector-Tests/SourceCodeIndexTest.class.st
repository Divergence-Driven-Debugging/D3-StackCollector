"
I test SourceCodeIndex on Python sources, parsed by the real tree-sitter Python grammar.
The assignment targets are also tested on JavaScript and Java lines: the cases of the former AssignmentCollector tests.
"
Class {
	#name : 'SourceCodeIndexTest',
	#superclass : 'TestCase',
	#category : 'StackCollector-Tests',
	#package : 'StackCollector-Tests'
}

{ #category : 'helpers' }
SourceCodeIndexTest >> assertTargetsOf: someCases in: aSupportedLanguage [
	"someCases are associations: a line of source -> the targets of its assignments, in order"

	someCases do: [ :case |
		| targets |
		targets := (((SourceCodeIndex source: case key language: aSupportedLanguage)
			             constructsAtLine: 1) select: [ :each | each kind = #assignment ])
			           flatCollect: [ :each | each targets ].
		self
			assert: targets asArray = case value
			description: [ case key , ' binds ' , targets asArray printString ] ]
]

{ #category : 'helpers' }
SourceCodeIndexTest >> construct: aKind atLine: aNumber in: anIndex [

	^ (anIndex constructsAtLine: aNumber)
		  detect: [ :each | each kind = aKind ]
		  ifNone: [ nil ]
]

{ #category : 'helpers' }
SourceCodeIndexTest >> indexFor: aString [

	^ SourceCodeIndex source: aString language: PythonLanguage
]

{ #category : 'tests' }
SourceCodeIndexTest >> testAssignmentTargets [

	| index |
	index := self indexFor: 'a, self.b = 1, 2
c = d = 3
e += 1'.

	self
		assert: (self construct: #assignment atLine: 1 in: index) targets
		equals: #( 'a' 'self.b' ).
	self
		assert: ((index constructsAtLine: 2) flatCollect: [ :each | each targets ])
			asSet
		equals: #( 'c' 'd' ) asSet.
	self
		assert: (self construct: #assignment atLine: 3 in: index) targets
		equals: #( 'e' )
]

{ #category : 'tests' }
SourceCodeIndexTest >> testAssignmentTargetsInJava [
	"The cases of the former AssignmentCollectorJavaTest: each line, parsed alone, binds these targets"

	self
		assertTargetsOf: {
			('obj.foo = bar;' -> #( 'obj.foo' )).
			('x += 1;' -> #( 'x' )).
			('String a = b = c = d;' -> #( 'a' 'b' 'c' )).
			('float x = 1; double y = 2;' -> #( 'x' 'y' )).
			('System.out.println(x);' -> #(  )).
			('x = 1;' -> #( 'x' )).
			('arr[0] = 1;' -> #( 'arr[0]' )).
			('int x = 1;' -> #( 'x' )).
			('String name = "Bob";' -> #( 'name' )).
			('int x = 1, y = 2;' -> #( 'x' 'y' )).
			('final int count = 42;' -> #( 'count' )).
			('this.value = value;' -> #( 'this.value' )).
			('myObject.field += 10;' -> #( 'myObject.field' )).
			('for(int i = 0; i < 10; i ++)' -> #( 'i' )).
			('Map<String, Integer> map = new HashMap<>();' -> #( 'map' )).
			('this.x = this.y = 1;' -> #( 'this.x' 'this.y' )) }
		in: JavaLanguage
]

{ #category : 'tests' }
SourceCodeIndexTest >> testAssignmentTargetsInJavaScript [
	"The cases of the former AssignmentCollectorJSTest: each line, parsed alone, binds these targets"

	self
		assertTargetsOf: {
			('obj.foo = bar' -> #( 'obj.foo' )).
			('x += 1' -> #( 'x' )).
			('a = b = c = d' -> #( 'a' 'b' 'c' )).
			('[a, [b, c]] = x' -> #( 'a' 'b' 'c' )).
			('[a, b] = x' -> #( 'a' 'b' )).
			('let [a, b] = x' -> #( 'a' 'b' )).
			('let [a, b, c, d, e, f] = [1, 2, 3, 4, 5, 6]' -> #( 'a' 'b' 'c' 'd' 'e' 'f' )).
			('x = 1; y = 2' -> #( 'x' 'y' )).
			('console.log(x)' -> #(  )).
			('x = 1' -> #( 'x' )).
			('let [a, ...rest] = x' -> #( 'a' 'rest' )).
			('arr[0] = 1' -> #( 'arr[0]' )).
			('let [a, b] = [1, 2]' -> #( 'a' 'b' )).
			('let x = 1' -> #( 'x' )).
			('let {a, b} = x' -> #( 'a' 'b' )).
			('let {a: {b, c}} = x' -> #( 'b' 'c' )).
			('let {a, ...rest} = x' -> #( 'a' 'rest' )).
			('foo(x, y)' -> #(  )).
			('({a} = x)' -> #( 'a' )) }
		in: JSLanguage
]

{ #category : 'tests' }
SourceCodeIndexTest >> testAssignmentTargetsInPython [
	"The cases of the former AssignmentCollectorPythonTest: each line, parsed alone, binds these targets"

	self
		assertTargetsOf: {
			('obj.foo = bar' -> #( 'obj.foo' )).
			('x += 1' -> #( 'x' )).
			('a = b = c = d' -> #( 'a' 'b' 'c' )).
			('(a, (b, c)) = x' -> #( 'a' 'b' 'c' )).
			('(a, b): tuple[int, int] = x' -> #( 'a' 'b' )).
			('[a, b] = x' -> #( 'a' 'b' )).
			('a, b, c, d, e, f = 1, 2, 3, 4, 5, 6' -> #( 'a' 'b' 'c' 'd' 'e' 'f' )).
			('x = 1; y = 2' -> #( 'x' 'y' )).
			('print(x)' -> #(  )).
			('x = 1' -> #( 'x' )).
			('a, *rest = x' -> #( 'a' 'rest' )).
			('arr[0] = 1' -> #( 'arr[0]' )).
			('a, b = 1, 2' -> #( 'a' 'b' )).
			('x: int = 1' -> #( 'x' )) }
		in: PythonLanguage
]

{ #category : 'tests' }
SourceCodeIndexTest >> testCallLines [

	| index |
	index := self indexFor: 'x = 1
y = f(x,
      2)
z = x + y'.

	self deny: (index hasCallAtLine: 1).
	self assert: (index hasCallAtLine: 2).
	self assert: (index hasCallAtLine: 3).
	self deny: (index hasCallAtLine: 4)
]

{ #category : 'tests' }
SourceCodeIndexTest >> testDefaultParametersAreNotAssignments [
	"The line of a signature split over several lines, parsed alone, looks like assignments"

	| index |
	index := self indexFor: 'def floatstr(o, allow_nan=True,
        _repr=float.__repr__, _inf=1, _neginf=-1):
    return o'.

	self assert: (index constructsAtLine: 1) isEmpty.
	self assert: (index constructsAtLine: 2) isEmpty
]

{ #category : 'tests' }
SourceCodeIndexTest >> testDeleteAndWalrus [

	| index |
	index := self indexFor: 'del d["a"], x
if (n := len(d)) > 0:
    pass'.

	self
		assert: (self construct: #delete atLine: 1 in: index) targets
		equals: #( 'd["a"]' 'x' ).
	self
		assert: (self construct: #assignment atLine: 2 in: index) targets
		equals: #( 'n' ).
	self assert: (self construct: #if atLine: 2 in: index) notNil
]

{ #category : 'tests' }
SourceCodeIndexTest >> testForLoop [

	| index loop |
	index := self indexFor: 'for i, x in enumerate(items):
    total += x
    if x:
        break
else:
    done = True
after = 1'.
	loop := self construct: #for atLine: 1 in: index.

	self assert: loop isLoop.
	self assert: loop targets equals: #( 'i' 'x' ).
	self assert: loop condition equals: 'enumerate(items)'.
	self assert: loop bodyStart equals: 2.
	self assert: loop bodyEnd equals: 4.
	self assert: (loop elseIncludesLine: 6).
	self assert: (loop loopIncludesLine: 4).
	self deny: (loop loopIncludesLine: 6).
	self assert: (self construct: #break atLine: 4 in: index) notNil
]

{ #category : 'tests' }
SourceCodeIndexTest >> testHandlers [

	| index except |
	index := self indexFor: 'try:
    f()
except KeyError as e:
    g(e)
finally:
    h()
k()'.
	except := self construct: #except atLine: 3 in: index.

	self assert: except targets equals: #( 'e' ).
	self assert: except headerEnd equals: 3.
	self assert: (index handlerKindAtLine: 4) equals: #except.
	self assert: (index handlerKindAtLine: 6) equals: #finally.
	self assert: (index handlerKindAtLine: 2) isNil.
	self assert: (index handlerKindAtLine: 7) isNil
]

{ #category : 'tests' }
SourceCodeIndexTest >> testIfElif [

	| index if elif |
	index := self indexFor: 'if x < 0:
    kind = 1
elif x == 0:
    kind = 2
else:
    kind = 3
if y: z = 1'.
	if := self construct: #if atLine: 1 in: index.
	elif := self construct: #elif atLine: 3 in: index.

	self assert: if condition equals: 'x < 0'.
	self assert: (if bodyIncludesLine: 2).
	self deny: (if bodyIncludesLine: 3).
	self deny: if isSingleLine.
	self assert: elif condition equals: 'x == 0'.
	self assert: (elif bodyIncludesLine: 4).
	self deny: (elif bodyIncludesLine: 6).
	self assert: (self construct: #if atLine: 7 in: index) isSingleLine
]

{ #category : 'tests' }
SourceCodeIndexTest >> testImport [

	| index |
	index := self indexFor: 'import os
from a.b import (c,
    d)'.

	self
		assert: (self construct: #import atLine: 1 in: index) condition
		equals: 'import os'.
	self assert: (self construct: #import atLine: 2 in: index) notNil
]

{ #category : 'tests' }
SourceCodeIndexTest >> testMatch [

	| index match |
	index := self indexFor: 'match kind:
    case "neg":
        r = -1
    case _:
        r = 1'.
	match := self construct: #match atLine: 1 in: index.

	self assert: match condition equals: 'kind'.
	self assert: match alternatives size equals: 2.
	self assert: match alternatives first condition equals: '"neg"'.
	self assert: (match alternatives first bodyIncludesLine: 3).
	self assert: (match alternatives second bodyIncludesLine: 5).
	self assert: (match alternatives second headerIncludesLine: 4)
]

{ #category : 'tests' }
SourceCodeIndexTest >> testMultiLineAssignment [

	| index assignment |
	index := self indexFor: 'PLURALS = [
    1,
    2,
]
x = 1'.
	assignment := self construct: #assignment atLine: 1 in: index.

	self assert: assignment targets equals: #( 'PLURALS' ).
	self assert: assignment headerEnd equals: 4
]

{ #category : 'tests' }
SourceCodeIndexTest >> testWhileAndWith [

	| index while with |
	index := self indexFor: 'while n > 0:
    n -= 1
with open(p) as f, lock:
    f.read()'.
	while := self construct: #while atLine: 1 in: index.
	with := self construct: #with atLine: 3 in: index.

	self assert: while condition equals: 'n > 0'.
	self assert: (while bodyIncludesLine: 2).
	self assert: with targets equals: #( 'f' ).
	self assert: with headerEnd equals: 3.
	self assert: (with bodyIncludesLine: 4)
]
