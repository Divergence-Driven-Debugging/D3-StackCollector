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
