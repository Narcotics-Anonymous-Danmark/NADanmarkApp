# Tasks

## 1. Kernel (D2, D3, D5)

- [x] 1.1 Add `media/google_cast.dart` (`GoogleCastSession`, `GoogleCastReceiver`, `ReceiverPhase`, `ReceiverStatus`, `GoogleCastContentType.of`, `GoogleCastMedia`) and `media/airplay.dart` (`AirPlayRoute`); extend `EngineItem` with `album` and `length`; verify with table tests for the content types and value semantics

## 2. Ports, mimics and builders (D4)

- [x] 2.1 Add `GoogleCastPort` (with `GoogleCastLoad`, `ReceiverPosition`) and `AirPlayPort`, each in its own file, with unbound providers; verify with the unbound-port test
- [x] 2.2 Add `GoogleCastMimic` (sessions, statuses, held and failed loads, recorded calls, receiver position) and `AirPlayMimic`, bind both in `TestContainer`

## 3. Acceptance tests first (red)

- [x] 3.1 Write one `testWidgets` per scenario of the modified requirements in `app/test_acceptance/media_player/google_cast_airplay_test.dart`

## 4. Feature (D5–D8)

- [x] 4.1 Add `GoogleCastEngine` and `googleCastEngineProvider`; verify with `TestTime` unit tests (load request, running once, finished before/after playing, failure, pending seek/pause, positions while playing only, length, release, release during the load)
- [x] 4.2 Add `GoogleCastSessions` and `AirPlayRoutes`; route `MediaPlayer` between the engines with the handoff and the session suppression; verify with unit tests for every handoff scenario and the AirPlay Now Playing rule
- [x] 4.3 Add `NaGoogleCastButton` / `NaGoogleCastIcon` (disconnected, three connecting phases, connected; NA blue), the AirPlay icons, `DockedStatusLine`, `DockedAirPlayButton`, `DockedGoogleCastButton`; verify with widget tests, goldens and `expectAccessible`

## 5. Adapters and native (D9–D11)

- [x] 5.1 Add `./bin/na gen pigeon` (also run by `gen all`); verify with the `na_cli` command test
- [x] 5.2 Create `adapter_google_cast` (Pigeon schema, `PigeonGoogleCast`, `googleCastOverrides`) and `adapter_airplay` (Pigeon schema, `PigeonAirPlay`, `NoAirPlay`, `airPlayOverrides`); verify with tests against fakes of the generated host APIs
- [x] 5.3 Port `NaCast.kt` and `CastOptionsProvider.kt` to `NaGoogleCastPlugin` on the generated `GoogleCastHostApi`
- [x] 5.4 Verify the Android plugin builds and, without receivers, shows no Google Cast button: `./bin/na run android --emulator`
- [x] 5.5 Port `NaCast.swift` and `NaAirPlay.swift` to Swift packages (`google-cast-ios-sdk` 4.8.6, no CocoaPods) with the picker pinned to the safe area, and add the `Info.plist` keys
- [ ] 5.6 Verify the iOS build under slice 0's open macOS task
- [x] 5.7 Declare the network permissions (Android plugin manifest), the local network notice and Bonjour services (iOS, English and Danish through `InfoPlist.xcstrings`) and privacy manifests for both Swift packages

## 6. App wiring (D7, D13)

- [x] 6.1 Rename the Cast ARB keys to Google Cast, add `playerGoogleCastDevice` in both files and regenerate; update `docs/LEGACY_PARITY.md`; verify with `./bin/na check arb`
- [x] 6.2 Bind `googleCastOverrides` and `airPlayOverrides`, read the notifiers at start-up, add both packages to the workspace and `app/pubspec.yaml`; verify that the acceptance tests from 3.1 pass and `./bin/na check deps`

## 7. End to end and definition of done

- [x] 7.1 Assert the route buttons in `app/integration_test/audiobooks_test.dart` (no AirPlay on Android, where the Google Cast button depends on the network; both on iOS)
- [x] 7.2 Run the Patrol test on the `android-35` emulator: `./bin/na test e2e --device <emulator>`
- [x] 7.3 Capture da/en Android screenshots into `docs/screenshots/media-player/` (docked player with the Google Cast button, the device list)
- [ ] 7.4 Cast a chapter to a real receiver from an Android device and an iOS device (handoff both ways, pause, finish → next chapter, Cast notification) and play over AirPlay (Now Playing on the lock screen and the receiver); add connected and AirPlay screenshots
- [x] 7.5 Run `./bin/na check && ./bin/na test unit widget acceptance --coverage && ./bin/na coverage --merge --check`

## 8. Device findings

- [x] 8.1 Android: closing the Google Cast chooser without choosing stopped discovery and hid the button; discovery now uses an explicit Cast selector and restarts when a route dialog closes; verified on the `android-35` emulator against a real receiver on the network (list, close, reopen at once)
- [x] 8.2 iOS: the connecting state now follows `GCKCastContext.castState` and its change notification, so cancelling the Cast dialog cannot leave the connecting glyph stuck
- [x] 8.3 Patrol: the events flow pressed back once on Chrome's error page and hung; it now presses back until the Custom Tab is gone (at most three times)

## Workflow follow-up

- On archive, add the proposal's "Legacy behaviour not reproduced" items to "Intentional deltas from the legacy app" in `openspec/specs/media-player/spec.md`.
- The dark theme from the plan's slice 9 row stays open as its own change.
- Archive with `/opsx:archive slice-9-google-cast-airplay` after the PR is merged.
