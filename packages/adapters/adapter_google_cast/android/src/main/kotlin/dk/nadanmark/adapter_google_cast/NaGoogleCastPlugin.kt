package dk.nadanmark.adapter_google_cast

import android.app.Activity
import android.os.Handler
import android.os.Looper
import android.util.Log
import android.view.ContextThemeWrapper
import androidx.core.content.ContextCompat
import androidx.mediarouter.app.MediaRouteChooserDialog
import androidx.mediarouter.app.MediaRouteControllerDialog
import androidx.mediarouter.media.MediaRouteSelector
import androidx.mediarouter.media.MediaRouter
import com.google.android.gms.cast.CastMediaControlIntent
import com.google.android.gms.cast.MediaInfo
import com.google.android.gms.cast.MediaLoadRequestData
import com.google.android.gms.cast.MediaMetadata
import com.google.android.gms.cast.MediaSeekOptions
import com.google.android.gms.cast.framework.CastContext
import com.google.android.gms.cast.framework.CastSession
import com.google.android.gms.cast.framework.CastState
import com.google.android.gms.cast.framework.CastStateListener
import com.google.android.gms.cast.framework.SessionManagerListener
import com.google.android.gms.cast.framework.media.RemoteMediaClient
import com.google.android.gms.common.ConnectionResult
import com.google.android.gms.common.GoogleApiAvailability
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding

class NaGoogleCastPlugin : FlutterPlugin, ActivityAware, GoogleCastHostApi {

    private var sink: PigeonEventSink<GoogleCastEventMessage>? = null
    private var activity: Activity? = null
    private val main = Handler(Looper.getMainLooper())

    private var castContext: CastContext? = null
    private var initializing = false
    private val pendingStarts = mutableListOf<(Result<SessionStateMessage>) -> Unit>()
    private var remoteMediaClient: RemoteMediaClient? = null
    private var routerCallbackRegistered = false

    private val streamHandler = object : GoogleCastEventsStreamHandler() {
        override fun onListen(p0: Any?, sink: PigeonEventSink<GoogleCastEventMessage>) {
            this@NaGoogleCastPlugin.sink = sink
            if (castContext != null) {
                emitSessionState()
            }
        }

        override fun onCancel(p0: Any?) {
            this@NaGoogleCastPlugin.sink = null
        }
    }

    private val mediaCallback = object : RemoteMediaClient.Callback() {
        override fun onStatusUpdated() = emitMediaStatus()
        override fun onMetadataUpdated() = emitMediaStatus()
    }

    private val routerCallback = object : MediaRouter.Callback() {
        override fun onRouteAdded(router: MediaRouter, route: MediaRouter.RouteInfo) = emitSessionState()
        override fun onRouteRemoved(router: MediaRouter, route: MediaRouter.RouteInfo) = emitSessionState()
        override fun onRouteChanged(router: MediaRouter, route: MediaRouter.RouteInfo) = emitSessionState()
    }

    private val castStateListener = CastStateListener { emitSessionState() }

