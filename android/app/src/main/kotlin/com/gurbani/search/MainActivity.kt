package com.gurbani.search

import android.content.Context
import android.content.Intent
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.speech.RecognitionSupport
import android.speech.RecognitionSupportCallback
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

/**
 * Offline voice-search support (channel "gurbani/offline_speech").
 *
 *  isOnline           -> Boolean: validated internet connection available
 *  status(language)   -> Map: onDeviceAvailable / supported / installed / pending (null = unknown, Android < 13)
 *  download(language) -> Boolean: asks Google's on-device recognizer to download the language (Android 13+)
 */
class MainActivity : FlutterActivity() {
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "gurbani/offline_speech")
            .setMethodCallHandler { call, result ->
                val language = call.argument<String>("language") ?: "pa-IN"
                when (call.method) {
                    "isOnline" -> result.success(isOnline())
                    "status" -> status(language, result)
                    "download" -> download(language, result)
                    else -> result.notImplemented()
                }
            }
    }

    private fun isOnline(): Boolean {
        val cm = getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
        val caps = cm.getNetworkCapabilities(cm.activeNetwork) ?: return false
        return caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
            caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED)
    }

    private fun recognizerIntent(language: String) = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
        putExtra(RecognizerIntent.EXTRA_LANGUAGE, language)
        putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
    }

    private fun matches(list: List<String>, language: String): Boolean {
        val base = language.substringBefore('-').substringBefore('_').lowercase()
        return list.any { it.lowercase().replace('_', '-').substringBefore('-') == base }
    }

    private fun status(language: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.S) {
            result.success(mapOf("onDeviceAvailable" to false))
            return
        }
        val onDevice = SpeechRecognizer.isOnDeviceRecognitionAvailable(this)
        if (!onDevice || Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU) {
            // Android 12: on-device recognizer may exist, but language support can't be queried.
            result.success(mapOf("onDeviceAvailable" to onDevice))
            return
        }
        main.post {
            val recognizer = SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
            var answered = false
            fun reply(value: Map<String, Any?>) = main.post {
                if (answered) return@post
                answered = true
                recognizer.destroy()
                result.success(value)
            }
            recognizer.checkRecognitionSupport(
                recognizerIntent(language),
                { command -> main.post(command) },
                object : RecognitionSupportCallback {
                    override fun onSupportResult(support: RecognitionSupport) {
                        reply(
                            mapOf(
                                "onDeviceAvailable" to true,
                                "supported" to (matches(support.supportedOnDeviceLanguages, language) ||
                                    matches(support.installedOnDeviceLanguages, language)),
                                "installed" to matches(support.installedOnDeviceLanguages, language),
                                "pending" to matches(support.pendingOnDeviceLanguages, language),
                                // Full lists, for diagnostics.
                                "installedList" to support.installedOnDeviceLanguages,
                                "pendingList" to support.pendingOnDeviceLanguages,
                                "supportedList" to support.supportedOnDeviceLanguages,
                            )
                        )
                    }

                    override fun onError(error: Int) {
                        reply(mapOf("onDeviceAvailable" to true, "error" to error))
                    }
                },
            )
            // Never leave Flutter waiting if the service does not answer.
            main.postDelayed({ reply(mapOf("onDeviceAvailable" to true, "error" to -1)) }, 5000)
        }
    }

    private fun download(language: String, result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.TIRAMISU ||
            !SpeechRecognizer.isOnDeviceRecognitionAvailable(this)
        ) {
            result.success(false)
            return
        }
        main.post {
            try {
                val recognizer = SpeechRecognizer.createOnDeviceSpeechRecognizer(this)
                recognizer.triggerModelDownload(recognizerIntent(language))
                // Give the service time to register the request before releasing the recognizer.
                main.postDelayed({ recognizer.destroy() }, 3000)
                result.success(true)
            } catch (e: Exception) {
                result.success(false)
            }
        }
    }
}
