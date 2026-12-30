"
I am signalled when the new layout of a class cannot hold all the indexed fields of its instances: a variable class that becomes fixed, or a word class with values above 255 that becomes a byte one, for example. I am signalled once per class, before the class modification replaces anything (`ShInstanceMigration>>#checkIndexedFields`).

Resuming me accepts the loss: the fields that do not fit are dropped, or keep the default value of the new layout. Otherwise the modification stops, and nothing changed.

## Design Rationale

I am an `Error`, not a `Warning`: Monticello resumes the warnings of the class definitions that it loads, and would lose the fields in silence. It loads the other definitions, then reports the ones that had an error. To load the new layout, accept the loss by modifying the class before.
"
Class {
	#name : 'ShLostIndexedFieldsError',
	#superclass : 'Error',
	#category : 'Shift-ClassBuilder-Installer',
	#package : 'Shift-ClassBuilder',
	#tag : 'Installer'
}

{ #category : 'instance creation' }
ShLostIndexedFieldsError class >> signalFor: aClass instances: aNumber [
	"aNumber instances of aClass have indexed fields that its new layout cannot hold"

	^ self signal: ('The new layout of {1} cannot hold all the indexed fields of {2} of its instances. Resuming this error loses them' format: {
		   aClass name.
		   aNumber })
]

{ #category : 'testing' }
ShLostIndexedFieldsError >> isResumable [
	"Resuming me accepts the loss of the fields"

	^ true
]
