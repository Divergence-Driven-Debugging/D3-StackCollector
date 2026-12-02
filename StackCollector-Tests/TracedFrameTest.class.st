Class {
	#name : 'TracedFrameTest',
	#superclass : 'TestCase',
	#category : 'StackCollector-Tests',
	#package : 'StackCollector-Tests'
}

{ #category : 'tests' }
TracedFrameTest >> testKinds [

	| frame |
	frame := TracedFrame new.
	self deny: frame isSkipped.
	self deny: frame isOuter.
	self deny: frame hasStarted.
	frame beSkipped.
	self assert: frame isSkipped.
	frame markStarted.
	self assert: frame hasStarted
]

{ #category : 'tests' }
TracedFrameTest >> testLastLineWasBreak [

	| frame |
	frame := TracedFrame new.
	self deny: frame lastLineWasBreak.
	frame lastConstructs: { (SourceConstruct new
			 kind: #break startLine: 3 endLine: 3;
			 yourself) }.
	self assert: frame lastLineWasBreak
]

{ #category : 'tests' }
TracedFrameTest >> testLoopCounters [

	| frame outer inner |
	frame := TracedFrame new.
	outer := SourceConstruct new kind: #for startLine: 1 endLine: 5; yourself.
	inner := SourceConstruct new kind: #while startLine: 2 endLine: 4; yourself.

	self assert: (frame loopCountFor: outer) equals: 0.
	self assert: (frame incrementLoop: outer) equals: 1.
	self assert: (frame incrementLoop: inner) equals: 1.
	self assert: (frame incrementLoop: inner) equals: 2.
	self assert: (frame loopCountFor: inner) equals: 2.
	self assert: (frame activeLoops collect: [ :each | each key ]) asArray equals: { outer. inner }.

	frame removeLoop: inner.
	self assert: (frame loopCountFor: inner) equals: 0.
	"re-entering a loop starts a new count"
	self assert: (frame incrementLoop: inner) equals: 1
]
