"
I check how a modification of a hierarchy migrates the existing instances: only the classes whose instances change shape migrate them, no value is lost, and the blocks created on them still run.
"
Class {
	#name : 'ShInstanceMigrationTest',
	#superclass : 'ShClassModificationTest',
	#category : 'Shift-ClassBuilder-Tests-Installer',
	#package : 'Shift-ClassBuilder-Tests',
	#tag : 'Installer'
}

{ #category : 'helpers' }
ShInstanceMigrationTest >> compile: aString withoutSourceIn: aClass [

	| method |
	classFactory silentlyCompile: aString in: aClass.
	method := aClass >> aString substrings first asSymbol.
	method
		clearSourcePointer;
		removeProperty: #source.
	self deny: method hasSourceCode
]

{ #category : 'tests - blocks' }
ShInstanceMigrationTest >> testBlockOfAFormerSuperclassSignalsAnError [
	"The field that it reads is the one of another slot in the new superclass"

	| other instance block |
	self buildHierarchy.
	other := classFactory make: [ :builder | builder slots: #( x ) ].
	classFactory silentlyCompile: 'blockReadingA ^ [ a ]' in: root.
	instance := subclassA new.
	block := instance perform: #blockReadingA.

	self redefine: subclassA with: [ :builder | builder superclass: other ].

	self
		should: [ block value ]
		raise: Error
		whoseDescriptionIncludes: 'Receiver is invalid'
		description: 'the block must not read the slot x'
]

{ #category : 'tests - blocks' }
ShInstanceMigrationTest >> testBlockOfAMethodReplacedSinceItsCreationSignalsAnError [
	"The new class does not have the method of the block, whose code would read the field of another slot. Two methods without source are not known to be the same"

	| blocks |
	self buildHierarchy.
	classFactory silentlyCompile: 'blockReadingC ^ [ c ]' in: subclassA.
	self compile: 'blockWithoutSource ^ [ c ]' withoutSourceIn: subclassA.
	blocks := #( blockReadingC blockWithoutSource ) collect: [ :selector | subclassA new perform: selector ].
	classFactory silentlyCompile: 'blockReadingC ^ [ c + 1 ]' in: subclassA.
	self compile: 'blockWithoutSource ^ [ self yourself ]' withoutSourceIn: subclassA.

	self redefine: root slots: #( z a b ).

	blocks do: [ :block |
		self
			should: [ block value ]
			raise: Error
			whoseDescriptionIncludes: 'Receiver is invalid'
			description: 'the old code of a block must not read a field that moved' ]
]

{ #category : 'tests - blocks' }
ShInstanceMigrationTest >> testBlockOfASuperclassThatReadsASpecialSlotKeepsItsCode [
	"Only the subclass is rebuilt: the slots of its superclass do not move, whatever their kind"

	| instance block compiledBlock |
	self buildHierarchyWithRootSlots: { (#a => WeakSlot) } subclassASlots: #( c ).
	classFactory silentlyCompile: 'blockReadingA ^ [ a ]' in: root.
	instance := subclassA new.
	(root slotNamed: #a) write: self to: instance.
	block := instance perform: #blockReadingA.
	compiledBlock := block compiledBlock.

	self redefine: subclassA slots: #( c d ).

	self assert: block receiver identicalTo: instance.
	self assert: block compiledBlock identicalTo: compiledBlock.
	self assert: block value identicalTo: self
]

{ #category : 'tests - blocks' }
ShInstanceMigrationTest >> testBlockThatAccessesNoMovedSlotKeepsItsCode [
	"The become forwards the receiver of the block, and the virtual machine loops when a block reads a slot of a forwarded receiver: the block gets the new instance"

	| instance blockReadingA compiledBlock |
	self buildHierarchy.
	classFactory silentlyCompile: 'blockReadingA ^ [ a ]' in: root.
	instance := subclassA new.
	instance instVarNamed: #a put: 1.
	blockReadingA := instance perform: #blockReadingA.
	compiledBlock := blockReadingA compiledBlock.

	self redefine: root slots: #( a b z ).

	self assert: blockReadingA receiver identicalTo: instance.
	self assert: blockReadingA compiledBlock identicalTo: compiledBlock.
	self assert: blockReadingA value equals: 1
]

{ #category : 'tests - blocks' }
ShInstanceMigrationTest >> testBlocksAccessTheSlotsWhereTheyMove [

	| instance blockWriting blockAdding nestedBlock |
	self buildHierarchy.
	classFactory silentlyCompile: 'blockWriting ^ [ :value | c := value ]' in: subclassA.
	classFactory silentlyCompile: 'blockAdding: x | y | y := 10. ^ [ :z | c + x + y + z ]' in: subclassA.
	classFactory silentlyCompile: 'nestedBlocks ^ [ [ c ] ]' in: subclassA.
	instance := subclassA new.
	blockWriting := instance perform: #blockWriting.
	blockAdding := instance perform: #blockAdding: with: 100.
	nestedBlock := (instance perform: #nestedBlocks) value.

	self redefine: root slots: #( z a b ).
	blockWriting value: 1000.

	self assert: (#( z a b c ) collect: [ :name | instance instVarNamed: name ]) equals: #( nil nil nil 1000 ).
	self assert: (blockAdding value: 1) equals: 1111.
	self assert: nestedBlock value equals: 1000
]

{ #category : 'tests - blocks' }
ShInstanceMigrationTest >> testBlocksOfAClassAccessItsClassSideSlots [

	| blockReadingCounter |
	self buildHierarchy.
	self redefine: root with: [ :builder | builder classSlots: #( counter ) ].
	root instVarNamed: #counter put: 3.
	classFactory silentlyCompile: 'blockReadingCounter ^ [ counter ]' in: root class.
	blockReadingCounter := root perform: #blockReadingCounter.

	self redefine: root with: [ :builder | builder classSlots: #( first counter ) ].
	self assert: blockReadingCounter value equals: 3.

	self redefine: root slots: #( a b z ).
	self assert: blockReadingCounter receiver identicalTo: root.
	self assert: blockReadingCounter value equals: 3
]

{ #category : 'tests - blocks' }
ShInstanceMigrationTest >> testBlocksOfAProxyDependOnItsRealClass [
	"A proxy answers the class of the object that it stands for"

	| proxyClass target proxy block |
	self buildHierarchy.
	proxyClass := classFactory make: [ :builder | builder slots: #( target ) ].
	#( 'target: anObject target := anObject' 'class ^ target class' 'block ^ [ target ]' ) do: [ :source | classFactory silentlyCompile: source in: proxyClass ].
	target := subclassA new.
	proxy := proxyClass new.
	proxy perform: #target: with: target.
	block := proxy perform: #block.

	self redefine: root slots: #( z a b ).
	self assert: block receiver identicalTo: proxy.
	self assert: block value identicalTo: target.

	self redefine: proxyClass slots: #( z target ).
	self assert: block receiver identicalTo: proxy.
	self assert: block value identicalTo: target
]

{ #category : 'tests' }
ShInstanceMigrationTest >> testChangingAVariableLayoutToAFixedOneKeepsTheIndexedFields [
	"The modification is refused before the code of the slots runs"

	| instance ranCode |
	root := classFactory make: [ :builder |
		        builder
			        layoutClass: VariableLayout;
			        slots: { (#a => ShActionSlot) } ].
	instance := root new: 3.
	ranCode := false.
	(root slotNamed: #a) whenReadDo: [ :object | ranCode := true ].

	self
		should: [
			self redefine: root with: [ :builder |
				builder
					layoutClass: FixedLayout;
					slots: #( a ) ] ]
		raise: ShLostIndexedFieldsError
		whoseDescriptionIncludes: 'of 1 of its instances'
		description: 'the caller must accept the loss of the indexed fields'.

	self deny: ranCode.
	self assert: instance basicSize equals: 3.
	self assert: root isVariable.
	self assertHierarchyIsConsistent
]

{ #category : 'tests' }
ShInstanceMigrationTest >> testChangingAVariableLayoutToAFixedOneWithoutIndexedFieldsIsAccepted [

	| instance |
	root := classFactory make: [ :builder |
		        builder
			        layoutClass: VariableLayout;
			        slots: #( a ) ].
	instance := root new: 0.
	instance instVarNamed: #a put: 1.

	self redefine: root with: [ :builder | builder layoutClass: FixedLayout ].

	self deny: instance class isVariable.
	self assert: (instance instVarNamed: #a) equals: 1.
	self assertHierarchyIsConsistent
]

{ #category : 'tests' }
ShInstanceMigrationTest >> testDeadInstancesDoNotRefuseANewLayout [
	"Nobody refers to the instance, but it is still in memory"

	root := classFactory make: [ :builder | builder layoutClass: VariableLayout ].
	(root new: 2) basicAt: 1 put: 3.
	self assert: root allInstances size equals: 1.

	self redefine: root with: [ :builder | builder layoutClass: FixedLayout ].

	self deny: root isVariable.
	self assertHierarchyIsConsistent
]

{ #category : 'tests' }
ShInstanceMigrationTest >> testIndexedFieldsThatDoNotFitAreLostWhenTheCallerAcceptsIt [

	| words objects |
	root := classFactory make: [ :builder | builder layoutClass: WordLayout ].
	words := root new: 3.
	words
		basicAt: 1 put: 255;
		basicAt: 2 put: 256.

	[ self redefine: root with: [ :builder | builder layoutClass: ByteLayout ] ] on: ShLostIndexedFieldsError do: [ :error | error resume ].

	self assert: root isBytes.
	self assert: ((1 to: 3) collect: [ :index | words basicAt: index ]) equals: #( 255 0 0 ).

	root := classFactory make: [ :builder | builder layoutClass: VariableLayout ].
	objects := root new: 2.
	objects basicAt: 1 put: Object new.
	[ self redefine: root with: [ :builder | builder layoutClass: FixedLayout ] ] on: ShLostIndexedFieldsError do: [ :error | error resume ].

	self assert: objects class identicalTo: root.
	self assert: objects basicSize equals: 0.
	self assertHierarchyIsConsistent
]

{ #category : 'tests' }
ShInstanceMigrationTest >> testIndexedFieldsThatFitInTheNewLayoutAreKept [
	"nil is the default value of a field of a variable class: a layout of bits holds 0 instead"

	| instance |
	root := classFactory make: [ :builder | builder layoutClass: VariableLayout ].
	instance := root new: 3.
	instance
		basicAt: 1 put: 255;
		basicAt: 2 put: 0.

	{
		DoubleWordLayout.
		ByteLayout.
		VariableLayout.
		WeakLayout } do: [ :layoutClass |
			self redefine: root with: [ :builder | builder layoutClass: layoutClass ].
			self assert: root classLayout class identicalTo: layoutClass.
			self assert: ((1 to: 3) collect: [ :index | instance basicAt: index ]) equals: #( 255 0 0 ) ].
	self assertHierarchyIsConsistent
]

{ #category : 'tests' }
ShInstanceMigrationTest >> testInstallerCreatesNoInstanceOfTheClassesItUsesDuringTheReplacement [
	"It can modify a class that it uses, such as WriteStream: an instance created once the instances are collected would keep its fields. The many classes make it scan all the objects"

	| installer modification instance blockReadingC |
	self buildHierarchy.
	self createInstancesOfEachClass.
	10 timesRepeat: [ (classFactory make: [ :builder | builder superclass: subclassA ]) new ].
	classFactory silentlyCompile: 'blockReadingC ^ [ c ]' in: subclassA.
	instance := subclassA new.
	blockReadingC := instance perform: #blockReadingC.
	installer := ShiftClassInstaller new.
	installer fillFor: root.
	installer builder
		slots: #( z a b );
		prepareToBuild.
	modification := ShCreationRecordingModification installer: installer.

	modification apply.

	self assertEmpty: modification createdInstances.
	self assert: blockReadingC receiver identicalTo: instance.
	self assert: (root hasSlotNamed: #z)
]

{ #category : 'tests' }
ShInstanceMigrationTest >> testInstancesThatAnswerAnotherClassKeepTheirValues [
	"A proxy answers the class of the object that it stands for. With many classes to migrate, the installer finds the instances in another way"

	| instance |
	self buildHierarchy.
	#( 'class ^ b class' 'a: anObject b: anotherObject a := anObject. b := anotherObject' 'values ^ { a . b }' ) do: [ :source | classFactory silentlyCompile: source in: root ].
	instance := subclassA new.
	instance perform: #a:b: with: 1 with: 2.

	self redefine: root slots: #( z a b ).
	self assert: (instance perform: #values) equals: #( 1 2 ).

	10 timesRepeat: [ classFactory make: [ :builder | builder superclass: subclassA ] ].
	self redefine: root slots: #( a z b ).
	self assert: (instance perform: #values) equals: #( 1 2 )
]

{ #category : 'tests' }
ShInstanceMigrationTest >> testInstancesThatAnswerOtherIndexedFieldsKeepTheirValues [
	"A proxy answers the indexed fields of the object that it stands for"

	| instance fields |
	self buildHierarchy.
	self redefine: root with: [ :builder | builder layoutClass: VariableLayout ].
	instance := root new: 2.
	fields := Array with: 1 with: 1000.
	fields withIndexDo: [ :value :index | instance basicAt: index put: value ].
	#( 'basicSize ^ 0' 'basicAt: anIndex ^ nil' 'basicAt: anIndex put: anObject ^ anObject' ) do: [ :source | classFactory silentlyCompile: source in: root ].

	self redefine: root slots: #( z a b ).
	{
		FixedLayout.
		ByteLayout } do: [ :layoutClass |
			self
				should: [
					self redefine: root with: [ :builder |
						builder
							layoutClass: layoutClass;
							slots: #(  ) ] ]
				raise: ShLostIndexedFieldsError ].

	self assert: (thisContext objectSize: instance) equals: 2.
	self assert: ((1 to: 2) collect: [ :index | thisContext object: instance basicAt: index ]) equals: fields
]

{ #category : 'tests' }
ShInstanceMigrationTest >> testLayoutThatCannotHoldTheIndexedFieldsIsRefused [
	"The first field fits, the second does not"

	| class instance |
	class := classFactory make: [ :builder | builder layoutClass: VariableLayout ].
	instance := class new: 2.
	instance
		basicAt: 1 put: 1;
		basicAt: 2 put: 1000.

	self should: [ self redefine: class with: [ :builder | builder layoutClass: ByteLayout ] ] raise: ShLostIndexedFieldsError.

	self assert: class classLayout class equals: VariableLayout.
	self assert: ((1 to: 2) collect: [ :index | instance basicAt: index ]) equals: #( 1 1000 )
]

{ #category : 'tests' }
ShInstanceMigrationTest >> testModificationThatKeepsTheShapeOfTheInstancesMigratesNone [
	"The installer reads a virtual slot, such as a ComputedSlot, each time it migrates an instance"

	| migratedInstances |
	migratedInstances := OrderedCollection new.
	self buildHierarchyWithRootSlots: { (#computed => ComputedSlot with: [ :instance | migratedInstances add: instance ]) } subclassASlots: #( c ).
	self createInstancesOfEachClass.

	self redefine: root with: [ :builder | builder classSlots: #( counter ) ].
	self redefine: root with: [ :builder | builder sharedVariables: #( Shared ) ].
	self assertEmpty: migratedInstances.

	self redefine: root with: [ :builder | builder slots: { #z asSlot } , builder slots ].
	self assert: migratedInstances size equals: 3
]

{ #category : 'tests' }
ShInstanceMigrationTest >> testReadOnlyInstancesThatBecomeWeakAreWritable [
	"The virtual machine has no read-only weak object nor ephemeron"

	{
		WeakLayout.
		EphemeronLayout } do: [ :layoutClass |
			| instance |
			root := classFactory make: [ :builder |
				        builder
					        layoutClass: VariableLayout;
					        slots: #( a b ) ].
			instance := root new.
			instance
				instVarNamed: #a put: self;
				beReadOnlyObject.

			self redefine: root with: [ :builder | builder layoutClass: layoutClass ].

			self assert: root classLayout class identicalTo: layoutClass.
			self assert: instance class identicalTo: root.
			self assert: (instance instVarNamed: #a) identicalTo: self.
			self deny: instance isReadOnlyObject.
			self assertHierarchyIsConsistent ]
]

{ #category : 'tests' }
ShInstanceMigrationTest >> testSlotThatDoesNotChangeRunsNoCode [
	"Its definition is the same, so it stores its value in the same way: the installer copies the field"

	| ranCode |
	self
		buildHierarchyWithRootSlots: {
			(#a => ShActionSlot).
			#b }
		subclassASlots: #( c ).
	self createInstancesOfEachClass.
	instances do: [ :instance | instance instVarNamed: #a put: 7 ].
	ranCode := false.
	(root slotNamed: #a)
		whenInitializingDo: [ :instance | ranCode := true ];
		whenReadDo: [ :instance | ranCode := true ];
		whenWrittenDo: [ :instance | ranCode := true ].

	self redefine: root with: [ :builder | builder slots: { #z asSlot } , builder slots ].

	self deny: ranCode.
	instances do: [ :instance | self assert: (instance instVarAt: 2) equals: 7 ]
]
