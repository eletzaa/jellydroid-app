package de.jellydroid.app

import android.app.Activity
import android.app.PendingIntent
import android.app.PictureInPictureParams
import android.app.RemoteAction
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageManager
import android.graphics.drawable.Icon
import android.media.AudioManager
import android.media.MediaCodecList
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import android.util.Rational
import android.view.SurfaceView
import android.view.View
import android.view.WindowManager
import androidx.annotation.OptIn
import androidx.core.content.ContextCompat
import androidx.media3.common.AudioAttributes
import androidx.media3.common.C
import androidx.media3.common.MediaItem
import androidx.media3.common.MediaMetadata
import androidx.media3.common.MimeTypes
import androidx.media3.common.PlaybackException
import androidx.media3.common.Player
import androidx.media3.common.TrackSelectionOverride
import androidx.media3.common.Tracks
import androidx.media3.common.VideoSize
import androidx.media3.common.util.UnstableApi
import androidx.media3.datasource.DefaultDataSource
import androidx.media3.datasource.DefaultHttpDataSource
import androidx.media3.exoplayer.DefaultRenderersFactory
import androidx.media3.exoplayer.ExoPlayer
import androidx.media3.exoplayer.audio.AudioSink
import androidx.media3.exoplayer.audio.ForwardingAudioSink
import androidx.media3.exoplayer.source.DefaultMediaSourceFactory
import androidx.media3.session.MediaSession
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory

/** Player am Handy: ExoPlayer hinter einem Methodenkanal. Oberfläche und Jellyfin-Sitzung liegen in Dart. */
@OptIn(UnstableApi::class)
class PlayerBridge(private val activity: Activity, engine: FlutterEngine) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler, Player.Listener {
    private val main = Handler(Looper.getMainLooper())
    private val audio = activity.getSystemService(Context.AUDIO_SERVICE) as AudioManager
    private val channel = MethodChannel(engine.dartExecutor.binaryMessenger, "jellydroid/player").also { it.setMethodCallHandler(this) }
    private val events = EventChannel(engine.dartExecutor.binaryMessenger, "jellydroid/player/events").also { it.setStreamHandler(this) }
    private var sink: EventChannel.EventSink? = null
    private var exo: ExoPlayer? = null
    private var session: MediaSession? = null
    private var view: SurfaceView? = null
    private var audioTrack = -1
    private var autoPip = false
    private var inPip = false
    private var aspect = Rational(16, 9)
    @Volatile private var delayUs = 0L

