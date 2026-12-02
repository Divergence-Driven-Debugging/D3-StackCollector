"
I test the Python specific services used by DAPTraceCollector.
"
Class {
	#name : 'PythonLanguageTest',
	#superclass : 'TestCase',
	#category : 'StackCollector-Tests',
	#package : 'StackCollector-Tests'
}

{ #category : 'tests' }
PythonLanguageTest >> testAgentExpressions [

	| expression encoded |
	PythonLanguage agentSource ifNil: [ ^ self skip: 'scripts/d3_agent.py not found' ].
	expression := PythonLanguage agentInstallExpressionForProject: '/my "project"'.
	"the base64 payload is the long string literal of the expression"
	encoded := (expression substrings: '"') detect: [ :each | each size > 200 ].

	self
		assert: encoded base64Decoded utf8Decoded
		equals: PythonLanguage agentSource.
	self assert: (expression includesSubstring: '"<d3-agent>"').
	self assert: (expression includesSubstring: 'ns["install"]("/my \"project\"", "'
			 , PythonLanguage traceScope asString , '")').
	self deny: (expression includesSubstring: '\/').
	self
		assert: (PythonLanguage agentStepExpressionFor: '{"reads": ["a.b"]}')
		equals:
		'__import__("sys").modules["_d3_agent"].step(locals(), globals(), "{\"reads\": [\"a.b\"]}")'
]

{ #category : 'tests' }
PythonLanguageTest >> testExpressionAndModuleFrames [

	self assert: (PythonLanguage isExpressionFrameName: '<genexpr>').
	self assert: (PythonLanguage isExpressionFrameName: '<lambda>').
	self deny: (PythonLanguage isExpressionFrameName: '<module>').
	self deny: (PythonLanguage isExpressionFrameName: 'main').
	self assert: (PythonLanguage isModuleFrameName: '<module>')
]

{ #category : 'tests' }
PythonLanguageTest >> testMutatorAndOutputNames [

	self assert: (PythonLanguage isMutatorName: 'list.append').
	self assert: (PythonLanguage isMutatorName: 'setattr').
	self assert: (PythonLanguage isMutatorName: 'dict.update').
	self deny: (PythonLanguage isMutatorName: 'str.upper').
	self deny: (PythonLanguage isMutatorName: 'len').
	self assert: (PythonLanguage isOutputCallName: 'print').
	self assert: (PythonLanguage isOutputCallName: 'TextIOWrapper.write').
	self deny: (PythonLanguage isOutputCallName: 'len')
]

{ #category : 'tests' }
PythonLanguageTest >> testReturnValueVariable [

	| variables |
	variables := {
		             (self variableNamed: 'x').
		             (self variableNamed: '(return) Item.total').
		             (self variableNamed: '(return) Cart.total').
		             (self variableNamed: '(return) fact') }.

	self
		assert: ((PythonLanguage
				  returnValueVariableIn: variables
				  forFrameNamed: 'total'
				  receiverClass: 'Cart') at: 'name')
		equals: '(return) Cart.total'.
	self
		assert: ((PythonLanguage
				  returnValueVariableIn: variables
				  forFrameNamed: 'fact'
				  receiverClass: nil) at: 'name')
		equals: '(return) fact'.
	self assert: (PythonLanguage
			 returnValueVariableIn: variables
			 forFrameNamed: 'act'
			 receiverClass: nil) isNil
]

{ #category : 'helpers' }
PythonLanguageTest >> variableNamed: aString [

	^ Dictionary new
		  at: 'name' put: aString;
		  at: 'type' put: 'int';
		  yourself
]
