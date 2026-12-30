"
I copy the instances of a class to its new version, in the commit of a class modification (`ShClassModification`). `ShClassChange` creates me when the shape of the instances changes.

A copy is a new instance of the new class. It gets the indexed fields of the old instance, and the values of its slots (`ShSlotMigration`). The become of the commit replaces each old instance by its copy.

## Design Rationale

Most of the time, the values of the slots are fields to copy: I create the copies when the commit asks for them, right before the become (`#newVersionOf:`). When the values go through the code of slots (`#runsSlotCode`), this code can do anything, so the copies are ready before the commit collects the instances:

1. `#prepareCopyOf:`, before the commit collects the instances. I create the copy, and the code of the slots gives it its values. I remember the fields that this code converts, as they were before it ran: when one changed since, the instance needs another copy.
2. `#newVersionOf:`, once the instances are collected. I answer the copy, or nil when the instance has none that is up to date, or when it would lose an indexed field without the agreement of the caller: the commit then tries again. The fields that no code converts are copied at this time, as the code of a slot, or another process, can write them after the first step.

A change of layout can lose indexed fields. Each attempt of the commit starts by asking the caller (`#checkIndexedFields`, `ShLostIndexedFieldsError`). The code of a slot, or another process, can create an instance or write a field after that: `#newVersionOf:` stops the attempt, and the next one asks.

## Variables

### Instance variables

- **oldClass** (`Class`): the class whose instances migrate.
- **newClass** (`Class`): its new version.
- **slotMigration** (`ShSlotMigration`): gives their values to the slots of a copy.
- **copies** (`IdentityDictionary`): when I run the code of slots, each old instance with an association: its copy, and the fields that this code converted.
- **acceptsLostIndexedFields** (`Boolean`): whether the caller accepted to lose the indexed fields that the new layout cannot hold.
"
Class {
	#name : 'ShInstanceMigration',
	#superclass : 'Object',
	#instVars : [
		'oldClass',
		'newClass',
		'copies',
		'slotMigration',
		'acceptsLostIndexedFields'
	],
	#category : 'Shift-ClassBuilder-Installer',
	#package : 'Shift-ClassBuilder',
	#tag : 'Installer'
}

