"
I keep one listening activity available across inspectors. Use a separate instance for an independent activity, such as background music. My player owns playback state. The one position I remember is where you wanted to return after hearing a passage again. UI commands and readings run under the same lock, away from Bloc.
"
Class {
	#name : 'RlListening',
	#superclass : 'Object',
	#instVars : [
		'player',
		'returnPoint',
		'clip',
		'lock',
		'watcher'
	],
	#classVars : [
		'Default'
	],
	#category : 'ResourcesLive-Media Playing',
	#package : 'ResourcesLive',
	#tag : 'Media Playing'
}

{ #category : 'accessing' }
RlListening class >> default [
	"Only recordings explicitly played here share the same foreground."
	^ Default ifNil: [ Default := self new ]
]

{ #category : 'controlling' }
RlListening >> again: aRecording [
	^ self again: aRecording for: self replayDuration
]

{ #category : 'controlling' }
RlListening >> again: aRecording for: aDuration [
	"Repeat a positive duration ending where the first request interrupted listening."
	lock critical: [
		(self isListeningTo: aRecording) ifFalse: [ ^ self ].
		returnPoint ifNil: [ returnPoint := player currentTime ].
		(returnPoint isNil or: [ returnPoint <= 0 seconds ])
			ifTrue: [ returnPoint := nil. ^ self ].
		self stopClip.
		player pause.
		player currentTime: (returnPoint - aDuration max: 0 seconds).
		player play.
		self watchForReturn ]
]

{ #category : 'controlling' }
RlListening >> close: aRecording [
	lock critical: [
		(self isListeningTo: aRecording) ifFalse: [ ^ self ].
		self stopClip.
		player quit.
		player := nil.
		returnPoint := nil ]
]

{ #category : 'controlling' }
RlListening >> hearClip: aRecording during: episode [
	"Line recordings have their own time base. They never seek within the episode."
	lock critical: [
		| next wasPlaying |
		wasPlaying := player notNil and: [ player isPlaying ].
		(wasPlaying and: [ episode isNil or: [
			player source listeningSpeedSetting ~~ episode listeningSpeedSetting ] ]) ifTrue: [
			self error: 'Pause the other recording before listening to this line.' ].
		next := self prepare: aRecording atSpeedOf: episode.
		self startPrepared: next pausing: wasPlaying.
		clip := next ]
]

{ #category : 'initialization' }
RlListening >> initialize [
	super initialize.
	lock := Mutex new
]

{ #category : 'testing' }
RlListening >> isListeningTo: aRecording [
	^ player isNotNil and: [ player source == aRecording ]
]

{ #category : 'controlling' }
RlListening >> pause: aRecording [
	"A Pause button on an older inspector must never start its recording."
	lock critical: [
		(self isListeningTo: aRecording) ifTrue: [ player pause ] ]
]

{ #category : 'controlling' }
RlListening >> play: aRecording [
	lock critical: [
		(self isListeningTo: aRecording) ifFalse: [ ^ self start: aRecording ].
		player isPlaying ifFalse: [ self resume ] ]
]

{ #category : 'accessing' }
RlListening >> player [
	^ player
]

{ #category : 'private' }
RlListening >> prepare: aRecording [
	^ self prepare: aRecording atSpeedOf: aRecording
]

{ #category : 'private' }
RlListening >> prepare: aRecording atSpeedOf: episode [
	"A line borrows the episode’s speed for this play only."
	| next speed |
	(aRecording file isNil or: [ aRecording file isFile not ])
		ifTrue: [ self error: 'Recording unavailable. Check the local file.' ].
	speed := episode ifNil: [ 1 ] ifNotNil: [ episode listeningSpeedSetting value ].
	next := aRecording newPlayer.
	[ next show.
	speed = 1 ifFalse: [ next speed: speed ] ] ifCurtailed: [ next quit ].
	^ next
]

{ #category : 'observing' }
RlListening >> read: aRecording do: aBlock [
	lock critical: [
		(self isListeningTo: aRecording)
			ifTrue: [ aBlock value: player isPlaying value: player currentTime value: returnPoint ]
			ifFalse: [ aBlock value: false value: nil value: nil ] ]
]

{ #category : 'accessing' }
RlListening >> replayDuration [
	^ 5 seconds
]

{ #category : 'private' }
RlListening >> replayInProgress [
	| here |
	returnPoint ifNotNil: [
		here := player currentTime.
		(here notNil and: [ here >= returnPoint ]) ifTrue: [
			player pause.
			player currentTime: returnPoint ].
		player isPlaying ifTrue: [ ^ true ] ].
	watcher := nil.
	^ false
]

{ #category : 'private' }
RlListening >> resume [
	self stopClip.
	returnPoint
		ifNil: [ player currentTime ifNil: [
			player show.
			player requestedSpeed ifNotNil: [ :speed | player speed: speed ] ] ]
		ifNotNil: [
			player currentTime: returnPoint.
			returnPoint := nil ].
	player play
]

{ #category : 'accessing' }
RlListening >> returnPoint [
	^ returnPoint
]

{ #category : 'controlling' }
RlListening >> seek: aRecording by: aDuration [
	lock critical: [
		(self isListeningTo: aRecording) ifFalse: [ ^ self ].
		self stopClip.
		player seekBy: aDuration.
		returnPoint := nil ]
]

{ #category : 'controlling' }
RlListening >> seek: aRecording to: aDuration [
	"Choosing a place replaces the destination of an Again."
	lock critical: [
		(self isListeningTo: aRecording) ifFalse: [ ^ self ].
		self stopClip.
		player currentTime: (aDuration max: 0 seconds).
		returnPoint := nil ]
]

{ #category : 'controlling' }
RlListening >> setSpeed: aNumber for: aRecording [
	"Adjust the current lesson even before Play. Leave unrelated audio alone."
	| setting |
	lock critical: [
		setting := aRecording listeningSpeedSetting.
		(player notNil and: [ player source listeningSpeedSetting == setting ])
			ifTrue: [ player speed: aNumber ].
		setting value: aNumber ]
]

{ #category : 'private' }
RlListening >> start: aRecording [
	| next previous wasPlaying |
	previous := player.
	wasPlaying := previous notNil and: [ previous isPlaying ].
	next := self prepare: aRecording.
	self startPrepared: next pausing: wasPlaying.
	player := next.
	returnPoint := nil.
	previous ifNotNil: [ previous quit ]
]

{ #category : 'private' }
RlListening >> startPrepared: next pausing: wasPlaying [
	[ self stopClip.
	wasPlaying ifTrue: [ player pause ].
	next play ] on: Error do: [ :error |
		next quit.
		wasPlaying ifTrue: [ player play ].
		error pass ]
]

{ #category : 'private' }
RlListening >> stopClip [
	clip ifNil: [ ^ self ].
	clip quit.
	clip := nil
]

{ #category : 'controlling' }
RlListening >> toggle: aRecording [
	lock critical: [
		(self isListeningTo: aRecording)
			ifTrue: [ player isPlaying ifTrue: [ player pause ] ifFalse: [ self resume ] ]
			ifFalse: [ self start: aRecording ] ]
]

{ #category : 'private' }
RlListening >> watchForReturn [
	"Keep the cutoff alive when the last pane closes. There is at most one watcher."
	watcher ifNotNil: [ ^ self ].
	watcher := [
		[ (Delay forMilliseconds: 40) wait.
		lock critical: [
			[ self replayInProgress ] on: Error do: [ :error |
				watcher := nil.
				[ player pause ] on: Error do: [ :ignored | ].
				self inform: error messageText.
				false ] ] ] whileTrue ]
		newProcess.
	watcher name: 'Listen again'; resume
]
