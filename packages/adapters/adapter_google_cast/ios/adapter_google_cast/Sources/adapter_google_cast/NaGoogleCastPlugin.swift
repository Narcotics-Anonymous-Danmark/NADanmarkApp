import Flutter
import Foundation
import GoogleCast

private final class GoogleCastEvents: GoogleCastEventsStreamHandler {
    var sink: PigeonEventSink<GoogleCastEventMessage>?
    var onFirstListen: () -> Void = {}

    override func onListen(withArguments arguments: Any?, sink: PigeonEventSink<GoogleCastEventMessage>) {
        self.sink = sink
        onFirstListen()
    }

    override func onCancel(withArguments arguments: Any?) {
        sink = nil
    }
}

public class NaGoogleCastPlugin: NSObject, FlutterPlugin, GoogleCastHostApi,
    GCKSessionManagerListener, GCKRemoteMediaClientListener, GCKRequestDelegate {

    private let events = GoogleCastEvents()
    private var initialized = false
    private var remoteMediaClient: GCKRemoteMediaClient?
    private var loadCompletions: [Int: (Result<Void, Error>) -> Void] = [:]

    private var castContext: GCKCastContext? {
        return GCKCastContext.isSharedInstanceInitialized() ? GCKCastContext.sharedInstance() : nil
    }

    public static func register(with registrar: FlutterPluginRegistrar) {
        let instance = NaGoogleCastPlugin()
        instance.events.onFirstListen = { [weak instance] in
            if instance?.initialized == true {
                instance?.emitSessionState()
            }
        }
        GoogleCastHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
        GoogleCastEventsStreamHandler.register(with: registrar.messenger(), streamHandler: instance.events)
    }

    func start(completion: @escaping (Result<SessionStateMessage, Error>) -> Void) {
        if !initialized {
            if !GCKCastContext.isSharedInstanceInitialized() {
                let criteria = GCKDiscoveryCriteria(applicationID: receiverAppId())
                let options = GCKCastOptions(discoveryCriteria: criteria)
                options.physicalVolumeButtonsWillControlDeviceVolume = true
                options.startDiscoveryAfterFirstTapOnCastButton = true
                options.suspendSessionsWhenBackgrounded = false
                options.stopReceiverApplicationWhenEndingSession = true
                GCKCastContext.setSharedInstanceWith(options)
            }
            let context = GCKCastContext.sharedInstance()
            context.sessionManager.add(self)
            NotificationCenter.default.addObserver(
                self,
                selector: #selector(castStateChanged(_:)),
                name: NSNotification.Name.gckCastStateDidChange,
                object: context
            )
            if let session = context.sessionManager.currentCastSession,
               session.connectionState == .connected {
                attach(session)
            }
            initialized = true
        }
        completion(.success(sessionState()))
        emitSessionState()
    }

    func choose() throws {
        guard let context = castContext else {
            throw PigeonError(code: "unavailable", message: "Google Cast is not started", details: nil)
        }
        context.discoveryManager.startDiscovery()
        context.presentCastDialog()
    }

    func load(request: LoadRequestMessage, completion: @escaping (Result<Void, Error>) -> Void) {
        guard let client = remoteMediaClient else {
            completion(.failure(PigeonError(code: "session", message: "No Google Cast session", details: nil)))
            return
        }
        guard let url = URL(string: request.url) else {
            completion(.failure(PigeonError(code: "load", message: "load requires a url", details: nil)))
            return
        }

        let metadata = GCKMediaMetadata(metadataType: .musicTrack)
        metadata.setString(request.title, forKey: kGCKMetadataKeyTitle)
        metadata.setString(request.artist, forKey: kGCKMetadataKeyArtist)

        let builder = GCKMediaInformationBuilder(contentURL: url)
        builder.streamType = .buffered
        builder.contentType = request.contentType
        builder.metadata = metadata
        if request.durationSeconds > 0 {
            builder.streamDuration = request.durationSeconds
        }

        let options = GCKMediaLoadOptions()
        options.autoplay = request.autoplay
        options.playPosition = max(0, request.positionSeconds)

        let loading = client.loadMedia(builder.build(), with: options)
        loading.delegate = self
        loadCompletions[loading.requestID] = completion
    }

    func play() throws {
        try withMedia { $0.play() }
    }

    func pause() throws {
        try withMedia { $0.pause() }
    }

    func seek(seconds: Double) throws {
        try withMedia { client in
            let options = GCKMediaSeekOptions()
            options.interval = max(0, seconds)
            client.seek(with: options)
        }
    }

    func position() throws -> Double? {
        guard let client = remoteMediaClient else { return nil }
        return max(0, client.approximateStreamPosition())
    }

    @objc private func castStateChanged(_ notification: Notification) {
        emitSessionState()
    }

    public func sessionManager(_ sessionManager: GCKSessionManager, willStart session: GCKCastSession) { emitSessionState() }
    public func sessionManager(_ sessionManager: GCKSessionManager, didStart session: GCKCastSession) { attach(session) }
    public func sessionManager(_ sessionManager: GCKSessionManager, didFailToStart session: GCKCastSession, withError error: Error) { detach() }
    public func sessionManager(_ sessionManager: GCKSessionManager, willEnd session: GCKCastSession) { emitSessionState() }
    public func sessionManager(_ sessionManager: GCKSessionManager, didEnd session: GCKCastSession, withError error: Error?) { detach() }
    public func sessionManager(_ sessionManager: GCKSessionManager, willResumeCastSession session: GCKCastSession) { emitSessionState() }
    public func sessionManager(_ sessionManager: GCKSessionManager, didResumeCastSession session: GCKCastSession) { attach(session) }
    public func sessionManager(_ sessionManager: GCKSessionManager, didSuspend session: GCKCastSession, with reason: GCKConnectionSuspendReason) { emitSessionState() }

    public func remoteMediaClient(_ client: GCKRemoteMediaClient, didUpdate mediaStatus: GCKMediaStatus?) {
        emitMediaStatus()
    }

    public func remoteMediaClient(_ client: GCKRemoteMediaClient, didUpdate mediaMetadata: GCKMediaMetadata?) {
        emitMediaStatus()
    }

    public func requestDidComplete(_ request: GCKRequest) {
        loadCompletions.removeValue(forKey: request.requestID)?(.success(()))
    }

    public func request(_ request: GCKRequest, didFailWithError error: GCKError) {
        loadCompletions.removeValue(forKey: request.requestID)?(
            .failure(PigeonError(code: "load", message: "Load failed: \(error.localizedDescription)", details: nil))
        )
    }

    public func request(_ request: GCKRequest, didAbortWith abortReason: GCKRequestAbortReason) {
        loadCompletions.removeValue(forKey: request.requestID)?(
            .failure(PigeonError(code: "load", message: "Load aborted (\(abortReason.rawValue))", details: nil))
        )
    }

    private func attach(_ session: GCKCastSession) {
        let client = session.remoteMediaClient
        if client !== remoteMediaClient {
            remoteMediaClient?.remove(self)
            remoteMediaClient = client
            client?.add(self)
        }
        emitSessionState()
        emitMediaStatus()
    }

    private func detach() {
        remoteMediaClient?.remove(self)
        remoteMediaClient = nil
        emitSessionState()
    }

    private func withMedia(_ block: (GCKRemoteMediaClient) -> Void) throws {
        guard let client = remoteMediaClient else {
            throw PigeonError(code: "session", message: "No Google Cast session", details: nil)
        }
        block(client)
    }

    private func sessionState() -> SessionStateMessage {
        let state = castContext?.castState ?? .noDevicesAvailable
        let connected = state == .connected
        return SessionStateMessage(
            available: initialized,
            connected: connected,
            connecting: state == .connecting,
            deviceName: connected ? castContext?.sessionManager.currentCastSession?.device.friendlyName : nil
        )
    }

    private func emitSessionState() {
        events.sink?.success(SessionChangedMessage(session: sessionState()))
    }

    private func emitMediaStatus() {
        guard let client = remoteMediaClient else { return }
        let status = client.mediaStatus
        let playerState = status?.playerState ?? .unknown
        let idleReason = playerState == .idle
            ? Self.idleReason(status?.idleReason ?? GCKMediaPlayerIdleReason.none)
            : ReceiverIdleReasonMessage.none
        events.sink?.success(MediaStatusChangedMessage(status: MediaStatusMessage(
            playerState: Self.playerState(playerState),
            idleReason: idleReason,
            positionSeconds: max(0, client.approximateStreamPosition()),
            durationSeconds: max(0, status?.mediaInformation?.streamDuration ?? 0)
        )))
    }

    private func receiverAppId() -> String {
        if let id = Bundle.main.object(forInfoDictionaryKey: "NaGoogleCastReceiverAppId") as? String,
           !id.trimmingCharacters(in: .whitespaces).isEmpty {
            return id.trimmingCharacters(in: .whitespaces)
        }
        return kGCKDefaultMediaReceiverApplicationID
    }

    private static func playerState(_ state: GCKMediaPlayerState) -> ReceiverPlayerStateMessage {
        switch state {
        case .idle: return .idle
        case .playing: return .playing
        case .paused: return .paused
        case .buffering: return .buffering
        case .loading: return .loading
        default: return .unknown
        }
    }

    private static func idleReason(_ reason: GCKMediaPlayerIdleReason) -> ReceiverIdleReasonMessage {
        switch reason {
        case .finished: return .finished
        case .cancelled: return .cancelled
        case .interrupted: return .interrupted
        case .error: return .error
        default: return ReceiverIdleReasonMessage.none
        }
    }
}
