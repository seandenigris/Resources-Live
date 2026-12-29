"
I show where you are and where a gesture would take you. My scale is in the caller's units (milliseconds or percent). The track covers the full range. Dragging the displayed number moves by a small amount from the value at mouse down. I keep only display and gesture state. The player remains authoritative.
"
Class {
	#name : 'RlPlaybackScrubber',
	#superclass : 'BrFrame',
	#instVars : [
		'minimum',
		'maximum',
		'step',
		'perPixel',
		'live',
		'current',
		'origin',
		'firstX',
		'candidate',
		'onPreview',
		'onChange',
		'fill',
		'thumb',
		'reference',
		'ghost',
		'pending',
		'sending',
		'outbox'
	],
	#category : 'ResourcesLive-GToolkit-Media Playing',
	#package : 'ResourcesLive-GToolkit',
	#tag : 'Media Playing'
}

{ #category : 'examples' }
RlPlaybackScrubber class >> exampleSeekPreview [
	<gtExample>
	| timeline |
	timeline := self new
		from: 0 to: 688918 step: 50 fine: 50 live: false;
		preview: [ ] change: [ :time | self error: 'Preview must not seek' ];
		display: 178400 reference: 188400;
		preview: 344450;
		yourself.
	timeline currentValue should equal: 178400.
	timeline remaining should equal: 510518.
	timeline previewValue should equal: 344450.
	(timeline rounded: 688918) should equal: 688918.
	^ timeline
]

{ #category : 'private' }
RlPlaybackScrubber >> bar: color height: height [
	^ BrFrame new
		hExact: 0;
		vExact: height;
		geometry: (BlRoundedRectangleGeometry cornerRadius: height / 2);
		background: color;
		constraintsDo: [ :c | c frame vertical alignCenter ];
		yourself
]

{ #category : 'actions' }
RlPlaybackScrubber >> choose: aNumber [
	current ifNil: [ ^ self ].
	self send: aNumber.
	self endPreview
]

{ #category : 'accessing' }
RlPlaybackScrubber >> currentValue [
	^ current
]

{ #category : 'displaying' }
RlPlaybackScrubber >> display: aNumber reference: aMark [
	maximum ifNil: [ ^ self ].
	(firstX notNil and: [ live and: [ aNumber notNil ] ]) ifTrue: [ ^ self ].
	current = aNumber ifFalse: [
		current := aNumber.
		onPreview value ].
	self mouseCursor: (current ifNil: [ BlDefaultCursor new ] ifNotNil: [ BlHandCursor new ]).
	current ifNil: [
		firstX := origin := nil.
		candidate ifNotNil: [ self preview: nil ] ].
	self place: reference at: (current ifNotNil: [ aMark ]).
	self drawPosition
]

{ #category : 'events' }
RlPlaybackScrubber >> dragOn: aLabelOrTrack relative: fine [
	fine ifTrue: [
		aLabelOrTrack
			preventChildrenMouseEvents;
			when: BlMouseEnterEvent do: [ :e |
				current ifNotNil: [ self preview: current ] ];
			when: BlMouseLeaveEvent do: [ :e | firstX ifNil: [ self preview: nil ] ] ].
	aLabelOrTrack
		when: BlDragStartEvent do: [ :e |
			(current notNil and: [ e primaryButtonPressed ]) ifTrue: [
				e consumed: true.
				self requestFocus.
				self preview: nil.
				firstX := e position x.
				origin := fine ifTrue: [ current ] ] ];
		when: BlDragEvent do: [ :e |
			firstX ifNotNil: [ e consumed: true. self dragTo: e ] ];
		when: BlDragEndEvent do: [ :e |
			firstX ifNotNil: [
				e consumed: true.
				self dragTo: e.
				live ifFalse: [ self send: candidate ].
				self endPreview ] ]
]

{ #category : 'events' }
RlPlaybackScrubber >> dragTo: anEvent [
	| target |
	target := origin
		ifNil: [ self valueAt: anEvent localPosition x ]
		ifNotNil: [
			"The number moves relative to its starting value, independent of the track ticks."
			origin + ((anEvent position x - firstX) * perPixel) rounded
				min: maximum max: minimum ].
	target = candidate ifTrue: [ ^ self ].
	live ifTrue: [ self send: target ].
	self preview: target.
	live ifTrue: [ self drawPosition ]
]

{ #category : 'displaying' }
RlPlaybackScrubber >> drawPosition [
	| here |
	here := (live and: [ firstX notNil ]) ifTrue: [ candidate ] ifFalse: [ current ].
	self place: thumb at: here.
	fill hExact: (here ifNil: [ 0 ] ifNotNil: [ self width * (self fractionAt: here) ])
]

{ #category : 'events' }
RlPlaybackScrubber >> enableDraggingWith: aReadout [
	self
		when: BlMouseMoveEvent do: [ :e |
			(current notNil and: [ firstX isNil ]) ifTrue: [ self preview: (self valueAt: e localPosition x) ] ];
		when: BlMouseLeaveEvent do: [ :e | firstX ifNil: [ self preview: nil ] ];
		when: BlClickEvent do: [ :e |
			(current notNil and: [ e primaryButtonPressed ]) ifTrue: [
				e consumed: true.
				self requestFocus.
				self choose: (self valueAt: e localPosition x) ] ];
		when: BlKeyDownEvent do: [ :e | self keyPressed: e ];
		when: BlElementRemovedFromSceneGraphEvent do: [ :e | self endPreview ].
	self dragOn: self relative: false.
	self dragOn: aReadout relative: true
]

{ #category : 'displaying' }
RlPlaybackScrubber >> endPreview [
	firstX := origin := nil.
	self preview: nil.
	self drawPosition
]

{ #category : 'private' }
RlPlaybackScrubber >> fractionAt: aNumber [
	^ ((aNumber - minimum) / (maximum - minimum) asFloat) min: 1.0 max: 0.0
]

{ #category : 'configuring' }
RlPlaybackScrubber >> from: low to: high step: increment fine: fineIncrement live: immediately [
	minimum := low.
	maximum := high.
	step := increment.
	perPixel := fineIncrement.
	live := immediately
]

{ #category : 'initialization' }
RlPlaybackScrubber >> initialize [
	| tint |
	super initialize.
	tint := RlListeningControls listeningColor.
	sending := false.
	outbox := Mutex new.
	self
		hMatchParent;
		vExact: 26;
		beFocusable;
		preventChildrenMouseEvents;
		addChild: ((self bar: BrGlamorousColors lightBorderColor height: 5) hMatchParent).
	fill := self bar: tint height: 5.
	reference := (self bar: BrGlamorousColors darkBorderColor height: 15) hExact: 2.
	thumb := (self bar: tint height: 13) hExact: 13.
	ghost := (self bar: tint height: 19) hExact: 2.
	self addChildren: { fill. reference. thumb. ghost }.
	self when: BlElementExtentChangedEvent do: [ :e | live ifNotNil: [ self drawPosition ] ]
]

{ #category : 'events' }
RlPlaybackScrubber >> keyPressed: anEvent [
	| increment |
	current ifNil: [ ^ self ].
	anEvent key isEscape ifTrue: [
		firstX ifNotNil: [ anEvent consumed: true. self endPreview ].
		^ self ].
	increment := live ifTrue: [ step ] ifFalse: [ 250 ].
	anEvent key isArrowLeft ifTrue: [ increment := increment negated ] ifFalse: [
		anEvent key isArrowRight ifFalse: [ ^ self ] ].
	anEvent consumed: true.
	self choose: (current + increment min: maximum max: minimum)
]

{ #category : 'configuring' }
RlPlaybackScrubber >> maximum: aNumber [
	maximum := aNumber
]

{ #category : 'private' }
RlPlaybackScrubber >> place: element at: aNumber [
	aNumber ifNil: [ element visibility: BlVisibility hidden. ^ self ].
	element
		visibility: BlVisibility visible;
		constraintsDo: [ :c | c frame horizontal alignCenterAt: (self fractionAt: aNumber) ]
]

{ #category : 'displaying' }
RlPlaybackScrubber >> preview: aNumber [
	candidate := aNumber.
	self place: ghost at: aNumber.
	onPreview value
]

{ #category : 'configuring' }
RlPlaybackScrubber >> preview: aPreview change: anAction [
	onPreview := aPreview.
	onChange := anAction.
	self display: nil reference: nil
]

{ #category : 'accessing' }
RlPlaybackScrubber >> previewValue [
	^ candidate
]

{ #category : 'accessing' }
RlPlaybackScrubber >> remaining [
	^ current ifNotNil: [ maximum - current max: 0 ]
]

{ #category : 'private' }
RlPlaybackScrubber >> rounded: aNumber [
	aNumber >= maximum ifTrue: [ ^ maximum ].
	^ ((aNumber / step) rounded * step) min: maximum max: minimum
]

{ #category : 'actions' }
RlPlaybackScrubber >> send: aNumber [
	"Keep just the last choice while the bridge is busy. Never queue a seek for each pixel."
	current := aNumber.
	outbox critical: [
		pending := aNumber.
		sending ifTrue: [ ^ self ].
		sending := true ].
	[ self sendPending ] forkAt: Processor userBackgroundPriority
]

{ #category : 'private' }
RlPlaybackScrubber >> sendPending [
	"Drain the final choice even when the popup closes. Do not hold the lock during I/O."
	| next |
	[ outbox critical: [
		next := pending.
		pending := nil.
		sending := next notNil ].
	next notNil ] whileTrue: [
		[ onChange value: next ] on: Error do: [ :error |
			| message |
			message := error messageText.
			self enqueueTask: (BlTaskAction new action: [ self inform: message ]) ] ]
]

{ #category : 'private' }
RlPlaybackScrubber >> valueAt: x [
	| fraction |
	fraction := (x / (self width max: 1)) min: 1.0 max: 0.0.
	^ self rounded: minimum + (fraction * (maximum - minimum))
]
