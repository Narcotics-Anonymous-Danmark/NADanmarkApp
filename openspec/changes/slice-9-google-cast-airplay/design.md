# Design: Google Cast and AirPlay

## Context

Slice 4 shaped `AudioEnginePort` so that a Cast engine can implement it (load
one item, play, pause, seek, release, an event stream). The legacy app has
working native code for both outputs (`App/local-plugins/na-cast`,
`App/local-plugins/na-airplay-picker`), with a TypeScript `CastBackend` that
maps receiver statuses to engine events, and a player that moves playback
across when a session connects or drops.

Google Cast and AirPlay work in very different ways. Google Cast hands the
stream URL to a receiver that plays it on its own; the app becomes a remote
control. AirPlay keeps playing in the app and only changes the audio output
of the iOS audio session. They are kept apart in every layer: domain files,
ports, mimics, notifiers, widgets and adapter packages.

## Goals / Non-Goals

**Goals:**
- Every rule (session states, receiver status mapping, pending calls during a
  load, handoff, lock-screen suppression) is plain Dart, tested with
  `GoogleCastMimic`, `AirPlayMimic` and `TestTime`.
- The native code is the legacy code with the Cordova calls swapped for
  Pigeon calls; no new native behaviour.
- Features never ask which platform they run on; AirPlay availability comes
  from the binding.

**Non-Goals:**
- Dark theme, receiver artwork, a receiver-side queue.

## Decisions

### D1 Packages

- `na_kernel/lib/src/media/google_cast.dart`: `GoogleCastSession`,
  `GoogleCastReceiver` (`NamedReceiver` / `UnnamedReceiver`),
  `GoogleCastDeviceName`, `ReceiverPhase`, `ReceiverStatus`,
  `GoogleCastContentType`, `GoogleCastMedia`.
- `na_kernel/lib/src/media/airplay.dart`: `AirPlayRoute`.
- `na_ports/lib/src/media/google_cast_port.dart`: `GoogleCastPort`,
  `GoogleCastLoad`, `ReceiverPosition`.
- `na_ports/lib/src/media/airplay_port.dart`: `AirPlayPort`.
- `adapter_google_cast` (new plugin): `PigeonGoogleCast`,
  `googleCastOverrides()`.
- `adapter_airplay` (new plugin): `PigeonAirPlay`, `NoAirPlay`,
  `airPlayOverrides({required AirPlayPlatform platform})`.
- `feature_media_player`: `GoogleCastSessions`, `AirPlayRoutes`,
  `GoogleCastEngine`, routing in `MediaPlayer`, `DockedStatusLine`,
  `DockedGoogleCastButton`, `DockedAirPlayButton`.
- `na_testing`: `GoogleCastMimic`, `AirPlayMimic`.

### D2 Session state

The native side reports `{available, connected, connecting, deviceName}`.
The kernel state is sealed, with no booleans:

```dart
sealed class GoogleCastSession {}
final class GoogleCastNotStarted    // before start() answered
final class GoogleCastNoReceivers   // started; no receiver, or no Play Services
final class GoogleCastReceiversFound
final class GoogleCastConnecting
final class GoogleCastConnected { final GoogleCastReceiver receiver; }
sealed class GoogleCastReceiver { NamedReceiver(GoogleCastDeviceName) | UnnamedReceiver() }
```

Mapping: connected wins, then connecting, then available, else no
receivers. An empty or missing device name gives `UnnamedReceiver`, which
the UI shows as "Google Cast" (`playerGoogleCastDevice`). The button shows
for receivers found, connecting and connected. `GoogleCastNotStarted` is the
explicit initial state, not a placeholder "no receivers".

### D3 Receiver status

The native side sends `{playerState, idleReason, position, duration}` as
Pigeon enums and doubles. IDLE and its reason become one enum, so the engine
switches over one value:

