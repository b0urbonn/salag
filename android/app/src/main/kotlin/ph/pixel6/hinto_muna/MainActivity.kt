package ph.pixel6.hinto_muna

import android.content.ActivityNotFoundException
import android.content.ClipData
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException

class MainActivity : FlutterActivity() {

    private var pendingInitialSharedText: String? = null
    private var sharedTextSink: EventChannel.EventSink? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (savedInstanceState == null) {
            extractSharedText(intent)?.let { shared ->
                pendingInitialSharedText = shared
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val shared = extractSharedText(intent) ?: return
        val sink = sharedTextSink
        if (sink != null) {
            sink.success(shared)
        } else {
            pendingInitialSharedText = shared
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, BRIDGE_CHANNEL).setMethodCallHandler { call, result ->
            handleMethodCall(call, result)
        }

        EventChannel(messenger, SHARED_TEXT_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    sharedTextSink = events
                }

                override fun onCancel(arguments: Any?) {
                    sharedTextSink = null
                }
            },
        )
    }

    private fun handleMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            METHOD_CONSUME_INITIAL_SHARED_TEXT -> {
                val initial = pendingInitialSharedText
                pendingInitialSharedText = null
                result.success(initial)
            }

            METHOD_SHARE_WARNING_CARD_PNG -> {
                val filePath = call.argument<String>("filePath")
                val captionText = call.argument<String>("captionText")
                result.success(shareWarningCardPng(filePath, captionText))
            }

            METHOD_OPEN_DIALER -> {
                val phoneNumber = call.argument<String>("phoneNumber")
                result.success(openDialer(phoneNumber))
            }

            METHOD_OPEN_EXTERNAL_URL -> {
                val url = call.argument<String>("url")
                result.success(openExternalUrl(url))
            }

            else -> result.notImplemented()
        }
    }

    private fun extractSharedText(intent: Intent?): String? {
        if (intent == null) return null
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) {
            return null
        }
        if (intent.action != Intent.ACTION_SEND) return null

        val mimeType = intent.type?.lowercase() ?: return null
        if (!mimeType.startsWith("text/")) return null

        val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)?.trim().orEmpty()
        var body = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim().orEmpty()

        if (body.isEmpty()) {
            val clip = intent.clipData
            if (clip != null && clip.itemCount > 0) {
                body = clip.getItemAt(0).coerceToText(this)?.toString()?.trim().orEmpty()
            }
        }

        return when {
            subject.isEmpty() && body.isEmpty() -> null
            subject.isEmpty() -> body
            body.isEmpty() -> subject
            body.contains(subject, ignoreCase = true) -> body
            subject.contains(body, ignoreCase = true) -> subject
            else -> "$subject\n\n$body"
        }
    }

    private fun shareWarningCardPng(filePath: String?, captionText: String?): Boolean {
        if (filePath.isNullOrBlank()) return false

        return try {
            val cardsDir = File(cacheDir, WARNING_CARDS_DIR).canonicalFile
            val imageFile = File(filePath).canonicalFile
            val allowedPrefix = cardsDir.path + File.separator
            if (!imageFile.path.startsWith(allowedPrefix)) return false
            if (!imageFile.exists() || !imageFile.isFile || imageFile.length() <= 0L) {
                return false
            }

            val authority = "${applicationContext.packageName}.fileprovider"
            val contentUri = FileProvider.getUriForFile(this, authority, imageFile)

            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, contentUri)
                if (!captionText.isNullOrBlank()) {
                    putExtra(Intent.EXTRA_TEXT, captionText)
                }
                clipData = ClipData.newRawUri(WARNING_CARD_CLIP_LABEL, contentUri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val chooser = Intent.createChooser(shareIntent, SHARE_CHOOSER_TITLE).apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(chooser)
            true
        } catch (_: IOException) {
            false
        } catch (_: IllegalArgumentException) {
            false
        } catch (_: SecurityException) {
            false
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    private fun openDialer(phoneNumber: String?): Boolean {
        if (phoneNumber.isNullOrBlank()) return false
        val sanitized = phoneNumber.replace(Regex("[^0-9+*#]"), "")
        if (sanitized.isEmpty() || sanitized.length > MAX_PHONE_LENGTH) return false

        return try {
            val encodedTel = sanitized.replace("#", Uri.encode("#"))
            val dialIntent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:$encodedTel"))
            startActivity(dialIntent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }
    }

    private fun openExternalUrl(url: String?): Boolean {
        val trimmed = url?.trim() ?: return false
        if (trimmed.isEmpty()) return false

        val uri = try {
            Uri.parse(trimmed)
        } catch (_: Exception) {
            return false
        }

        val scheme = uri.scheme?.lowercase() ?: return false
        val isAllowed = when (scheme) {
            "https" -> !uri.host.isNullOrBlank()
            "mailto" -> !uri.schemeSpecificPart.isNullOrBlank()
            else -> false
        }
        if (!isAllowed) return false

        return try {
            val viewIntent = Intent(Intent.ACTION_VIEW, uri)
            startActivity(viewIntent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        } catch (_: SecurityException) {
            false
        }
    }

    companion object {
        private const val BRIDGE_CHANNEL = "ph.pixel6.hinto_muna/bridge"
        private const val SHARED_TEXT_CHANNEL = "ph.pixel6.hinto_muna/shared_text"

        private const val METHOD_CONSUME_INITIAL_SHARED_TEXT = "consumeInitialSharedText"
        private const val METHOD_SHARE_WARNING_CARD_PNG = "shareWarningCardPng"
        private const val METHOD_OPEN_DIALER = "openDialer"
        private const val METHOD_OPEN_EXTERNAL_URL = "openExternalUrl"

        private const val WARNING_CARDS_DIR = "warning_cards"
        private const val WARNING_CARD_CLIP_LABEL = "Hinto Muna Warning Card"
        private const val SHARE_CHOOSER_TITLE = "I-share ang Warning Card"
        private const val MAX_PHONE_LENGTH = 32
    }
}
