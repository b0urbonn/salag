package ph.pixel6.hinto_muna

import android.Manifest
import android.app.Activity
import android.app.role.RoleManager
import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.Telephony
import android.telephony.SmsManager
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    companion object {
        private const val BRIDGE_CHANNEL = "ph.pixel6.hinto_muna/bridge"
        private const val SHARED_TEXT_CHANNEL = "ph.pixel6.hinto_muna/shared_text"
        private const val SMS_EVENTS_CHANNEL = "ph.pixel6.hinto_muna/sms_events"
        private const val REQ_SMS_PERMISSIONS = 4101
        private const val REQ_DEFAULT_SMS_ROLE = 4102

        private val mainHandler = Handler(Looper.getMainLooper())
        @Volatile
        private var liveSmsEventSink: EventChannel.EventSink? = null

        fun emitLiveSmsEvent(payload: Map<String, Any?>) {
            mainHandler.post {
                liveSmsEventSink?.success(payload)
            }
        }
    }

    private var initialSharedText: String? = null
    private var sharedTextEventSink: EventChannel.EventSink? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingRoleResult: MethodChannel.Result? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        SmsReceiver.ensureNotificationChannels(this)
        handleIncomingIntent(intent, isColdStart = true)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent, isColdStart = false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BRIDGE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "consumeInitialSharedText" -> {
                        val text = initialSharedText
                        initialSharedText = null
                        result.success(text)
                    }
                    "shareWarningCardPng" -> handleShareWarningCardPng(call, result)
                    "openDialer" -> handleOpenDialer(call, result)
                    "openExternalUrl" -> handleOpenExternalUrl(call, result)
                    "getSmsStatus" -> result.success(buildSmsStatusMap())
                    "requestSmsPermissions" -> handleRequestSmsPermissions(result)
                    "requestDefaultSmsRole" -> handleRequestDefaultSmsRole(result)
                    "setAutoAlertEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: true
                        getSharedPreferences(SmsReceiver.PREFS_NAME, Context.MODE_PRIVATE)
                            .edit()
                            .putBoolean(SmsReceiver.KEY_AUTO_ALERT, enabled)
                            .apply()
                        result.success(true)
                    }
                    "loadSmsThreads" -> result.success(loadSmsThreads())
                    "loadSmsThreadMessages" -> {
                        val address = call.argument<String>("address") ?: ""
                        result.success(loadSmsThreadMessages(address))
                    }
                    "sendSms" -> handleSendSms(call, result)
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, SHARED_TEXT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    sharedTextEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    sharedTextEventSink = null
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, SMS_EVENTS_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    liveSmsEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    liveSmsEventSink = null
                }
            })
    }

    private fun handleIncomingIntent(intent: Intent?, isColdStart: Boolean) {
        if (intent == null) return
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return

        // 1. Tap on Hinto Muna scam alert notification -> inspect SMS body immediately
        val alertBody = intent.getStringExtra(SmsReceiver.EXTRA_ALERT_SMS_BODY)?.trim()
        if (!alertBody.isNullOrEmpty()) {
            intent.removeExtra(SmsReceiver.EXTRA_ALERT_SMS_BODY)
            deliverIncomingText(alertBody, isColdStart)
            return
        }

        // 2. Standard Android Share-Sheet intake (`ACTION_SEND` text/plain)
        if (intent.action == Intent.ACTION_SEND && intent.type == "text/plain") {
            val text = extractSharedText(intent) ?: return
            deliverIncomingText(text, isColdStart)
        }
    }

    private fun deliverIncomingText(text: String, isColdStart: Boolean) {
        val sink = sharedTextEventSink
        if (isColdStart || sink == null) {
            initialSharedText = text
        } else {
            sink.success(text)
        }
    }

    private fun extractSharedText(intent: Intent): String? {
        val subject = intent.getStringExtra(Intent.EXTRA_SUBJECT)?.trim().orEmpty()
        val body = intent.getStringExtra(Intent.EXTRA_TEXT)?.trim().orEmpty()
        if (subject.isEmpty() && body.isEmpty()) return null
        if (subject.isEmpty()) return body
        if (body.isEmpty()) return subject
        if (body.contains(subject, ignoreCase = true)) return body
        return "$subject\n$body"
    }

    private fun buildSmsStatusMap(): Map<String, Any> {
        val isDefault = try {
            Telephony.Sms.getDefaultSmsPackage(this) == packageName
        } catch (_: Exception) {
            false
        }
        val hasRead = ContextCompat.checkSelfPermission(this, Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED
        val hasReceive = ContextCompat.checkSelfPermission(this, Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED
        val hasSend = ContextCompat.checkSelfPermission(this, Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED
        val hasNotif = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            ContextCompat.checkSelfPermission(this, Manifest.permission.POST_NOTIFICATIONS) == PackageManager.PERMISSION_GRANTED
        } else {
            true
        }
        val prefs = getSharedPreferences(SmsReceiver.PREFS_NAME, Context.MODE_PRIVATE)
        val autoAlert = prefs.getBoolean(SmsReceiver.KEY_AUTO_ALERT, true)

        return mapOf(
            "isDefaultSms" to isDefault,
            "hasSmsPermissions" to (hasRead && hasReceive),
            "canSendSms" to hasSend,
            "hasNotificationPermission" to hasNotif,
            "autoAlertEnabled" to autoAlert
        )
    }

    private fun handleRequestSmsPermissions(result: MethodChannel.Result) {
        val perms = mutableListOf(
            Manifest.permission.READ_SMS,
            Manifest.permission.RECEIVE_SMS,
            Manifest.permission.SEND_SMS
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            perms.add(Manifest.permission.POST_NOTIFICATIONS)
        }
        val missing = perms.filter {
            ContextCompat.checkSelfPermission(this, it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isEmpty()) {
            result.success(buildSmsStatusMap())
            return
        }
        pendingPermissionResult?.success(buildSmsStatusMap())
        pendingPermissionResult = result
        ActivityCompat.requestPermissions(this, missing.toTypedArray(), REQ_SMS_PERMISSIONS)
    }

    private fun handleRequestDefaultSmsRole(result: MethodChannel.Result) {
        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val roleManager = getSystemService(RoleManager::class.java)
                if (roleManager != null && roleManager.isRoleAvailable(RoleManager.ROLE_SMS)) {
                    if (roleManager.isRoleHeld(RoleManager.ROLE_SMS)) {
                        result.success(buildSmsStatusMap())
                        return
                    }
                    pendingRoleResult?.success(buildSmsStatusMap())
                    pendingRoleResult = result
                    val intent = roleManager.createRequestRoleIntent(RoleManager.ROLE_SMS)
                    @Suppress("DEPRECATION")
                    startActivityForResult(intent, REQ_DEFAULT_SMS_ROLE)
                    return
                }
            }
            val legacyIntent = Intent(Telephony.Sms.Intents.ACTION_CHANGE_DEFAULT).apply {
                putExtra(Telephony.Sms.Intents.EXTRA_PACKAGE_NAME, packageName)
            }
            pendingRoleResult?.success(buildSmsStatusMap())
            pendingRoleResult = result
            @Suppress("DEPRECATION")
            startActivityForResult(legacyIntent, REQ_DEFAULT_SMS_ROLE)
        } catch (_: Exception) {
            result.success(buildSmsStatusMap())
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_SMS_PERMISSIONS) {
            pendingPermissionResult?.success(buildSmsStatusMap())
            pendingPermissionResult = null
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == REQ_DEFAULT_SMS_ROLE) {
            pendingRoleResult?.success(buildSmsStatusMap())
            pendingRoleResult = null
        }
    }

    private fun loadSmsThreads(): List<Map<String, Any>> {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.READ_SMS) != PackageManager.PERMISSION_GRANTED) {
            return emptyList()
        }
        val threads = linkedMapOf<String, MutableMap<String, Any>>()
        val projection = arrayOf(
            Telephony.Sms._ID,
            Telephony.Sms.THREAD_ID,
            Telephony.Sms.ADDRESS,
            Telephony.Sms.BODY,
            Telephony.Sms.DATE,
            Telephony.Sms.TYPE,
            Telephony.Sms.READ
        )
        try {
            contentResolver.query(
                Telephony.Sms.CONTENT_URI,
                projection,
                null,
                null,
                "${Telephony.Sms.DATE} DESC"
            )?.use { cursor ->
                val idxThread = cursor.getColumnIndex(Telephony.Sms.THREAD_ID)
                val idxAddr = cursor.getColumnIndex(Telephony.Sms.ADDRESS)
                val idxBody = cursor.getColumnIndex(Telephony.Sms.BODY)
                val idxDate = cursor.getColumnIndex(Telephony.Sms.DATE)
                val idxType = cursor.getColumnIndex(Telephony.Sms.TYPE)
                val idxRead = cursor.getColumnIndex(Telephony.Sms.READ)

                while (cursor.moveToNext() && threads.size < 60) {
                    val address = cursor.getString(idxAddr)?.trim().orEmpty()
                    if (address.isEmpty()) continue
                    val body = cursor.getString(idxBody)?.trim().orEmpty()
                    val date = cursor.getLong(idxDate)
                    val type = cursor.getInt(idxType)
                    val read = cursor.getInt(idxRead) == 1
                    val threadId = if (idxThread >= 0) cursor.getLong(idxThread) else address.hashCode().toLong()

                    val existing = threads[address]
                    if (existing == null) {
                        threads[address] = mutableMapOf(
                            "threadId" to threadId,
                            "address" to address,
                            "body" to body,
                            "timestamp" to date,
                            "type" to type,
                            "isRead" to read,
                            "messageCount" to 1
                        )
                    } else {
                        existing["messageCount"] = (existing["messageCount"] as Int) + 1
                    }
                }
            }
        } catch (_: Exception) {
            return emptyList()
        }
        return threads.values.toList()
    }

    private fun loadSmsThreadMessages(address: String): List<Map<String, Any>> {
        if (address.isBlank() ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.READ_SMS) != PackageManager.PERMISSION_GRANTED
        ) {
            return emptyList()
        }
        val list = mutableListOf<Map<String, Any>>()
        val projection = arrayOf(
            Telephony.Sms._ID,
            Telephony.Sms.ADDRESS,
            Telephony.Sms.BODY,
            Telephony.Sms.DATE,
            Telephony.Sms.TYPE
        )
        try {
            contentResolver.query(
                Telephony.Sms.CONTENT_URI,
                projection,
                "${Telephony.Sms.ADDRESS} = ?",
                arrayOf(address),
                "${Telephony.Sms.DATE} ASC"
            )?.use { cursor ->
                val idxId = cursor.getColumnIndex(Telephony.Sms._ID)
                val idxBody = cursor.getColumnIndex(Telephony.Sms.BODY)
                val idxDate = cursor.getColumnIndex(Telephony.Sms.DATE)
                val idxType = cursor.getColumnIndex(Telephony.Sms.TYPE)

                while (cursor.moveToNext()) {
                    list.add(
                        mapOf(
                            "id" to cursor.getLong(idxId).toString(),
                            "address" to address,
                            "body" to cursor.getString(idxBody).orEmpty(),
                            "timestamp" to cursor.getLong(idxDate),
                            "isIncoming" to (cursor.getInt(idxType) == Telephony.Sms.MESSAGE_TYPE_INBOX)
                        )
                    )
                }
            }
        } catch (_: Exception) {
            return emptyList()
        }
        return list.takeLast(150)
    }

    private fun handleSendSms(call: MethodCall, result: MethodChannel.Result) {
        val address = call.argument<String>("address")?.trim().orEmpty()
        val body = call.argument<String>("body")?.trim().orEmpty()
        if (address.isEmpty() || body.isEmpty()) {
            result.success(false)
            return
        }
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.SEND_SMS) != PackageManager.PERMISSION_GRANTED) {
            result.success(false)
            return
        }
        try {
            val smsManager = getSystemService(SmsManager::class.java)
            if (smsManager == null) {
                result.success(false)
                return
            }
            val parts = smsManager.divideMessage(body)
            if (parts.size > 1) {
                smsManager.sendMultipartTextMessage(address, null, parts, null, null)
            } else {
                smsManager.sendTextMessage(address, null, body, null, null)
            }

            // If we are Default SMS App, persist outgoing SMS into Telephony Sent provider
            val isDefault = try {
                Telephony.Sms.getDefaultSmsPackage(this) == packageName
            } catch (_: Exception) {
                false
            }
            if (isDefault) {
                try {
                    val values = ContentValues().apply {
                        put(Telephony.Sms.ADDRESS, address)
                        put(Telephony.Sms.BODY, body)
                        put(Telephony.Sms.DATE, System.currentTimeMillis())
                        put(Telephony.Sms.READ, 1)
                        put(Telephony.Sms.TYPE, Telephony.Sms.MESSAGE_TYPE_SENT)
                    }
                    contentResolver.insert(Telephony.Sms.Sent.CONTENT_URI, values)
                } catch (_: Exception) {
                    // Best effort
                }
            }
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun handleShareWarningCardPng(call: MethodCall, result: MethodChannel.Result) {
        val rawPath = call.argument<String>("filePath")
        val caption = call.argument<String>("captionText").orEmpty()
        if (rawPath.isNullOrBlank()) {
            result.success(false)
            return
        }

        try {
            val cardsDir = File(cacheDir, "warning_cards").canonicalFile
            val targetFile = File(rawPath).canonicalFile
            if (!targetFile.path.startsWith(cardsDir.path + File.separator) || !targetFile.isFile) {
                result.success(false)
                return
            }

            val authority = "$packageName.fileprovider"
            val contentUri = FileProvider.getUriForFile(this, authority, targetFile)

            val shareIntent = Intent(Intent.ACTION_SEND).apply {
                type = "image/png"
                putExtra(Intent.EXTRA_STREAM, contentUri)
                if (caption.isNotBlank()) {
                    putExtra(Intent.EXTRA_TEXT, caption)
                }
                clipData = ClipData.newRawUri("Hinto Muna Warning Card", contentUri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val chooser = Intent.createChooser(shareIntent, "Share Hinto Muna Warning Card").apply {
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
            startActivity(chooser)
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun handleOpenDialer(call: MethodCall, result: MethodChannel.Result) {
        val rawNumber = call.argument<String>("phoneNumber").orEmpty()
        val sanitized = rawNumber.filter { it.isDigit() || it == '+' || it == '*' || it == '#' }
        if (sanitized.isEmpty()) {
            result.success(false)
            return
        }

        try {
            val dialIntent = Intent(Intent.ACTION_DIAL, Uri.parse("tel:$sanitized"))
            startActivity(dialIntent)
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun handleOpenExternalUrl(call: MethodCall, result: MethodChannel.Result) {
        val rawUrl = call.argument<String>("url")?.trim().orEmpty()
        val lower = rawUrl.lowercase()
        if (!lower.startsWith("https://") && !lower.startsWith("mailto:")) {
            result.success(false)
            return
        }

        try {
            val viewIntent = Intent(Intent.ACTION_VIEW, Uri.parse(rawUrl))
            startActivity(viewIntent)
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }
}