    init {
        engine.platformViewsController.registry.registerViewFactory("jellydroid/video", object : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
            override fun create(context: Context, id: Int, args: Any?): PlatformView {
                val v = SurfaceView(context)
                view = v
                exo?.setVideoSurfaceView(v)
                return object : PlatformView {
                    override fun getView(): View = v
                    override fun dispose() {
                        exo?.clearVideoSurfaceView(v)
                        if (this@PlayerBridge.view === v) this@PlayerBridge.view = null
                    }
                }
            }
        })
    }

    private val tick = object : Runnable {
        override fun run() {
            state()
            main.postDelayed(this, 500)
        }
    }

    private val control = object : BroadcastReceiver() {
        override fun onReceive(c: Context, i: Intent) {
            val p = exo ?: return
            if (p.playWhenReady) p.pause() else p.play()
        }
    }

    override fun onListen(args: Any?, s: EventChannel.EventSink?) { sink = s }
    override fun onCancel(args: Any?) { sink = null }

    private fun build(): ExoPlayer {
        val renderers = object : DefaultRenderersFactory(activity) {
            override fun buildAudioSink(context: Context, enableFloatOutput: Boolean, enableAudioTrackPlaybackParams: Boolean): AudioSink? {
                val s = super.buildAudioSink(context, enableFloatOutput, enableAudioTrackPlaybackParams) ?: return null
                return object : ForwardingAudioSink(s) {
                    override fun getCurrentPositionUs(sourceEnded: Boolean): Long {
                        val p = super.getCurrentPositionUs(sourceEnded)
                        return if (p == AudioSink.CURRENT_POSITION_NOT_SET) p else p - delayUs
                    }
                }
            }
        }.setEnableDecoderFallback(true).setExtensionRendererMode(DefaultRenderersFactory.EXTENSION_RENDERER_MODE_ON)
        val http = DefaultHttpDataSource.Factory().setUserAgent("Jellydroid").setConnectTimeoutMs(10_000).setReadTimeoutMs(25_000).setAllowCrossProtocolRedirects(true)
        return ExoPlayer.Builder(activity, renderers)
            .setMediaSourceFactory(DefaultMediaSourceFactory(DefaultDataSource.Factory(activity, http)))
            .setAudioAttributes(AudioAttributes.Builder().setUsage(C.USAGE_MEDIA).setContentType(C.AUDIO_CONTENT_TYPE_MOVIE).build(), true)
            .setHandleAudioBecomingNoisy(true)
            .build().apply {
                // Text-Untertitel zeichnet Dart, damit Größe und Lage überall gleich sind
                trackSelectionParameters = trackSelectionParameters.buildUpon().setTrackTypeDisabled(C.TRACK_TYPE_TEXT, true).build()
                addListener(this@PlayerBridge)
            }
    }

    private var listening = false

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "caps" -> return result.success(caps())
            "volume" -> return result.success(audio.getStreamVolume(AudioManager.STREAM_MUSIC).toDouble() / audio.getStreamMaxVolume(AudioManager.STREAM_MUSIC))
            "brightness" -> return result.success(brightness())
            "open" -> open(call)
            "play" -> exo?.let { if (it.playbackState == Player.STATE_ENDED) it.seekTo(0); it.play() }
            "pause" -> exo?.pause()
            "seek" -> exo?.seekTo(call.argument<Number>("ms")!!.toLong())
            "speed" -> exo?.setPlaybackSpeed(call.argument<Double>("v")!!.toFloat())
            "delay" -> delayUs = call.argument<Number>("ms")!!.toLong() * 1000
            "audio" -> { audioTrack = call.argument<Int>("n")!!; exo?.let { selectAudio(it.currentTracks) } }
            "setVolume" -> audio.setStreamVolume(AudioManager.STREAM_MUSIC, Math.round(call.argument<Double>("v")!! * audio.getStreamMaxVolume(AudioManager.STREAM_MUSIC)).toInt(), 0)
            "setBrightness" -> activity.window.attributes = activity.window.attributes.apply { screenBrightness = call.argument<Double>("v")!!.toFloat() }
            "autoPip" -> { autoPip = call.argument<Boolean>("on")!!; updatePip() }
            "pip" -> return result.success(enterPip())
            "space" -> android.os.StatFs(activity.filesDir.path).let { return result.success(mapOf("total" to it.totalBytes, "free" to it.availableBytes)) }
            "close" -> close()
            else -> return result.notImplemented()
        }
        result.success(null)
    }

    private fun open(call: MethodCall) {
        val p = exo ?: build().also { exo = it; main.post(tick) }
        view?.let { p.setVideoSurfaceView(it) }
        if (session == null) session = MediaSession.Builder(activity, p).build()
        audioTrack = call.argument<Int>("audio") ?: -1
        val item = MediaItem.Builder().setUri(Uri.parse(call.argument<String>("url")))
            .setMediaMetadata(MediaMetadata.Builder().setTitle(call.argument<String>("title")).setArtist(call.argument<String>("line"))
                .setArtworkUri(call.argument<String>("image")?.let(Uri::parse)).build())
        if (call.argument<Boolean>("hls") == true) item.setMimeType(MimeTypes.APPLICATION_M3U8)
        p.trackSelectionParameters = p.trackSelectionParameters.buildUpon().clearOverridesOfType(C.TRACK_TYPE_AUDIO).build()
        p.setMediaItem(item.build(), call.argument<Number>("start")!!.toLong())
        p.playWhenReady = call.argument<Boolean>("playing") != false
        p.prepare()
        activity.window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        if (!listening) ContextCompat.registerReceiver(activity, control, IntentFilter(TOGGLE), ContextCompat.RECEIVER_NOT_EXPORTED)
        listening = true
        updatePip()
    }

    private fun close() {
        main.removeCallbacks(tick)
        if (listening) runCatching { activity.unregisterReceiver(control) }
        listening = false
        session?.release(); session = null
        exo?.release(); exo = null
        autoPip = false
        updatePip()
        activity.window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        activity.window.attributes = activity.window.attributes.apply { screenBrightness = WindowManager.LayoutParams.BRIGHTNESS_OVERRIDE_NONE }
    }

    fun destroy() {
        close()
        channel.setMethodCallHandler(null)
        events.setStreamHandler(null)
    }

    // ---------- Zustand ----------

    private fun state() {
        val p = exo ?: return
        sink?.success(mapOf("ev" to "state", "pos" to p.currentPosition, "dur" to (p.duration.takeIf { it != C.TIME_UNSET } ?: 0L), "buf" to p.bufferedPosition,
            "playing" to p.playWhenReady, "loading" to (p.playbackState == Player.STATE_BUFFERING)))
    }

    override fun onEvents(player: Player, events: Player.Events) = state()
    override fun onPlaybackStateChanged(s: Int) { if (s == Player.STATE_ENDED) sink?.success(mapOf("ev" to "ended")) }
    override fun onPlayerError(e: PlaybackException) { sink?.success(mapOf("ev" to "error", "text" to e.errorCodeName)) }
    override fun onIsPlayingChanged(on: Boolean) = updatePip()
    override fun onTracksChanged(t: Tracks) = selectAudio(t)
    override fun onVideoSizeChanged(s: VideoSize) {
        if (s.width == 0 || s.height == 0) return
        val w = s.width * s.pixelWidthHeightRatio
        aspect = Rational((w / s.height * 1000).toInt().coerceIn(420, 2380), 1000)
        sink?.success(mapOf("ev" to "size", "aspect" to (w / s.height).toDouble()))
        updatePip()
    }

    /** Tonspur nach ihrem Platz in der Datei wählen. Bei HLS gibt es nur die eine, die der Server schickt. */
    private fun selectAudio(t: Tracks) {
        val p = exo ?: return
        if (audioTrack < 0) return
        val groups = t.groups.filter { it.type == C.TRACK_TYPE_AUDIO }
        val g = groups.getOrNull(audioTrack) ?: return
        if (g.isSelected) return
        p.trackSelectionParameters = p.trackSelectionParameters.buildUpon().setOverrideForType(TrackSelectionOverride(g.mediaTrackGroup, 0)).build()
    }

    private fun brightness(): Double {
        val w = activity.window.attributes.screenBrightness
        if (w >= 0) return w.toDouble()
        return runCatching { Settings.System.getInt(activity.contentResolver, Settings.System.SCREEN_BRIGHTNESS) / 255.0 }.getOrDefault(.5)
    }

    /** Was dieses Handy selbst dekodiert. AC-3, DTS und TrueHD rechnet die mitgelieferte FFmpeg-Erweiterung. */
    private fun caps(): Map<String, Any> {
        val types = runCatching { MediaCodecList(MediaCodecList.REGULAR_CODECS).codecInfos.filter { !it.isEncoder }.flatMap { it.supportedTypes.toList() }.map { it.lowercase() }.toSet() }.getOrDefault(emptySet())
        val video = buildList {
            add("h264")
            if ("video/hevc" in types) add("hevc")
            if ("video/x-vnd.on2.vp9" in types) add("vp9")
            if ("video/av01" in types) add("av1")
            if ("video/x-vnd.on2.vp8" in types) add("vp8")
            if ("video/mpeg2" in types) add("mpeg2video")
        }
        return mapOf("video" to video, "audio" to listOf("aac", "mp3", "mp2", "opus", "flac", "vorbis", "pcm_s16le", "pcm_s24le", "alac", "ac3", "eac3", "dts", "truehd"),
            "pip" to activity.packageManager.hasSystemFeature(PackageManager.FEATURE_PICTURE_IN_PICTURE))
    }

    // ---------- Bild in Bild ----------

    private fun params(): PictureInPictureParams {
        val on = exo?.playWhenReady == true
        val pi = PendingIntent.getBroadcast(activity, 0, Intent(TOGGLE).setPackage(activity.packageName), PendingIntent.FLAG_IMMUTABLE)
        val title = if (on) "Pause" else "Abspielen"
        val b = PictureInPictureParams.Builder().setAspectRatio(aspect)
            .setActions(listOf(RemoteAction(Icon.createWithResource(activity, if (on) android.R.drawable.ic_media_pause else android.R.drawable.ic_media_play), title, title, pi)))
        if (Build.VERSION.SDK_INT >= 31) b.setAutoEnterEnabled(autoPip && on).setSeamlessResizeEnabled(true)
        return b.build()
    }

    private fun updatePip() { runCatching { activity.setPictureInPictureParams(params()) } }
    private fun enterPip() = exo != null && runCatching { activity.enterPictureInPictureMode(params()) }.getOrDefault(false)
    fun leaving() { if (Build.VERSION.SDK_INT < 31 && autoPip && exo?.isPlaying == true) enterPip() }
    fun pipChanged(on: Boolean) { inPip = on; sink?.success(mapOf("ev" to "pip", "on" to on)) }
    /** Ohne Bild in Bild hält der Film an, sobald die App verschwindet. */
    fun stopped() { exo?.pause() }

    private companion object { const val TOGGLE = "de.jellydroid.app.TOGGLE" }
}