    private val sessionListener = object : SessionManagerListener<CastSession> {
        override fun onSessionStarting(session: CastSession) = emitSessionState()
        override fun onSessionStarted(session: CastSession, sessionId: String) = attach(session)
        override fun onSessionStartFailed(session: CastSession, error: Int) = detach()
        override fun onSessionEnding(session: CastSession) = emitSessionState()
        override fun onSessionEnded(session: CastSession, error: Int) = detach()
        override fun onSessionResuming(session: CastSession, sessionId: String) = emitSessionState()
        override fun onSessionResumed(session: CastSession, wasSuspended: Boolean) = attach(session)
        override fun onSessionResumeFailed(session: CastSession, error: Int) = detach()
        override fun onSessionSuspended(session: CastSession, reason: Int) = emitSessionState()
    }

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        GoogleCastHostApi.setUp(binding.binaryMessenger, this)
        GoogleCastEventsStreamHandler.register(binding.binaryMessenger, streamHandler)
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        GoogleCastHostApi.setUp(binding.binaryMessenger, null)
        sink = null
    }

    override fun onAttachedToActivity(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivityForConfigChanges() {
        activity = null
    }

    override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
        activity = binding.activity
    }

    override fun onDetachedFromActivity() {
        teardown()
        activity = null
    }

    override fun start(callback: (Result<SessionStateMessage>) -> Unit) {
        if (castContext != null) {
            callback(Result.success(currentSessionState()))
            return
        }
        pendingStarts.add(callback)
        if (initializing) {
            return
        }
        initializing = true
        val host = activity
        if (host == null) {
            finishStart(null)
            return
        }
        val availability = GoogleApiAvailability.getInstance().isGooglePlayServicesAvailable(host)
        if (availability != ConnectionResult.SUCCESS) {
            Log.w(TAG, "Google Play Services unavailable ($availability); Google Cast disabled")
            finishStart(null)
            return
        }
        try {
            CastContext.getSharedInstance(host, ContextCompat.getMainExecutor(host))
                .addOnSuccessListener { context -> finishStart(context) }
                .addOnFailureListener { error ->
                    Log.e(TAG, "CastContext init failed", error)
                    finishStart(null)
                }
        } catch (error: Exception) {
            Log.e(TAG, "CastContext init threw", error)
            finishStart(null)
        }
    }

    override fun choose() {
        val context = castContext
        val host = activity
        if (context == null || host == null) {
            throw FlutterError("unavailable", "Google Cast is not available on this device", null)
        }
        val themed = ContextThemeWrapper(host, androidx.appcompat.R.style.Theme_AppCompat_Light_NoActionBar)
        val dialog = if (context.sessionManager.currentCastSession?.isConnected == true) {
            MediaRouteControllerDialog(themed)
        } else {
            MediaRouteChooserDialog(themed).apply { routeSelector = selector(host) }
        }
        dialog.setOnDismissListener {
            restartDiscovery()
            emitSessionState()
        }
        dialog.show()
    }

    override fun load(request: LoadRequestMessage, callback: (Result<Unit>) -> Unit) {
        val client = remoteMediaClient
        if (client == null) {
            callback(Result.failure(FlutterError("session", "No Google Cast session", null)))
            return
        }
        val metadata = MediaMetadata(MediaMetadata.MEDIA_TYPE_MUSIC_TRACK).apply {
            putString(MediaMetadata.KEY_TITLE, request.title)
            putString(MediaMetadata.KEY_ARTIST, request.artist)
        }
        val info = MediaInfo.Builder(request.url)
            .setStreamType(MediaInfo.STREAM_TYPE_BUFFERED)
            .setContentType(request.contentType)
            .setMetadata(metadata)
            .apply {
                if (request.durationSeconds > 0) setStreamDuration((request.durationSeconds * 1000).toLong())
            }
            .build()
        val load = MediaLoadRequestData.Builder()
            .setMediaInfo(info)
            .setAutoplay(request.autoplay)
            .setCurrentTime((request.positionSeconds.coerceAtLeast(0.0) * 1000).toLong())
            .build()
        try {
            client.load(load).setResultCallback { loaded ->
                if (loaded.status.isSuccess) {
                    callback(Result.success(Unit))
                } else {
                    val message = "Load failed: ${loaded.status.statusCode} ${loaded.status.statusMessage ?: ""}".trim()
                    callback(Result.failure(FlutterError("load", message, null)))
                }
            }
        } catch (error: Exception) {
            callback(Result.failure(FlutterError("load", error.message ?: "Load failed", null)))
        }
    }

    override fun play() = withMedia { it.play() }

    override fun pause() = withMedia { it.pause() }

    override fun seek(seconds: Double) = withMedia {
        it.seek(MediaSeekOptions.Builder().setPosition((seconds.coerceAtLeast(0.0) * 1000).toLong()).build())
    }

    override fun position(): Double? = remoteMediaClient?.let { it.approximateStreamPosition / 1000.0 }

    private fun withMedia(block: (RemoteMediaClient) -> Unit) {
        val client = remoteMediaClient ?: throw FlutterError("session", "No Google Cast session", null)
        block(client)
    }

    private fun finishStart(context: CastContext?) {
        initializing = false
        if (context != null) {
            castContext = context
            context.addCastStateListener(castStateListener)
            context.sessionManager.addSessionManagerListener(sessionListener, CastSession::class.java)
            context.sessionManager.currentCastSession?.let { if (it.isConnected) attach(it) }
            startDiscovery(context)
        }
        val state = currentSessionState()
        pendingStarts.forEach { it(Result.success(state)) }
        pendingStarts.clear()
        emitSessionState()
    }

    private fun selector(host: Activity): MediaRouteSelector =
        MediaRouteSelector.Builder()
            .addControlCategory(
                CastMediaControlIntent.categoryForCast(GoogleCastOptionsProvider.receiverAppId(host))
            )
            .build()

    private fun startDiscovery(context: CastContext) {
        val host = activity ?: return
        if (routerCallbackRegistered) {
            return
        }
        MediaRouter.getInstance(host)
            .addCallback(selector(host), routerCallback, MediaRouter.CALLBACK_FLAG_REQUEST_DISCOVERY)
        routerCallbackRegistered = true
    }

    private fun restartDiscovery() {
        val host = activity ?: return
        val context = castContext ?: return
        if (routerCallbackRegistered) {
            MediaRouter.getInstance(host).removeCallback(routerCallback)
            routerCallbackRegistered = false
        }
        startDiscovery(context)
    }

    private fun castRouteCount(): Int {
        val host = activity ?: return 0
        if (castContext == null) return 0
        val selector = selector(host)
        return MediaRouter.getInstance(host).routes.count { !it.isDefault && it.matchesSelector(selector) }
    }

    private fun attach(session: CastSession) {
        val client = session.remoteMediaClient
        if (client !== remoteMediaClient) {
            remoteMediaClient?.unregisterCallback(mediaCallback)
            remoteMediaClient = client
            client?.registerCallback(mediaCallback)
        }
        emitSessionState()
        emitMediaStatus()
    }

    private fun detach() {
        remoteMediaClient?.unregisterCallback(mediaCallback)
        remoteMediaClient = null
        emitSessionState()
    }

    private fun teardown() {
        remoteMediaClient?.unregisterCallback(mediaCallback)
        remoteMediaClient = null
        val host = activity
        if (routerCallbackRegistered && host != null) {
            MediaRouter.getInstance(host).removeCallback(routerCallback)
        }
        routerCallbackRegistered = false
        castContext?.let {
            it.removeCastStateListener(castStateListener)
            it.sessionManager.removeSessionManagerListener(sessionListener, CastSession::class.java)
        }
        castContext = null
    }

    private fun currentSessionState(): SessionStateMessage {
        val context = castContext
        val state = context?.castState ?: CastState.NO_DEVICES_AVAILABLE
        val session = context?.sessionManager?.currentCastSession
        val connected = state == CastState.CONNECTED && session?.isConnected == true
        return GoogleCastEvents.sessionState(
            available = context != null && (state != CastState.NO_DEVICES_AVAILABLE || castRouteCount() > 0),
            connected = connected,
            connecting = state == CastState.CONNECTING,
            deviceName = if (connected) session?.castDevice?.friendlyName else null
        )
    }

    private fun emitSessionState() = emit(SessionChangedMessage(currentSessionState()))

    private fun emitMediaStatus() {
        val client = remoteMediaClient ?: return
        emit(
            MediaStatusChangedMessage(
                GoogleCastEvents.mediaStatus(
                    client.mediaStatus,
                    client.approximateStreamPosition / 1000.0,
                    client.streamDuration / 1000.0
                )
            )
        )
    }

    private fun emit(payload: GoogleCastEventMessage) {
        main.post { sink?.success(payload) }
    }

    companion object {
        private const val TAG = "NaGoogleCast"
    }
}