{ #category : 'instance creation' }
ShInstanceMigration class >> from: anOldClass to: aNewClass [

	^ self new
		  oldClass: anOldClass;
		  newClass: aNewClass;
		  compareSlots;
		  yourself
]

{ #category : 'testing' }
ShInstanceMigration >> canLoseIndexedFields [
	"Answer false when the new layout holds any indexed field of the old one. Otherwise the values of the instances tell whether one is lost, see #losesIndexedFieldsOf:"

	^ oldClass isVariable and: [ newClass isVariable not or: [ newClass isBits ] ]
]

{ #category : 'committing' }
ShInstanceMigration >> checkIndexedFields [
	"At the start of each attempt of the commit. When instances have indexed fields that the new layout cannot hold, signal a ShLostIndexedFieldsError. Resuming it accepts their loss. An instance that nobody refers to loses nothing: before refusing, reclaim the ones that are still in memory"

	| count |
	(acceptsLostIndexedFields or: [ self canLoseIndexedFields not ]) ifTrue: [ ^ self ].
	count := [ oldClass allInstances count: [ :instance | self losesIndexedFieldsOf: instance ] ] repeatWithGCIf: [ :lost | lost > 0 ].
	count = 0 ifTrue: [ ^ self ].
	ShLostIndexedFieldsError signalFor: oldClass instances: count.
	acceptsLostIndexedFields := true
]

{ #category : 'initialization' }
ShInstanceMigration >> compareSlots [

	slotMigration := ShSlotMigration from: oldClass classLayout allSlots to: newClass classLayout allSlots
]

{ #category : 'private' }
ShInstanceMigration >> convert: anObject [
	"Answer a copy of anObject whose values went through the code of the slots, with the fields that this code converts, read before it"

	| copy fields |
	copy := self newCopyOf: anObject.
	self copyFieldsOf: anObject to: copy.
	fields := slotMigration convertedFieldsOf: anObject.
	slotMigration convertValuesOf: anObject to: copy.
	^ copy -> fields
]

{ #category : 'private' }
ShInstanceMigration >> copyFieldsOf: anObject to: aCopy [
	"The indexed fields, and the ones of the slots that do not change. Answer whether aCopy holds all the indexed fields"

	slotMigration copyFieldsOf: anObject to: aCopy.
	^ self copyIndexedFieldsOf: anObject to: aCopy
]

{ #category : 'private' }
ShInstanceMigration >> copyIndexedFieldsOf: anObject to: aCopy [
	"Answer whether aCopy holds all of them. The ones that it cannot hold keep their default value. A nil becomes 0 in a layout of bits: nothing is lost. The values can be proxies: I send them no message"

	| holdsAll |
	oldClass isVariable ifFalse: [ ^ true ].
	newClass isVariable ifFalse: [ ^ (self indexedFieldCountOf: anObject) = 0 ].
	holdsAll := true.
	1 to: (self indexedFieldCountOf: anObject) do: [ :index |
		| value |
		value := self object: anObject indexedFieldAt: index.
		(self object: aCopy indexedFieldAt: index put: value) ifNil: [ value ifNotNil: [ holdsAll := false ] ] ].
	^ holdsAll
]

{ #category : 'private' }
ShInstanceMigration >> emptyCopyOf: anObject [
	"A new instance of the new class with as many indexed fields as anObject"

	^ self keepsIndexedFields ifTrue: [ newClass basicNew: (self indexedFieldCountOf: anObject) ] ifFalse: [ newClass basicNew ]
]

{ #category : 'testing' }
ShInstanceMigration >> hasCopyOf: anObject [
	"Answer whether anObject has a copy with its current values. The other fields are copied right before the become"

	| copyAndFields |
	copyAndFields := copies at: anObject ifAbsent: [ ^ false ].
	^ slotMigration object: anObject hasConvertedFields: copyAndFields value
]

{ #category : 'private' }
ShInstanceMigration >> indexedFieldCountOf: anObject [
	"As Object>>#basicSize, without a message to anObject, which can be a proxy"

	<primitive: 62>
	^ self primitiveFailed
]

{ #category : 'initialization' }
ShInstanceMigration >> initialize [

	super initialize.
	copies := IdentityDictionary new.
	acceptsLostIndexedFields := false
]

{ #category : 'testing' }
ShInstanceMigration >> keepsIndexedFields [

	^ oldClass isVariable and: [ newClass isVariable ]
]

{ #category : 'testing' }
ShInstanceMigration >> losesIndexedFieldsOf: anObject [

	^ (self copyIndexedFieldsOf: anObject to: (self emptyCopyOf: anObject)) not
]

{ #category : 'committing' }
ShInstanceMigration >> movedFieldIndexes [
	"The fields of the old instances whose slot is not the same in the new class. Called before the become, while the old class is there"

	^ ShMethodRecompilationPolicy movedFieldIndexesFrom: oldClass to: newClass
]

{ #category : 'accessing' }
ShInstanceMigration >> newClass [

	^ newClass
]

{ #category : 'accessing' }
ShInstanceMigration >> newClass: aClass [

	newClass := aClass
]

{ #category : 'private' }
ShInstanceMigration >> newCopyOf: anObject [
	"A new instance of the new class for anObject, with its slots initialized but without the values of anObject"

	| copy |
	copy := self emptyCopyOf: anObject.
	slotMigration initializeSlotsOf: copy.
	^ copy
]

{ #category : 'committing' }
ShInstanceMigration >> newVersionOf: anObject [
	"Answer the copy of anObject that replaces it, with its values. When I run the code of slots, answer nil if this code created or changed anObject since its copy was prepared. Answer nil too when the copy cannot hold an indexed field, which the caller did not accept to lose. The other fields are copied here: this code can write them too. I create no object but the copy: see ShClassModification>>#replaceOldObjects"

	| copy |
	self runsSlotCode
		ifTrue: [
			(self hasCopyOf: anObject) ifFalse: [ ^ nil ].
			copy := (copies at: anObject) key ]
		ifFalse: [ copy := self newCopyOf: anObject ].
	^ ((self copyFieldsOf: anObject to: copy) or: [ acceptsLostIndexedFields ]) ifTrue: [ copy ]
]

{ #category : 'private' }
ShInstanceMigration >> object: anObject indexedFieldAt: anIndex [
	"As Object>>#basicAt:, without a message to anObject, which can be a proxy"

	<primitive: 60>
	^ self primitiveFailed
]

{ #category : 'private' }
ShInstanceMigration >> object: anObject indexedFieldAt: anIndex put: aValue [
	"As Object>>#basicAt:put:, without a message to anObject, which can be a proxy. Answer aValue, or nil when the layout of anObject cannot hold it: then I store nothing"

	<primitive: 61>
	^ nil
]

{ #category : 'accessing' }
ShInstanceMigration >> oldClass [

	^ oldClass
]

{ #category : 'accessing' }
ShInstanceMigration >> oldClass: aClass [

	oldClass := aClass
]

{ #category : 'committing' }
ShInstanceMigration >> prepareCopyOf: anObject [
	"When I run the code of slots, before the instances are collected for the become: this code can do anything, such as create instances. An instance that has its copy already gets another one only when a field that this code read changed since"

	(self hasCopyOf: anObject) ifFalse: [ copies at: anObject put: (self convert: anObject) ]
]

{ #category : 'testing' }
ShInstanceMigration >> runsSlotCode [
	"Answer whether the copies get values through the code of slots: a slot that is new or whose definition changed, or a virtual one"

	^ slotMigration runsSlotCode
]
