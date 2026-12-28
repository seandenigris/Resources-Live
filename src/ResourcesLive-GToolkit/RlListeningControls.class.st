"
I present one recording in a listening activity. Each control stays addressed to that recording even if another inspector changes what is playing. Inspect me to keep the player open beside your work.
"
Class {
	#name : 'RlListeningControls',
	#superclass : 'Object',
	#instVars : [
		'recording',
		'listening'
	],
	#category : 'ResourcesLive-GToolkit-Media Playing',
	#package : 'ResourcesLive-GToolkit',
	#tag : 'Media Playing'
}

{ #category : 'actions' }
RlListeningControls class >> from: aButton do: aBlock [
	"Never wait for the media bridge on the UI thread."
	aButton disable.
	[ [ aBlock value ]
		on: Error
		do: [ :error |
			| message |
			message := error messageText.
			aButton enqueueTask: (BlTaskAction new action: [ aButton inform: message ]) ].
	aButton enqueueTask: (BlTaskAction new action: [ aButton enable ]) ]
		forkAt: Processor userBackgroundPriority
]

{ #category : 'instance creation' }
RlListeningControls class >> on: aRecording in: aListening [
	^ self new initializeOn: aRecording in: aListening
]

{ #category : 'private' }
RlListeningControls >> actionFor: aName playing: playing at: time returningTo: mark [
	mark ifNotNil: [
		playing ifTrue: [ ^ 'Pause replay' ].
		^ 'Resume at ', (self timeLabel: mark) ].
	playing ifTrue: [ ^ 'Pause', aName ].
	^ (time ifNil: [ 'Play' ] ifNotNil: [ 'Resume' ]), aName
]

{ #category : 'private' }
RlListeningControls >> button: aLabel id: anId do: anAction [
	^ BrButton new
		id: anId;
		aptitude: BrGlamorousButtonWithLabelAptitude;
		label: aLabel;
		margin: (BlInsets all: 4);
		action: anAction;
		yourself
]

{ #category : 'printing' }
RlListeningControls >> gtDisplayOn: aStream [
	aStream nextPutAll: 'Listening'.
	recording file ifNotNil: [ :file | aStream nextPutAll: ' to '; nextPutAll: file basename ]
]

{ #category : 'initialization' }
RlListeningControls >> initializeOn: aRecording in: aListening [
	recording := aRecording.
	listening := aListening
]

{ #category : 'private' }
RlListeningControls >> playButtonNamed: aName compact: compact [
	| button |
	button := BrButton new
		id: #rlPlay;
		aptitude: (compact
			ifTrue: [ BrGlamorousButtonWithIconAptitude ]
			ifFalse: [ BrGlamorousButtonWithIconAndLabelAptitude new
				bold;
				fontSize: 15;
				foreground: (Color fromHexString: '087B78') ]);
		icon: BrGlamorousVectorIcons play;
		label: 'Play', aName;
		action: [ :b | self class from: b do: [ listening play: recording ] ];
		yourself.
	compact ifFalse: [
		button beLargeSize; hExact: 148; margin: (BlInsets all: 4) ].
	^ button
]

{ #category : 'views' }
RlListeningControls >> playerElement [
	| transport |
	transport := self transportButtons.
	^ BrVerticalPane new
		hMatchParent;
		vFitContent;
		padding: (BlInsets all: 12);
		addChild: (self stripNamed: '' withTransport: transport);
		addChild: transport;
		yourself
]

{ #category : 'views' }
RlListeningControls >> playerGtViewFor: aView [
	<gtView>
	^ aView explicit
		title: 'Player';
		priority: 1;
		stencil: [ self playerElement ]
]

{ #category : 'views' }
RlListeningControls >> stripNamed: aName [
	^ self stripNamed: aName withTransport: nil
]

{ #category : 'private' }
RlListeningControls >> stripNamed: aName withTransport: transport [
	| row play again clock |
	play := self playButtonNamed: aName compact: false.
	again := self button: 'Again 5 s' id: #rlAgain do: [ :b |
		self class from: b do: [ listening again: recording ] ].
	again vExact: 30; disable.
	clock := BrLabel new
		id: #rlTime;
		aptitude: (BrGlamorousLabelAptitude new fontSize: 14);
		margin: (BlInsets top: 9 right: 3 bottom: 3 left: 5);
		text: '0:00'.
	row := BrHorizontalPane new
		layout: BlFlowLayout horizontal;
		hMatchParent;
		vFitContent;
		addChildren: { play. again };
		yourself.
	transport ifNil: [
		row addChild: ((self button: 'Player' id: #rlReveal do: [ :b |
			b phlow spawnObject: self viewName: 'Player' ]) vExact: 30; yourself) ].
	row addChild: clock.
	self watch: row do: [ :playing :time :mark |
		| elapsed |
		self update: play playing: playing label: (self actionFor: aName playing: playing at: time returningTo: mark).
		transport ifNotNil: [
			transport children do: [ :b | b enabled: (playing or: [ time notNil ]) ] ].
		again enabled: (mark notNil or: [ time notNil and: [ time > 0 seconds ] ]).
		elapsed := self timeLabel: (time ifNil: [ 0 seconds ]).
		clock text asString = elapsed ifFalse: [ clock text: elapsed ] ].
	^ row
]

{ #category : 'private' }
RlListeningControls >> timeLabel: aDuration [
	| seconds |
	seconds := aDuration asSeconds.
	^ (seconds // 60) asString, ':', (seconds \\ 60 printStringBase: 10 length: 2 padded: true)
]

{ #category : 'views' }
RlListeningControls >> toolbarButtonNamed: aName [
	| button |
	button := self playButtonNamed: aName compact: true.
	self watch: button do: [ :playing :time :mark |
		self update: button playing: playing label: (self actionFor: aName playing: playing at: time returningTo: mark) ].
	^ button
]

{ #category : 'private' }
RlListeningControls >> transportButtons [
	| more |
	more := BrHorizontalPane new layout: BlFlowLayout horizontal; hMatchParent; vFitContent.
	more
		addChild: (self button: 'Back 5 s' id: #rlBack do: [ :b |
			self class from: b do: [ listening seek: recording by: -5 seconds ] ]);
		addChild: (self button: 'Forward 5 s' id: #rlForward do: [ :b |
			self class from: b do: [ listening seek: recording by: 5 seconds ] ]);
		addChild: (self button: 'Stop' id: #rlStop do: [ :b |
			self class from: b do: [ listening close: recording ] ]).
	more children do: [ :button | button disable ].
	^ more
]

{ #category : 'private' }
RlListeningControls >> update: aButton playing: playing label: anAction [
	aButton label asString = anAction ifTrue: [ ^ self ].
	aButton
		label: anAction;
		action: [ :b | self class from: b do: [
			playing
				ifTrue: [ listening pause: recording ]
				ifFalse: [ listening play: recording ] ] ];
		icon: (playing ifTrue: [ BrGlamorousVectorIcons pause ] ifFalse: [ BrGlamorousVectorIcons play ])
]

{ #category : 'private' }
RlListeningControls >> watch: anElement do: aBlock [
	"Bloc suspends this task off scene. Never queue a second read behind a slow driver."
	| reading |
	reading := false.
	anElement enqueueTask: (BlRepeatedTaskAction new
		delay: 250 milliseconds;
		action: [ :task |
			reading ifFalse: [
				reading := true.
				[ [ listening read: recording do: [ :playing :time :mark |
					anElement enqueueTask: (BlTaskAction new action: [
						reading := false.
						aBlock value: playing value: time value: mark ]) ] ]
					on: Error do: [ :error |
						| message |
						message := error messageText.
						anElement enqueueTask: (BlTaskAction new action: [
							task stop.
							anElement inform: message, ' Refresh to try again.' ]) ] ]
					forkAt: Processor userBackgroundPriority ] ];
		yourself)
]
