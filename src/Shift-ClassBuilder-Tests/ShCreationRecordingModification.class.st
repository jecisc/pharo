"
I am a class modification that records the instances of some classes that its commit creates between the collection of the instances to migrate and the become.

The class installer can modify the classes that it uses itself, such as `WriteStream`. An instance that it creates once the instances are collected is not replaced by the become: it gets the new class with the fields of the old one, and the next modification of the class fails on it, even when it is garbage. A test checks with me that the installer creates none, without modifying such a class.

## Variables

### Instance variables

- **instancesBefore** (`Array` of `Array`): the instances of each watched class before the collection.
- **createdInstances** (`OrderedCollection`): the instances of the watched classes that appeared since.
"
Class {
	#name : 'ShCreationRecordingModification',
	#superclass : 'ShClassModification',
	#instVars : [
		'instancesBefore',
		'createdInstances'
	],
	#category : 'Shift-ClassBuilder-Tests-Mock',
	#package : 'Shift-ClassBuilder-Tests',
	#tag : 'Mock'
}

{ #category : 'accessing' }
ShCreationRecordingModification >> createdInstances [

	^ createdInstances
]

{ #category : 'committing' }
ShCreationRecordingModification >> receiversOf: blocks [
	"The last step before the collection of the instances"

	| receivers |
	receivers := super receiversOf: blocks.
	instancesBefore := self watchedClasses collect: [ :class | class allInstances ].
	^ receivers
]

{ #category : 'committing' }
ShCreationRecordingModification >> replace: oldObjects by: newObjects [

	| instancesNow |
	instancesNow := self watchedClasses collect: [ :class | class allInstances ].
	super replace: oldObjects by: newObjects.
	createdInstances := OrderedCollection new.
	instancesNow with: instancesBefore do: [ :now :before |
		| known |
		known := before asIdentitySet.
		createdInstances addAll: (now reject: [ :instance | known includes: instance ]) ]
]

{ #category : 'private' }
ShCreationRecordingModification >> watchedClasses [

	^ {
		  WriteStream.
		  ReadStream.
		  OrderedCollection.
		  Association.
		  Dictionary.
		  IdentityDictionary.
		  Set.
		  IdentitySet.
		  Interval.
		  Message }
]