```dart
enum ReceiverPhase { loading, buffering, playing, paused, finished, cancelled, interrupted, failed, idle, unknown }
final class ReceiverStatus { phase, position, length: MediaLength }
```

### D4 Ports

```dart
abstract interface class GoogleCastPort {
  Stream<GoogleCastSession> get sessions;
  Stream<ReceiverStatus> get statuses;
  Future<GoogleCastSession> start();
  Future<void> choose();
  Future<GoogleCastLoad> load({required GoogleCastMedia media});
  Future<void> play();
  Future<void> pause();
  Future<void> seek({required Duration position});
  Future<ReceiverPosition> position();
}

sealed class GoogleCastLoad { GoogleCastLoaded() | GoogleCastLoadFailed(detail) }
sealed class ReceiverPosition { ReceiverAt(position) | ReceiverPositionUnknown() }

abstract interface class AirPlayPort {
  Stream<AirPlayRoute> get routes;
  Future<AirPlayRoute> current();
  Future<void> choose();
}
```

`choose()` opens the device picker, or the controller dialog (volume, stop
casting) while connected; the native side decides, as in the legacy plugin.
A position the receiver cannot give is `ReceiverPositionUnknown`, so a
failed read never moves the player back to 0. `AirPlayRoute` is sealed:
`AirPlayUnsupported()`, `AirPlayNotRead()`, `LocalOutput()`,
`AirPlayOutput()`.

### D5 Google Cast engine

`GoogleCastEngine implements AudioEnginePort` ports `CastBackend`:
- `load` records the item as pending before anything else can run, sends
  `GoogleCastMedia {url, contentType, title, album, length, position}` with
  autoplay and, once the receiver accepts, applies a remembered seek and a
  remembered pause. A failed load emits `EngineFailed`.
- statuses are handled only for an accepted item: the first `playing` emits
  `EngineRunning`; `finished` after `playing` was seen emits `EngineEnded`;
  `failed` emits `EngineFailed`; `cancelled`, `interrupted` and the rest are
  ignored. A known length that differs from the last one emits
  `EngineLength`.
- while the receiver is playing, a `Ticker.every(1 s)` subscription asks
  `GoogleCastPort.position()` and emits `EnginePosition`. It stops on any
  other phase, on `release` and on a new `load`.
- `release` forgets the item and pauses the receiver if it had accepted the
  load. Calls after `release` do nothing.

`EngineItem` gains `album` (`PlaylistTitle`) and `length` (`MediaLength`),
which the receiver shows; the local engine ignores them.

### D6 Output routing and handoff

`MediaPlayer` keeps `_PlaybackRoute { local, googleCast }` and listens to
both engines' events (the load token already filters events of released
items). It reads the current session when it is built and listens for
changes after that.

When the session becomes `GoogleCastConnected` or stops being connected:
- idle player: only the route changes;
- active player: remember status and position, release the old engine,
  switch the route, hide the lock-screen session when going to Google Cast,
  start the same track at that position on the new engine, and pause again
  if it was paused.

While the route is `googleCast`, `_showSession` and `_publishPlayback` do
nothing (the Cast SDK shows its own notification and lock-screen controls).
Starting a track on the local engine shows the session again.

AirPlay does not change the route: audio keeps playing through the app's
`AVAudioSession`, and the slice 4 `audio_service` session keeps filling
`MPNowPlayingInfoCenter` and `MPRemoteCommandCenter`. iOS shows that Now
Playing information on the lock screen, in Control Center and on the AirPlay
receiver, and routes its remote commands back to the player.

### D7 Notifiers

- `GoogleCastSessions extends Notifier<GoogleCastSession>`: `build`
  subscribes to `sessions`, calls `start()` without waiting and returns
  `GoogleCastNotStarted`. `choose()` forwards to the port. A failing
  `start()` gives `GoogleCastNoReceivers`.
- `AirPlayRoutes extends Notifier<AirPlayRoute>`: the same shape over
  `AirPlayPort`, starting at `AirPlayNotRead`.
