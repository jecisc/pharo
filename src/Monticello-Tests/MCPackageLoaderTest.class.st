Class {
	#name : 'MCPackageLoaderTest',
	#superclass : 'MCTestCase',
	#instVars : [
		'loader'
	],
	#category : 'Monticello-Tests-Base',
	#package : 'Monticello-Tests',
	#tag : 'Base'
}

{ #category : 'running' }
MCPackageLoaderTest >> setUp [
	super setUp.
	loader := MCPackageLoader new.
]

{ #category : 'tests' }
MCPackageLoaderTest >> testCanLoadSnapshotInAnotherEnvironment [

	| env package |
	env := SystemEnvironment new.
	env at: #MCSnapshotTest put: MCSnapshotTest. 
	loader installSnapshot: self mockSnapshot.
	loader targetEnvironment: env.
	
	loader load.
	
	package := self packageOrganizer packageNamed: MCSnapshotResource mockPackageName.
	
	self assert: (env classNames includesAll: package definedClassNames).
	self assert: ((env allMethods collect: #name) includesAll: (package methods collect: #name)).

]

{ #category : 'tests' }
MCPackageLoaderTest >> testLayoutThatLosesIndexedFieldsIsNotLoaded [
	"The loader resumes the warnings of the class definitions. This one is an error: the loader reports the definition that it could not load, and the instances keep their fields"

	| factory class instance message |
	factory := ClassFactoryForTestCase environment: self class environment.
	[
		class := factory newClass.
		loader addDefinition: class asClassDefinition.
		class classInstaller update: class to: [ :builder | builder layoutClass: VariableLayout ].
		instance := class new: 2.

		[ loader load ] on: Warning do: [ :warning |
			message := warning messageText.
			warning resume ].

		self assert: (message includesSubstring: 'cannot hold all the indexed fields of 1 of its instances').
		self assert: class isVariable.
		self assert: instance basicSize equals: 2 ] ensure: [ factory cleanUp ]
]
