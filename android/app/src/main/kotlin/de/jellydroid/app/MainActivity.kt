package de.jellydroid.app

import android.content.res.Configuration
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var player: PlayerBridge? = null

    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        player = PlayerBridge(this, engine)
    }

    override fun cleanUpFlutterEngine(engine: FlutterEngine) {
        player?.destroy()
        player = null
        super.cleanUpFlutterEngine(engine)
    }

    override fun onUserLeaveHint() {
        super.onUserLeaveHint()
        player?.leaving()
    }

    override fun onPictureInPictureModeChanged(on: Boolean, config: Configuration) {
        super.onPictureInPictureModeChanged(on, config)
        player?.pipChanged(on)
    }

    override fun onStop() {
        super.onStop()
        player?.stopped()
    }
}
