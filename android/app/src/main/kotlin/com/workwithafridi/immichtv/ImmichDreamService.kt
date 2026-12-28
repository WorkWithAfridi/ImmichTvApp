package com.workwithafridi.immichtv

import android.service.dreams.DreamService
import io.flutter.FlutterInjector
import io.flutter.embedding.android.FlutterView
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor

/**
 * Android TV system screensaver. Runs the Dart `screensaverMain` entry point
 * in its own engine while the app is closed. It is not interactive: any key
 * ends the dream, so the remote never reaches Flutter here.
 */
class ImmichDreamService : DreamService() {
    private var engine: FlutterEngine? = null
    private var flutterView: FlutterView? = null

    override fun onAttachedToWindow() {
        super.onAttachedToWindow()
        isInteractive = false
        isFullscreen = true
        isScreenBright = true

        val loader = FlutterInjector.instance().flutterLoader()
        loader.startInitialization(applicationContext)
        loader.ensureInitializationComplete(applicationContext, null)

        val flutterEngine = FlutterEngine(this)
        flutterEngine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "screensaverMain"),
        )
        val view = FlutterView(this)
        view.attachToFlutterEngine(flutterEngine)
        setContentView(view)
        engine = flutterEngine
        flutterView = view
    }

    override fun onDreamingStarted() {
        super.onDreamingStarted()
        engine?.lifecycleChannel?.appIsResumed()
    }

    override fun onDreamingStopped() {
        engine?.lifecycleChannel?.appIsPaused()
        super.onDreamingStopped()
    }

    override fun onDetachedFromWindow() {
        flutterView?.detachFromFlutterEngine()
        flutterView = null
        engine?.destroy()
        engine = null
        super.onDetachedFromWindow()
    }
}
