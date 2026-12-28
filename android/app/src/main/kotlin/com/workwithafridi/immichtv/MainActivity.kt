package com.workwithafridi.immichtv

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.provider.Settings
import android.speech.RecognizerIntent
import android.view.View
import android.view.ViewGroup
import android.webkit.WebView
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    /** The Dart call waiting for the speech recognizer to return. */
    private var pendingVoiceResult: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        MethodChannel(messenger, "immichtv/system_screensaver")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openSettings" -> result.success(openScreensaverSettings())
                    else -> result.notImplemented()
                }
            }
        MethodChannel(messenger, "immichtv/web_page")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "focus" -> result.success(focusWebView(window.decorView))
                    else -> result.notImplemented()
                }
            }
        MethodChannel(messenger, "immichtv/voice_input")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "isAvailable" -> result.success(recognizerIntent().resolveActivity(packageManager) != null)
                    "listen" -> listen(call.argument<String>("prompt"), result)
                    else -> result.notImplemented()
                }
            }
    }

    /**
     * Gives the in-app sign-in page Android focus, so the remote's arrows and
     * OK move between its fields. Flutter can't do this for an embedded view
     * without a touch, which a TV never sends.
     */
    private fun focusWebView(view: View): Boolean {
        if (view is WebView) return view.requestFocus()
        if (view is ViewGroup) {
            for (i in 0 until view.childCount) {
                if (focusWebView(view.getChildAt(i))) return true
            }
        }
        return false
    }

    /** Some TVs hide the screensaver picker; report false instead of failing. */
    private fun openScreensaverSettings(): Boolean = try {
        startActivity(Intent(Settings.ACTION_DREAM_SETTINGS))
        true
    } catch (_: ActivityNotFoundException) {
        false
    } catch (_: SecurityException) {
        false
    }

    private fun recognizerIntent(prompt: String? = null): Intent =
        Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
            putExtra(
                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                RecognizerIntent.LANGUAGE_MODEL_WEB_SEARCH,
            )
            putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            if (prompt != null) putExtra(RecognizerIntent.EXTRA_PROMPT, prompt)
        }

    /**
     * Hands off to the system recognizer, which owns the microphone and its
     * permission; the app records nothing itself. Resolves with the text, or
     * null when cancelled or unavailable.
     */
    private fun listen(prompt: String?, result: MethodChannel.Result) {
        pendingVoiceResult?.success(null)
        pendingVoiceResult = result
        try {
            @Suppress("DEPRECATION")
            startActivityForResult(recognizerIntent(prompt), VOICE_REQUEST)
        } catch (_: ActivityNotFoundException) {
            pendingVoiceResult = null
            result.success(null)
        } catch (_: SecurityException) {
            pendingVoiceResult = null
            result.success(null)
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == VOICE_REQUEST) {
            val text = if (resultCode == Activity.RESULT_OK) {
                data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
            } else {
                null
            }
            pendingVoiceResult?.success(text)
            pendingVoiceResult = null
            return
        }
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    private companion object {
        const val VOICE_REQUEST = 0x766f
    }
}
