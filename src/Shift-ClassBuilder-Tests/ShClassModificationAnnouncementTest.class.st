"
I check what a modification of a hierarchy announces: each class and metaclass that it changes, once, a superclass before its subclasses, then the methods that use a variable it removes.
"
Class {
	#name : 'ShClassModificationAnnouncementTest',
	#superclass : 'ShClassModificationTest',
	#category : 'Shift-ClassBuilder-Tests-Installer',
	#package : 'Shift-ClassBuilder-Tests',
	#tag : 'Installer'
}

{ #category : 'helpers' }
ShClassModificationAnnouncementTest >> announcementsOfUndeclaredVariablesWhile: aBlock [

	| announcements |
	announcements := OrderedCollection new.
	self class codeChangeAnnouncer when: MethodVariablesUndeclared do: [ :announcement | announcements add: announcement ] for: self.
	aBlock value.
	^ announcements
]

{ #category : 'helpers' }
ShClassModificationAnnouncementTest >> namesOfTheClassesAnnouncedWhile: aBlock [
	"Answer, in order, the name of each class or metaclass whose modification is announced"

	| names |
	names := OrderedCollection new.
	self class codeChangeAnnouncer when: ClassModificationApplied do: [ :announcement | names add: announcement classAffected name ] for: self.
	aBlock value.
	^ names
]

{ #category : 'tests' }
ShClassModificationAnnouncementTest >> testAddingAClassSideSlotAnnouncesEachMetaclassOnce [
	"The metaclasses of the subclasses inherit the new slot"

	| names |
	self buildHierarchy.

	names := self namesOfTheClassesAnnouncedWhile: [ self redefine: root with: [ :builder | builder classSlots: #( counter ) ] ].

	self assert: names size equals: 3.
	self assertCollection: names hasSameElements: (self hierarchyClasses collect: [ :class | class class name ])
]

{ #category : 'tests' }
ShClassModificationAnnouncementTest >> testAddingAClassVariableAnnouncesTheSubclasses [
	"Their methods see the new class variable: they are rebuilt"

	| names |
	self buildHierarchy.

	names := self namesOfTheClassesAnnouncedWhile: [ self redefine: root with: [ :builder | builder sharedVariables: #( Shared ) ] ].

	self assert: names first equals: root name.
	self assertCollection: names hasSameElements: (self hierarchyClasses collect: [ :class | class name ])
]

{ #category : 'tests' }
ShClassModificationAnnouncementTest >> testMethodThatKeepsItsUndeclaredVariableIsNotAnnounced [
	"It uses a slot that moves: it is compiled again, with the same undeclared variable"

	self buildHierarchy.
	root compiler
		source: 'useUndeclared ^ { a . ShUndeclaredOfTheAnnouncementTest }';
		permitUndeclared: true;
		install.

	self assertEmpty: (self announcementsOfUndeclaredVariablesWhile: [ self redefine: root slots: #( b a ) ])
]

{ #category : 'tests' }
ShClassModificationAnnouncementTest >> testRemovingASlotAnnouncesTheMethodsThatUseIt [
	"Their source does not change: Monticello must not mark their package as modified"

	| announcements |
	self buildHierarchy.
	classFactory silentlyCompile: 'useB ^ b' in: root.
	classFactory silentlyCompile: 'useA ^ a' in: root.
	classFactory silentlyCompile: 'useBAndC ^ { b . c }' in: subclassA.

	announcements := self announcementsOfUndeclaredVariablesWhile: [ self redefine: root slots: #( a ) ].

	self assert: announcements size equals: 2.
	self assertCollection: (announcements collect: [ :announcement | announcement method ]) hasSameElements: {
		(root >> #useB).
		(subclassA >> #useBAndC) }.
	announcements do: [ :announcement |
		self assert: announcement variableNames equals: #( b ).
		self assertEmpty: announcement packagesAffected ]
]
