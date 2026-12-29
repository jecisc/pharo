"
I announce that a method uses variables that are undeclared now: a class modification removed the slots or the class variables of these names, and compiled the method again. The method signals an error when it reads them.

The source of the method did not change: tools that keep the history of the code, such as Epicea, do not record me, and I affect no package (`#packagesAffected`), so that Monticello does not mark the package of the method as modified. No tool asks for me in particular yet: the ones that follow every `MethodAnnouncement` get me.

## Variables

### Instance variables

- **variableNames** (`Collection` of `Symbol`): the names of the variables that the method uses and that are undeclared now.
"
Class {
	#name : 'MethodVariablesUndeclared',
	#superclass : 'MethodAnnouncement',
	#instVars : [
		'variableNames'
	],
	#category : 'System-Announcements-System-Methods',
	#package : 'System-Announcements',
	#tag : 'System-Methods'
}

{ #category : 'instance creation' }
MethodVariablesUndeclared class >> method: aCompiledMethod variableNames: aCollection [

	^ self new
		  method: aCompiledMethod;
		  variableNames: aCollection;
		  yourself
]

{ #category : 'accessing' }
MethodVariablesUndeclared >> packagesAffected [
	"The source of the method did not change: no package has changes to save"

	^ #(  )
]

{ #category : 'accessing' }
MethodVariablesUndeclared >> variableNames [

	^ variableNames
]

{ #category : 'accessing' }
MethodVariablesUndeclared >> variableNames: aCollection [

	variableNames := aCollection
]
