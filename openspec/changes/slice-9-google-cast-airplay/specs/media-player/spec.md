# Spec Delta

## MODIFIED Requirements

### Requirement: Docked player UI

The docked player SHALL show: the track title and, under it, the status
line; the route buttons (AirPlay where the platform has it, Google Cast when a
receiver can be used); a close button (stop); the position, a seek slider
(disabled while the length is unknown) and the length or "--:--"; and
controls previous (books only), skip back 15, play/pause (spinner while
loading), skip forward 30, next (books only). The status line is the
playlist title, or the cast status (see "Cast session state and
availability"). While dragging the slider the drag position is shown; the
seek is committed on release. Times are `m:ss` or `h:mm:ss`. Accessibility
labels: "Play", "Pause", "Close player", "Previous chapter", "Next chapter",
"Rewind 15 seconds", "Forward 30 seconds", "Playback position" for the
slider, "Loading" for the spinner, "Play with Google Cast" / "Connecting to Google
Cast…" / "Casting — tap for options" for the Google Cast button and
"AirPlay" for the AirPlay button. All buttons use the NA blue.

#### Scenario: Book shows chapter buttons

- **WHEN** a book plays
- **THEN** previous and next buttons are shown; previous is disabled on chapter 1

#### Scenario: Speak hides chapter buttons

- **WHEN** a speak plays
- **THEN** no previous/next buttons are shown

#### Scenario: Drag preview then commit

- **WHEN** the user drags the slider to 200 and releases
- **THEN** the displayed time follows the drag and a single seek to 200 is issued on release

#### Scenario: Unknown length

- **WHEN** a speak without a duration label is loading
- **THEN** the length reads "--:--" and the slider is disabled

### Requirement: Cast session state and availability

The Google Cast session SHALL be one of: not started (until the native Cast
context has answered), no receivers, receivers found, connecting, or
connected to a receiver with or without a name. The Cast context is created
when the app starts. The Google Cast button is shown when receivers are
found, while connecting and while connected. It is NA blue in every state
and shows the state by its glyph: the standard Cast glyph when disconnected;
while connecting, the Cast glyph animating through three phases with one,
two and three bars lit (the others faded); the connected glyph (filled
screen) when connected. Tapping it opens the native device picker, or the
controller dialog when connected. The status line reads "Playing on
<device>" (Afspiller på <device>) when connected, with "Google Cast" when
the receiver has no name, and "Connecting to Google Cast…" (Forbinder til
Google Cast…) while connecting. On a device without Google Play Services, or
without the native plugin, the session stays at no receivers and no button
is shown. On iOS the Cast SDK waits for the first tap before it searches the
network, so the button is shown as soon as the context exists and iOS asks
for local network access ("NA Danmark bruger dit lokale netværk til at finde
Google Cast-enheder…") in answer to that first tap, never at launch.

#### Scenario: Button hidden without receivers

- **WHEN** no Google Cast device is on the network
- **THEN** no Google Cast button is rendered

#### Scenario: Connected state

- **WHEN** a session to "Living room" is connected
- **THEN** the button shows the connected glyph and the status line reads "Playing on Living room"

#### Scenario: Connecting state

- **WHEN** a session is connecting
- **THEN** the button shows the connecting glyph and the status line reads "Connecting to Google Cast…"

#### Scenario: Receiver without a name

- **WHEN** a session is connected to a receiver that reports no name
- **THEN** the status line reads "Playing on Google Cast"

#### Scenario: Tapping the button opens the picker

- **WHEN** receivers are found and the user taps the Google Cast button
- **THEN** the native device picker is opened

#### Scenario: Closing the picker without casting

- **WHEN** the user opens the device picker, starts connecting or not, and closes it without casting
- **THEN** no error is shown, the button returns to the disconnected glyph and tapping it opens the device picker again

### Requirement: Cast handoff

When the Google Cast session becomes connected while a track is active the
player SHALL take its current position, release the local engine, start the
same track on the Google Cast engine at that position, and pause again if it
was paused. When the session stops being connected while casting the same
handoff happens back to the local engine. A track started while connected
goes to the Google Cast engine. The Google Cast engine loads one item at a
time with `{url, contentType, title, artist = playlist title, duration,
position, autoplay}`; content type by
extension: `.wav` → `audio/wav`, `.m4a`/`.mp4` → `audio/mp4`, `.ogg`/`.oga`
→ `audio/ogg`, `.aac` → `audio/aac`, else `audio/mpeg` (query and fragment
ignored, case-insensitive). Receiver state maps to engine events: PLAYING →
running (once per item); IDLE + FINISHED → ended (only after PLAYING was
seen); IDLE + ERROR or a failed load → error; IDLE + CANCELLED/INTERRUPTED →
ignored; a known duration → the track length. While the receiver plays, the
engine reads the receiver position once a second. Seek and pause issued
before the receiver accepted the load are applied when it does. Releasing
the Google Cast engine pauses the receiver.

#### Scenario: Connect mid-track hands over at the same position

- **WHEN** a chapter plays locally at 300 s and a Google Cast session connects
- **THEN** the receiver loads the chapter URL with position 300 and local playback stops

#### Scenario: Disconnect returns to local playback

- **WHEN** casting at 420 s and the session ends
- **THEN** the local engine plays the same track from 420 s

#### Scenario: Paused state survives handoff

- **WHEN** the player is paused at 50 s and a session connects
- **THEN** the receiver loads at 50 s and is paused

#### Scenario: Previous item's FINISHED is ignored

- **WHEN** a new item is loaded and the receiver reports IDLE + FINISHED before PLAYING
- **THEN** no auto-advance happens

#### Scenario: Receiver finish advances the book

- **WHEN** a chapter casts, the receiver reported PLAYING and then IDLE + FINISHED
- **THEN** the next chapter is loaded on the receiver at 0 s

#### Scenario: Receiver position drives the player

- **WHEN** a chapter casts and the receiver is at 75 s
- **THEN** within a second the docked player shows 1:15

### Requirement: Local controls suppressed while casting

While casting to Google Cast the app SHALL not show its own media
notification / lock-screen controls (the Cast SDK shows its own) and SHALL
show them again on handoff back to local playback. The docked player keeps
working as the remote control. AirPlay is not casting: the app's own media
session stays.

#### Scenario: One notification while casting

- **WHEN** a session connects during playback
- **THEN** the app's media notification is removed and only the Google Cast notification remains

#### Scenario: Notification returns after casting

- **WHEN** the session ends while casting
- **THEN** the app's media notification is shown again for the same track

### Requirement: AirPlay picker

Where the platform has AirPlay (iOS) the docked player SHALL show an AirPlay
button that opens the system route picker; the button is NA blue, with the
filled AirPlay icon while the current output route is AirPlay and the
outline icon otherwise. Audio already goes to the chosen output; no handoff
is involved. While AirPlay is the output the app keeps its own media session:
the Now Playing information (track title, playlist title, cover, elapsed
time and length) and the remote commands stay on the lock screen and in
Control Center, and iOS shows the same Now Playing information on the
AirPlay receiver.

#### Scenario: AirPlay button on iOS only

- **WHEN** the docked player renders on Android
- **THEN** no AirPlay button is shown

#### Scenario: Active route tints the button

- **WHEN** the output route changes to an AirPlay device
- **THEN** the AirPlay button shows the filled AirPlay icon

#### Scenario: Tapping AirPlay opens the route picker

- **WHEN** the user taps the AirPlay button
- **THEN** the system route picker is opened

#### Scenario: Now playing stays on the lock screen and AirPlay receiver

- **WHEN** a chapter plays and the output route changes to an AirPlay device
- **THEN** the app's media session stays shown with the chapter and book and keeps publishing the elapsed time
