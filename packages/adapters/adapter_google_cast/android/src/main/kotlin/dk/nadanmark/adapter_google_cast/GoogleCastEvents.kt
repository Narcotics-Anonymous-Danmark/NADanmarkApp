package dk.nadanmark.adapter_google_cast

import com.google.android.gms.cast.MediaStatus

object GoogleCastEvents {

    fun sessionState(available: Boolean, connected: Boolean, connecting: Boolean, deviceName: String?) =
        SessionStateMessage(
            available = available,
            connected = connected,
            connecting = connecting,
            deviceName = deviceName
        )

    fun mediaStatus(status: MediaStatus?, positionSeconds: Double, durationSeconds: Double) =
        MediaStatusMessage(
            playerState = playerState(status?.playerState ?: MediaStatus.PLAYER_STATE_UNKNOWN),
            idleReason = if (status != null && status.playerState == MediaStatus.PLAYER_STATE_IDLE)
                idleReason(status.idleReason)
            else ReceiverIdleReasonMessage.NONE,
            positionSeconds = positionSeconds.coerceAtLeast(0.0),
            durationSeconds = durationSeconds.coerceAtLeast(0.0)
        )

    private fun playerState(state: Int): ReceiverPlayerStateMessage = when (state) {
        MediaStatus.PLAYER_STATE_IDLE -> ReceiverPlayerStateMessage.IDLE
        MediaStatus.PLAYER_STATE_PLAYING -> ReceiverPlayerStateMessage.PLAYING
        MediaStatus.PLAYER_STATE_PAUSED -> ReceiverPlayerStateMessage.PAUSED
        MediaStatus.PLAYER_STATE_BUFFERING -> ReceiverPlayerStateMessage.BUFFERING
        MediaStatus.PLAYER_STATE_LOADING -> ReceiverPlayerStateMessage.LOADING
        else -> ReceiverPlayerStateMessage.UNKNOWN
    }

    private fun idleReason(reason: Int): ReceiverIdleReasonMessage = when (reason) {
        MediaStatus.IDLE_REASON_FINISHED -> ReceiverIdleReasonMessage.FINISHED
        MediaStatus.IDLE_REASON_CANCELED -> ReceiverIdleReasonMessage.CANCELLED
        MediaStatus.IDLE_REASON_INTERRUPTED -> ReceiverIdleReasonMessage.INTERRUPTED
        MediaStatus.IDLE_REASON_ERROR -> ReceiverIdleReasonMessage.ERROR
        else -> ReceiverIdleReasonMessage.NONE
    }
}