- `AppStartup` reads both notifiers and `mediaPlayerProvider`, so the Cast
  context is created and discovery starts at app launch, as in the legacy
  app (on iOS discovery waits for the first tap of the button).

### D8 Docked player

The title row becomes `titles | AirPlay | Google Cast | close`:
- `DockedStatusLine` under the track title: "Playing on <name>" while
  connected, "Connecting to Google Cast…" while connecting, otherwise the
  playlist title.
- `DockedAirPlayButton`: hidden for `AirPlayUnsupported` and
  `AirPlayNotRead`; the AirPlay icon, filled while AirPlay is the output;
  tap → `AirPlayPort.choose()`.
- `DockedGoogleCastButton`: hidden unless receivers are found, connecting or
  connected; tap → `GoogleCastSessions.choose()`.

Both buttons are NA blue (`colors.primary`) in every state; the state is in
the glyph. `NaGoogleCastButton` draws the standard Cast glyph from its
Material path data: the outline when disconnected; three connecting phases
(`NaGoogleCastPhase.oneBar`, `twoBars`, `threeBars`: the dot, then the inner
arc, then the outer arc lit, the rest at 30 %) repeated every 400 ms; the
filled screen when connected. The paths are parsed with `path_parsing`, the
parser `flutter_svg` itself uses, so the glyph draws synchronously and the
goldens stay deterministic; the design layer allows that one package.

### D9 Pigeon

Each plugin has one schema in `pigeons/*.dart`; `./bin/na gen pigeon` runs
Pigeon for every workspace package with `pigeon` as a dev dependency, and
`./bin/na gen all` includes it. Generated Dart goes to
`lib/src/generated/*.g.dart` (excluded from analysis like the other
generated files), Kotlin and Swift next to the plugin sources.

- Google Cast: `GoogleCastHostApi` (`start` and `load` asynchronous on the
  native side; `choose`, `play`, `pause`, `seek`, `position` synchronous on
  the platform thread) and `GoogleCastEventApi.googleCastEvents()`, a stream
  of the sealed `GoogleCastEventMessage` (`SessionChangedMessage`,
  `MediaStatusChangedMessage`).
- AirPlay: `AirPlayHostApi` (`current`, `choose`) and
  `AirPlayEventApi.airPlayRoutes()`.

The adapters map the generated messages straight to the domain types. A
`PlatformException` on `start` means no receivers, on `load` a failed load,
and on the other media calls it is ignored, as the legacy `CastBackend` did.
On iOS a `channel-error` from `current()` (no plugin registered) means
AirPlay is unsupported. Tests fake the generated host API classes (Pigeon's
own test handlers are deprecated) and feed event streams directly.

### D10 Android plugin

- `NaGoogleCastPlugin : FlutterPlugin, ActivityAware, GoogleCastHostApi` with
  the legacy logic. Pigeon calls arrive on the main thread, as the Cast SDK
  requires. Without an activity, `start` answers "no receivers".
- `GoogleCastOptionsProvider` as in the legacy app, registered by the
  plugin's manifest; the receiver id comes from the plugin's
  `na_google_cast_receiver_app_id` string (`CC1AD845`, the default media
  receiver).
- Discovery is requested with an explicit selector for the receiver's Cast
  category (`CastMediaControlIntent.categoryForCast(CC1AD845)`), not the
  context's merged selector, which can still be empty when discovery starts.
  When the chooser or controller dialog closes (with or without a choice)
  the plugin re-registers discovery and re-emits the session state, so the
  button stays and opens the device list again at once. Found on the
  emulator: without this, closing the chooser stopped discovery and the
  button disappeared.
- The route dialogs need an AppCompat theme; the plugin opens them on a
  `ContextThemeWrapper(activity, Theme_AppCompat_Light_NoActionBar)`, because
  the Flutter activity uses a platform theme.
