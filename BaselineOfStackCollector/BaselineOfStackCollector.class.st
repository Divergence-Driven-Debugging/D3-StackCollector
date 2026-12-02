Class {
	#name : 'BaselineOfStackCollector',
	#superclass : 'BaselineOf',
	#category : 'BaselineOfStackCollector',
	#package : 'BaselineOfStackCollector'
}

{ #category : 'baselines' }
BaselineOfStackCollector >> baseline: spec [

	<baseline>
	spec for: #common do: [
			spec
				baseline: 'TreeSitter' with: [
						spec
							loads: #( 'default' 'typescript' 'java' 'python' );
							repository: 'github://Evref-BL/Pharo-Tree-Sitter:main/src' ];
				baseline: 'PharoDAPClient'
				with: [
				spec repository: 'github://Pharo-XP-Tools/sindarin-dap:main' ];
				package: 'StackCollector'
				with: [ spec requires: #( 'TreeSitter' 'PharoDAPClient' ) ];
				package: 'StackCollector-Tests'
				with: [ spec requires: #( 'StackCollector' ) ];
				package: 'StackCollector-Model';
				package: 'StackCollector-Model-Tests'
				with: [ spec requires: #( 'StackCollector-Model' ) ].
			"the back end of the D3 web API server, for the model"
			spec
				baseline: 'D3WebAPI' with: [
					spec repository: 'github://Divergence-Driven-Debugging/D3-WebAPI-Implementation:main/pharo' ];
				package: 'StackCollector-WebAPI'
				with: [ spec requires: #( 'StackCollector-Model' 'D3WebAPI' ) ];
				package: 'StackCollector-WebAPI-Tests'
				with: [ spec requires: #( 'StackCollector-WebAPI' 'StackCollector-Model-Tests' ) ].
			spec
				group: 'default' with: #( 'StackCollector' 'StackCollector-Tests' 'StackCollector-Model' 'StackCollector-Model-Tests' );
				"the model of the traces alone, without the collector (for Echo...)"
				group: 'model' with: #( 'StackCollector-Model' 'StackCollector-Model-Tests' );
				group: 'webapi' with: #( 'StackCollector-WebAPI' 'StackCollector-WebAPI-Tests' );
				group: 'all' with: #( 'default' 'webapi' ) ]
]
