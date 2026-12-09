# Slice 9: Google Cast and AirPlay

## Why

The legacy app (commit `9a51043` in `../App`) lets members play audiobooks
and speaks on a Google Cast receiver, and on iOS on an AirPlay speaker.
Groups use it to play readings and speaks in the meeting room. The Flutter
player from slice 4 plays only on the phone. This slice adds the two outputs
back, with the native code taken from the legacy plugins `na-cast` and
`na-airplay-picker`.

The plan also lists a dark theme for slice 9. The dark theme is left out
(user decision 2026-12-09) and stays a later change. Slice 8 (the parity
release) runs after everything else.

## What Changes

- **Google Cast domain** (`na_kernel/media/google_cast.dart`): the session
  (not started, no receivers, receivers found, connecting, connected to a
  named or unnamed receiver), the receiver status (phase, position, length),
  the content type rule and the load request.
- **AirPlay domain** (`na_kernel/media/airplay.dart`): the output route
  (unsupported, not read yet, local, AirPlay).
- **Ports**: `GoogleCastPort` and `AirPlayPort`, each in its own file.
- **`adapter_google_cast`** (new plugin, Android and iOS): the legacy
  `NaCast.kt`, `CastOptionsProvider.kt` and `NaCast.swift` behind a Pigeon
  host API and a Pigeon event stream; the Cast SDK through Gradle and the
  official Swift package.
- **`adapter_airplay`** (new plugin, iOS only): the legacy `NaAirPlay.swift`
  behind a Pigeon host API and event stream; `NoAirPlay` on other platforms.
- **`feature_media_player`**:
  - `GoogleCastSessions` and `AirPlayRoutes` notifiers;
  - `GoogleCastEngine`, an `AudioEnginePort` over `GoogleCastPort` (the
    legacy `CastBackend`);
  - the player sends playback to the Google Cast engine while a session is
    connected, moves it across at the current position when the session
    connects or drops, and hides its own lock-screen session while casting;
    with AirPlay the lock-screen session stays and feeds the Now Playing
    information the AirPlay receiver shows;
  - the docked player shows the AirPlay and Google Cast buttons and the
    cast status line.
- **Design system**: the Google Cast glyph (disconnected, three connecting
  phases with one, two and three bars lit, connected) and the AirPlay icons,
  all in the NA blue.
- **Tooling**: `./bin/na gen pigeon` generates the platform channel code
  from `pigeons/*.dart`.
- **Native configuration**: the Cast options provider in the plugin
  manifest; `NSLocalNetworkUsageDescription`, `NSBonjourServices` and
  `NaGoogleCastReceiverAppId` in `Info.plist`.

Legacy behaviour not reproduced:
- The feature is called Google Cast, not Chromecast, in the texts and the
  code: "Play with Google Cast", "Connecting to Google Cast…", and a receiver
  without a name reads "Google Cast".
- The Cast button is NA blue in every state and shows the state by its
  glyph (the standard Cast glyph, the animated connecting glyph, the
  connected glyph) instead of a grey icon and a spinner. The AirPlay button
  is NA blue as well and is filled while AirPlay is the output.
- The legacy player polled the position every second for both outputs. The
  local engine reports positions as a stream (slice 4). Only the Google Cast
  engine asks the receiver for its position, once a second through `Ticker`,
  and only while the receiver is playing.
- The legacy handoff asked the old output for its position before switching.
  The player's own position, updated every second, is used instead.
- The legacy Cast service had an unused `endSession` call. Ending a session
  stays in the native controller dialog that the Cast button opens.
- Legacy AirPlay availability was "the plugin exists". It is now a port
  bound per platform.
- The plugins talk to Dart through Pigeon instead of untyped Cordova calls.

## Non-goals

- Dark theme (deferred, see Why).
- Cover art on the receiver. Covers are bundled assets, not public URLs.
- A queue on the receiver. One chapter is loaded at a time, as in the
  legacy app.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `media-player`:
  - docked player UI: route buttons and the cast status line return;
  - Google Cast session state as a sealed state with an explicit "not
    started", and the NA-blue glyphs;
  - Google Cast handoff: positions through `Ticker`, handoff from the
    player's position;
  - local controls are hidden while casting and stay for AirPlay;
  - AirPlay availability from a per-platform port.

## Impact

- **New packages**: `packages/adapters/adapter_google_cast` (Kotlin and
  Swift), `packages/adapters/adapter_airplay` (Swift).
- **Extended packages**:
  - `na_kernel`: `media/google_cast.dart`, `media/airplay.dart`;
    `EngineItem` gains the album and the length the receiver shows
  - `na_ports`: `GoogleCastPort`, `AirPlayPort`
  - `na_design`: `NaGoogleCastButton`, `NaGoogleCastIcon`,
    `NaIcons.airPlay` / `airPlayActive`; `path_parsing` for the glyph paths
  - `na_l10n`: `playerGoogleCastDevice`; the Cast keys renamed to
    `playerGoogleCast*` / `playerConnectingToGoogleCast`
  - `na_testing`: `GoogleCastMimic`, `AirPlayMimic`, bound in
    `TestContainer`
  - `feature_media_player`: the notifiers, `GoogleCastEngine`, routing in
    `MediaPlayer`, `DockedStatusLine`, `DockedGoogleCastButton`,
    `DockedAirPlayButton`
  - `tool/na_cli`: `gen pigeon`; `path_parsing` allowed in the design layer
  - `app`: overrides, start-up, acceptance tests, Patrol assertion
- **Native**: plugin `AndroidManifest.xml` and resources, app `Info.plist`.
- **Docs**: `docs/LEGACY_PARITY.md`.