- Dependencies pinned: `play-services-cast-framework` 22.0.0,
  `androidx.mediarouter` 1.7.0, `androidx.appcompat` 1.7.0.

### D11 iOS plugins (Swift Package Manager only)

No CocoaPods. Each plugin is a Swift package in
`ios/<package>/Package.swift`.
- `adapter_google_cast` depends on Google's official package
  `https://github.com/googlecast/google-cast-ios-sdk` at exactly 4.8.6,
  product `GoogleCastDynamic` (the static product cannot bundle the Cast
  dialog's resources). `NaGoogleCastPlugin` holds the legacy `NaCast` logic;
  discovery starts after the first tap of the button, so the local-network
  prompt answers a user action.
- `adapter_airplay` has no dependencies beyond AVFoundation and AVKit.
  `NaAirPlayPlugin` holds the legacy `NaAirPlay` logic. The hidden
  `AVRoutePickerView` is pinned with Auto Layout to the centre of the host
  view's `safeAreaLayoutGuide`, as is the fallback picker, so the system
  never treats it as off-screen. The Google Cast picker has no such view:
  `presentCastDialog()` presents a modal view controller.
- `Info.plist`: `NSLocalNetworkUsageDescription`, `NSBonjourServices`
  (`_googlecast._tcp`, `_CC1AD845._googlecast._tcp`),
  `NaGoogleCastReceiverAppId`.
- The iOS build cannot be checked on this Linux machine; it goes with slice
  0's open macOS task.

### D12 Permissions and notices

- **Android, Google Cast**: discovery runs in Google Play services'
  MediaRouter provider, not in the app process, so no runtime permission is
  requested. The plugin manifest declares the install-time permissions the
  sender needs: `INTERNET`, `ACCESS_NETWORK_STATE`, `ACCESS_WIFI_STATE`. The
  Cast SDK's own media notification needs no extra permission beyond the
  `POST_NOTIFICATIONS` request the player already makes (slice 4).
- **iOS, Google Cast**: discovery needs the local network permission.
  `Info.plist` declares `NSBonjourServices` (`_googlecast._tcp`,
  `_CC1AD845._googlecast._tcp`) and `NSLocalNetworkUsageDescription`. The
  prompt is not shown at launch: `startDiscoveryAfterFirstTapOnCastButton`
  defers discovery until the user taps the Google Cast button, so iOS asks in
  answer to that tap. If access is denied, the Cast dialog shows no devices
  and nothing else changes.
- **iOS, AirPlay**: no permission. `AVRoutePickerView` is the system picker
  and the route is read from `AVAudioSession`.
- **Notice texts**: `NSLocalNetworkUsageDescription` and the existing
  `NSLocationWhenInUseUsageDescription` are localised in English and Danish
  through `Runner/InfoPlist.xcstrings`; `CFBundleLocalizations` lists `da`
  and `en`, and the project's regions include `da`.
- **Privacy manifests**: both Swift packages ship a `PrivacyInfo.xcprivacy`
  (no tracking, no collected data, no required-reason APIs); the Google Cast
  SDK package carries its own.

### D13 Composition

`googleCastOverrides()` binds `PigeonGoogleCast` on both platforms.
`airPlayOverrides(platform:)` binds `PigeonAirPlay` on iOS and `NoAirPlay`
elsewhere; the app passes the platform from `defaultTargetPlatform`.

## Risks / Trade-offs

- Handoff uses the player's position, up to 1 s old. The legacy code also
  rounded to its 1 s poll.
- `MediaRouteChooserDialog` theming on a non-AppCompat activity: the themed
  wrapper is what other Flutter Cast plugins use; checked by hand on a
  device with a receiver.
- Swift Package Manager for a plugin with a binary dependency: Flutter
  resolves the package into the app's Xcode project; checked with the iOS
  build under slice 0's macOS task.
- No receiver in CI: Patrol checks only the route buttons (none on Android
  without receivers; both on iOS); casting itself is checked by hand.
