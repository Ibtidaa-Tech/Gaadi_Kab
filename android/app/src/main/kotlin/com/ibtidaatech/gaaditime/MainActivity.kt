package com.ibtidaatech.gaaditime

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Build
import android.speech.RecognizerIntent
import android.speech.tts.TextToSpeech
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.Locale
import java.util.TimeZone

class MainActivity : FlutterActivity() {
    private var speech: TextToSpeech? = null
    private var speechReady = false
    private var waiting: Pair<String, String>? = null
    private var heard: MethodChannel.Result? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        UpdateChannel.register(this, messenger)
        MethodChannel(messenger, "com.ibtidaatech.gaaditime/native").setMethodCallHandler { call, result ->
            when (call.method) {
                "zone" -> result.success(TimeZone.getDefault().id)
                "folder" -> result.success(filesDir.absolutePath)
                "version" -> result.success(version())
                "speak" -> {
                    speak(call.argument<String>("text") ?: "", call.argument<String>("lang") ?: "en-IN")
                    result.success(null)
                }
                "hush" -> {
                    speech?.stop()
                    result.success(null)
                }
                "listen" -> listen(call.argument<String>("prompt"), call.argument<String>("lang") ?: "en-IN", result)
                else -> result.notImplemented()
            }
        }
    }

    @Suppress("DEPRECATION")
    private fun version(): String {
        val info = packageManager.getPackageInfo(packageName, 0)
        val code = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) info.longVersionCode else info.versionCode.toLong()
        return "${info.versionName} ($code)"
    }

    // ------------------------------------------------------------ read aloud

    private fun speak(text: String, lang: String) {
        val engine = speech
        if (engine == null) {
            // The speech engine takes a moment to start; say this once it is up.
            waiting = Pair(text, lang)
            speech = TextToSpeech(applicationContext) { status ->
                speechReady = status == TextToSpeech.SUCCESS
                val first = waiting
                waiting = null
                if (speechReady && first != null) speak(first.first, first.second)
            }
        } else if (speechReady) {
            val locale = Locale.forLanguageTag(lang)
            if (engine.isLanguageAvailable(locale) >= TextToSpeech.LANG_AVAILABLE) {
                engine.language = locale
            }
            engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, "say")
        }
    }

    // ----------------------------------------------------------------- voice
    // The phone's own "speak now" box listens. This app never opens the
    // microphone, so it needs no permission for it.

    @Suppress("DEPRECATION")
    private fun listen(prompt: String?, lang: String, result: MethodChannel.Result) {
        heard?.success(null)
        heard = result
        val ask = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
            .putExtra(RecognizerIntent.EXTRA_LANGUAGE, lang)
            .putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 1)
            .putExtra(RecognizerIntent.EXTRA_PROMPT, prompt)
        try {
            startActivityForResult(ask, LISTEN)
        } catch (_: ActivityNotFoundException) {
            heard = null
            result.success(null)
        }
    }

    @Deprecated("Flutter's activity still reports results this way")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode == LISTEN) {
            val words = if (resultCode == Activity.RESULT_OK) {
                data?.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)?.firstOrNull()
            } else {
                null
            }
            heard?.success(words)
            heard = null
            return
        }
        @Suppress("DEPRECATION")
        super.onActivityResult(requestCode, resultCode, data)
    }

    override fun onDestroy() {
        speech?.shutdown()
        speech = null
        super.onDestroy()
    }

    private companion object {
        const val LISTEN = 7101
    }
}
