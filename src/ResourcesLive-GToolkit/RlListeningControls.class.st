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

{ #category : 'colors' }
RlListeningControls class >> listeningColor [
	^ Color fromHexString: '087B78'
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
RlListeningControls >> addScrubbersTo: strip clock: clock [
	| timeline speed preview rate update |
	preview := BrLabel new
		id: #rlPreview;
		aptitude: (BrGlamorousLabelAptitude new foreground: self class listeningColor);
		yourself.
	rate := BrLabel new
		id: #rlRate;
		hExact: 54;
		aptitude: (BrGlamorousLabelAptitude new bold; fontSize: 14; foreground: self class listeningColor);
		yourself.
	timeline := RlPlaybackScrubber new id: #rlTimeline; yourself.
	speed := RlPlaybackScrubber new id: #rlSpeed; yourself.
	update := [
		| hint pace |
		hint := self listeningHintFor: timeline speed: speed.
		pace := speed currentValue ifNil: [ '· · ·' ] ifNotNil: [ :v | self speedLabel: v ].
		preview text asString = hint ifFalse: [ preview text: hint ].
		rate text asString = pace ifFalse: [ rate text: pace ].
		clock mouseCursor: (timeline currentValue ifNil: [ BlDefaultCursor new ] ifNotNil: [ BlResizeColumnCursor new ]).
		rate mouseCursor: (speed currentValue ifNil: [ BlDefaultCursor new ] ifNotNil: [ BlResizeColumnCursor new ]) ].
	timeline
		from: 0 to: nil step: 50 fine: 50 live: false;
		preview: update change: [ :milliseconds | listening seek: recording to: milliseconds milliSeconds ];
		enableDraggingWith: clock.
	speed
		from: 50 to: 300 step: 5 fine: 0.2 live: true;
		preview: update change: [ :percent | listening setSpeed: percent / 100.0 for: recording ];
		enableDraggingWith: rate.
	update value.
	strip addChild: (self timelineRow: timeline preview: preview) at: 2.
	strip addChild: (self speedRow: speed rate: rate) at: 3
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
RlListeningControls >> layoutPlay: play clock: clock replays: replays transport: transport [
	| row |
	row := BrHorizontalPane new
		layout: BlFlowLayout horizontal;
		hMatchParent;
		vFitContent;
		addChild: play;
		yourself.
	transport ifNil: [
		row addChildren: { replays first. self playerButton. clock }.
		^ row ].
	row addChild: clock.
	replays, transport children do: [ :button | button hExact: 96 ].
	^ BrVerticalPane new
		hMatchParent;
		vFitContent;
		addChild: row;
		addChild: (BrHorizontalPane new
			layout: BlFlowLayout horizontal;
			hMatchParent;
			vFitContent;
			addChildren: replays);
		yourself
]

{ #category : 'private' }
RlListeningControls >> listeningHintFor: timeline speed: speed [
	| pace remaining |
	timeline previewValue ifNotNil: [ :target |
		^ 'Seek to ', (self timePreview: target) ].
	speed previewValue ifNotNil: [ :target |
		pace := self speedLabel: target.
		remaining := timeline remaining.
		remaining ifNil: [ ^ pace ].
		^ pace, '  ·  ', (self timeLabel: remaining milliSeconds / (target / 100)), ' left' ].
	timeline currentValue ifNil: [ ^ speed currentValue ifNil: [ '' ] ifNotNil: [ 'Drag the number for fine control' ] ].
	^ speed currentValue ifNil: [ 'Drag time' ] ifNotNil: [ 'Drag a number for fine control' ]
]

{ #category : 'private' }
RlListeningControls >> loadLengthFor: track label: aLabel [
	"One metadata read per expanded pane. No player or listening lock is needed."
	track enqueueTask: (BlTaskAction new action: [
		[ | duration |
		duration := [ recording duration ] on: Error do: [ :error | nil ].
		track enqueueTask: (BlTaskAction new action: [
			((duration isKindOf: Duration) and: [ duration asMilliSeconds > 0 ])
				ifTrue: [
					track maximum: duration asMilliSeconds.
					aLabel text: (self timeLabel: duration) ]
				ifFalse: [ aLabel text: 'Length unavailable' ] ]) ]
			forkAt: Processor userBackgroundPriority ])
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
				foreground: self class listeningColor ]);
		icon: BrGlamorousVectorIcons play;
		label: 'Play', aName;
		action: [ :b | self class from: b do: [ listening play: recording ] ];
		yourself.
	compact ifFalse: [
		button beLargeSize; hExact: 148; margin: (BlInsets all: 3) ].
	^ button
]

{ #category : 'private' }
RlListeningControls >> playerButton [
	| menu |
	menu := BrMenuExplicit new.
	menu stencil: [ self playerPopoverFor: menu ].
	^ BrButton new
		id: #rlReveal;
		aptitude: BrGlamorousButtonWithLabelAptitude;
		label: 'Player';
		margin: (BlInsets all: 3);
		vExact: 30;
		addAptitude: (BrGlamorousWithExplicitDropdownAptitude new handleSubmenu: menu);
		yourself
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

{ #category : 'private' }
RlListeningControls >> playerPopoverFor: aMenu [
	| pane |
	pane := BrFrame new
		id: #rlPopover;
		hExact: 342;
		vFitContent;
		background: BrGlamorousColors defaultButtonBackgroundColor;
		addChild: self playerElement;
		addChild: (BrButton new
			id: #rlInspect;
			aptitude: BrGlamorousButtonWithIconAptitude;
			label: 'Inspect player';
			icon: BrGlamorousVectorIcons inspect;
			margin: (BlInsets top: 18 right: 16);
			constraintsDo: [ :c | c frame horizontal alignRight. c frame vertical alignTop ];
			action: [ :b | b phlow spawnObject: self viewName: 'Player' ]);
		addAptitude: (BrGlamorousPopoverPinnableAptitude new
			menuModel: aMenu;
			withAllPinActions);
		addAptitude: BrPopoverCommonAptitude new;
		yourself.
	pane phlow entity: self.
	^ pane
]

{ #category : 'private' }
RlListeningControls >> replayButtonFor: aDuration id: anId [
	^ (self
		button: 'Again ', aDuration asSeconds asString, ' s'
		id: anId
		do: [ :button |
			self class from: button do: [ listening again: recording for: aDuration ] ])
		vExact: 30;
		disable;
		yourself
]

{ #category : 'private' }
RlListeningControls >> replayButtonsExpanded: expanded [
	| again |
	again := self replayButtonFor: listening replayDuration id: #rlAgain.
	expanded ifFalse: [ ^ { again } ].
	^ { self replayButtonFor: 2 seconds id: #rlShort.
		again.
		self replayButtonFor: 10 seconds id: #rlLong }
]

{ #category : 'views' }
RlListeningControls >> speedControl [
	"Set the pace before hearing the first word. Use the same scale as Player."
	| rate track row refresh |
	rate := BrLabel new
		aptitude: (BrGlamorousLabelAptitude new bold; foreground: self class listeningColor);
		mouseCursor: BlResizeColumnCursor new;
		hExact: 54.
	track := RlPlaybackScrubber new
		id: #rlSpeed;
		from: 50 to: 300 step: 5 fine: 0.2 live: true;
		preview: [ rate text: (self speedLabel: track currentValue) ]
			change: [ :percent | listening setSpeed: percent / 100.0 for: recording ];
		enableDraggingWith: rate;
		yourself.
	row := self speedRow: track rate: rate.
	refresh := [
		| percent |
		percent := (recording listeningSpeedSetting value * 100) rounded.
		track display: percent reference: 100.
		(row childWithId: #rlResetSpeed) enabled: percent ~= 100 ].
	refresh value.
	row enqueueTask: (BlRepeatedTaskAction new delay: 250 milliseconds; action: refresh).
	^ row
]

{ #category : 'private' }
RlListeningControls >> speedLabel: percent [
	^ (percent / 100.0 printShowingDecimalPlaces: 2), '×'
]

{ #category : 'private' }
RlListeningControls >> speedRow: track rate: rate [
	| reset |
	track margin: (BlInsets left: 8 right: 12).
	reset := self button: '1×' id: #rlResetSpeed do: [ :b | track choose: 100 ].
	reset hExact: 40; disable.
	^ BrHorizontalPane new
		hMatchParent;
		vExact: 38;
		alignCenterLeft;
		margin: (BlInsets left: 10 right: 2);
		addChildren: {
			BrLabel new aptitude: BrGlamorousLabelAptitude; text: 'Speed'; margin: (BlInsets right: 8).
			rate. track. reset };
		yourself
]

{ #category : 'views' }
RlListeningControls >> stripNamed: aName [
	^ self stripNamed: aName withTransport: nil
]

{ #category : 'private' }
RlListeningControls >> stripNamed: aName withTransport: transport [
	| strip play clock replays |
	play := self playButtonNamed: aName compact: false.
	replays := self replayButtonsExpanded: transport notNil.
	clock := BrLabel new
		id: #rlTime;
		aptitude: (transport
			ifNil: [ BrGlamorousLabelAptitude new fontSize: 14 ]
			ifNotNil: [ BrGlamorousLabelAptitude new bold; fontSize: 14; foreground: self class listeningColor ]);
		margin: (BlInsets top: 9 right: 3 bottom: 3 left: 5);
		text: '0:00'.
	strip := self layoutPlay: play clock: clock replays: replays transport: transport.
	transport ifNotNil: [
		self addScrubbersTo: strip clock: clock ].
	self watch: strip includingSpeed: transport notNil do: [ :playing :time :mark :speed |
		| elapsed canReplay |
		self update: play playing: playing label: (self actionFor: aName playing: playing at: time returningTo: mark).
		transport ifNotNil: [
			self updateScrubbersIn: strip time: time mark: mark speed: speed.
			transport children do: [ :b | b enabled: (playing or: [ time notNil ]) ] ].
		canReplay := mark notNil or: [ time notNil and: [ time > 0 seconds ] ].
		replays do: [ :b | b enabled: canReplay ].
		elapsed := self timeLabel: (time ifNil: [ 0 seconds ]).
		(transport notNil and: [ mark notNil and: [ playing ] ]) ifTrue: [
			elapsed := elapsed, ' → ', (self timeLabel: mark) ].
		clock text asString = elapsed ifFalse: [ clock text: elapsed ] ].
	^ strip
]

{ #category : 'private' }
RlListeningControls >> timeLabel: aDuration [
	| seconds |
	seconds := aDuration asSeconds.
	^ (seconds // 60) asString, ':', (seconds \\ 60 printStringBase: 10 length: 2 padded: true)
]

{ #category : 'private' }
RlListeningControls >> timePreview: milliseconds [
	^ (self timeLabel: milliseconds milliSeconds), '.',
		(milliseconds \\ 1000 // 10 printStringBase: 10 length: 2 padded: true)
]

{ #category : 'private' }
RlListeningControls >> timelineRow: track preview: preview [
	| length |
	length := BrLabel new id: #rlLength; aptitude: BrGlamorousLabelAptitude; text: '…'.
	self loadLengthFor: track label: length.
	^ BrVerticalPane new
		hMatchParent;
		vFitContent;
		margin: (BlInsets top: 1 right: 10 bottom: 3 left: 10);
		addChild: track;
		addChild: (BrHorizontalPane new
			hMatchParent;
			vExact: 20;
			addChildren: { preview. BrFrame new hMatchParent; vExact: 1. length });
		yourself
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
RlListeningControls >> updateScrubbersIn: strip time: time mark: mark speed: speed [
	(strip childWithId: #rlTimeline)
		display: (time ifNotNil: [ time asMilliSeconds ])
		reference: (mark ifNotNil: [ mark asMilliSeconds ]).
	(strip childWithId: #rlSpeed)
		display: (speed ifNotNil: [ (speed * 100) rounded ])
		reference: 100.
	(strip childWithId: #rlResetSpeed) enabled: (speed notNil and: [ speed ~= 1 ])
]

{ #category : 'private' }
RlListeningControls >> watch: anElement do: aBlock [
	self watch: anElement includingSpeed: false do: aBlock
]

{ #category : 'private' }
RlListeningControls >> watch: anElement includingSpeed: expanded do: aBlock [
	"Read speed only for the full player. Allow just one outstanding read per pane."
	| reading readSpeed |
	reading := false.
	readSpeed := expanded.
	anElement enqueueTask: (BlRepeatedTaskAction new
		delay: 250 milliseconds;
		action: [ :task |
			reading ifFalse: [
				reading := true.
				[ [ listening read: recording do: [ :playing :time :mark |
					| rate |
					(readSpeed and: [ time notNil ]) ifTrue: [
						rate := [ listening player speed ] on: Error do: [ :error |
							readSpeed := false.
							nil ] ].
					anElement enqueueTask: (BlTaskAction new action: [
						reading := false.
						aBlock cull: playing cull: time cull: mark cull: rate ]) ] ]
					on: Error do: [ :error |
						| message |
						message := error messageText.
						anElement enqueueTask: (BlTaskAction new action: [
							task stop.
							anElement inform: message, ' Refresh to try again.' ]) ] ]
					forkAt: Processor userBackgroundPriority ] ];
		yourself)
]
