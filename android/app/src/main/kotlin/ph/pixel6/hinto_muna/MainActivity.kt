package ph.pixel6.hinto_muna

import android.Manifest
import android.app.role.RoleManager
import android.content.ClipData
import android.content.ContentValues
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.ImageDecoder
import android.graphics.Matrix
import android.media.ExifInterface
import android.media.projection.MediaProjectionManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.ContactsContract
import android.provider.MediaStore
import android.provider.Settings
import android.provider.Telephony
import android.telephony.SmsManager
import android.telephony.SubscriptionManager
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import androidx.core.content.FileProvider
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.FileOutputStream
import java.util.Locale
import java.util.concurrent.Executors
import kotlin.math.roundToInt
import kotlin.math.sqrt

class MainActivity : FlutterActivity() {
    companion object {
        private const val TAG = "SalagMainActivity"
        private const val BRIDGE_CHANNEL = "ph.pixel6.hinto_muna/bridge"
        private const val SHARED_TEXT_CHANNEL = "ph.pixel6.hinto_muna/shared_text"
        private const val SMS_EVENTS_CHANNEL = "ph.pixel6.hinto_muna/sms_events"
        private const val CALL_GUARD_EVENTS_CHANNEL = "ph.pixel6.hinto_muna/call_guard_events"
        private const val REQ_SMS_PERMISSIONS = 4101
        private const val REQ_DEFAULT_SMS_ROLE = 4102
        private const val REQ_MEDIA_PROJECTION = 4103
        private const val REQ_PICK_IMAGE = 4104
        private const val MAX_DECODE_PIXELS = 1_500_000L
        const val CALL_GUARD_PREVIEWS_DIR = "call_guard_previews"
        private const val PREVIEW_MAX_LONG_EDGE = 720
        private const val PHOTO_PREVIEW_JPEG_QUALITY = 84

        private val mainHandler = Handler(Looper.getMainLooper())
        @Volatile
        private var liveSmsEventSink: EventChannel.EventSink? = null
        @Volatile
        private var callGuardEventSink: EventChannel.EventSink? = null

        fun emitLiveSmsEvent(payload: Map<String, Any?>) {
            mainHandler.post {
                liveSmsEventSink?.success(payload)
            }
        }

        fun emitCallGuardEvent(payload: Map<String, Any?>) {
            mainHandler.post {
                callGuardEventSink?.success(payload)
            }
        }

        fun saveCallGuardPreviewJpeg(
            context: Context,
            bitmap: Bitmap,
            fileName: String,
            maxLongEdge: Int = PREVIEW_MAX_LONG_EDGE,
            quality: Int = PHOTO_PREVIEW_JPEG_QUALITY
        ): String? {
            val srcW = bitmap.width
            val srcH = bitmap.height
            if (srcW <= 0 || srcH <= 0) return null

            var scaled: Bitmap? = null
            var tempFile: File? = null
            return try {
                val dir = File(context.filesDir, CALL_GUARD_PREVIEWS_DIR)
                if (!dir.exists() && !dir.mkdirs() && !dir.isDirectory) {
                    Log.e(TAG, "Unable to create call guard previews directory: ${dir.absolutePath}")
                    return null
                }
                val targetFile = File(dir, fileName)
                tempFile = File(dir, "$fileName.tmp")

                val longEdge = maxOf(srcW, srcH)
                val toCompress = if (longEdge > maxLongEdge) {
                    val scale = maxLongEdge.toFloat() / longEdge.toFloat()
                    val dstW = (srcW * scale).roundToInt().coerceAtLeast(1)
                    val dstH = (srcH * scale).roundToInt().coerceAtLeast(1)
                    Bitmap.createScaledBitmap(bitmap, dstW, dstH, true).also {
                        if (it !== bitmap) scaled = it
                    }
                } else {
                    bitmap
                }

                val compressed = FileOutputStream(tempFile).use { out ->
                    val ok = toCompress.compress(
                        Bitmap.CompressFormat.JPEG,
                        quality.coerceIn(1, 100),
                        out
                    )
                    out.flush()
                    ok
                }
                if (!compressed) {
                    Log.e(TAG, "Bitmap.compress(JPEG) returned false for $fileName")
                    return null
                }

                if (tempFile.renameTo(targetFile)) {
                    tempFile = null
                    targetFile.absolutePath
                } else {
                    if (targetFile.exists()) targetFile.delete()
                    if (tempFile.renameTo(targetFile)) {
                        tempFile = null
                        targetFile.absolutePath
                    } else {
                        Log.e(TAG, "Could not move preview JPEG into place: ${targetFile.absolutePath}")
                        null
                    }
                }
            } catch (e: Exception) {
                Log.e(TAG, "Failed to save call guard preview JPEG ($fileName)", e)
                null
            } finally {
                runCatching { scaled?.recycle() }
                runCatching { tempFile?.delete() }
            }
        }
    }

    private val imageScanExecutor = Executors.newSingleThreadExecutor()
    private var initialSharedText: String? = null
    private var initialSmsTarget: String? = null
    private var sharedTextEventSink: EventChannel.EventSink? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingRoleResult: MethodChannel.Result? = null
    private var pendingMediaProjectionResult: MethodChannel.Result? = null
    private var pendingPickImageResult: MethodChannel.Result? = null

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
                    "consumeInitialSmsTarget" -> {
                        val target = initialSmsTarget
                        initialSmsTarget = null
                        result.success(target)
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
                    "loadContacts" -> result.success(loadContacts())
                    "markThreadRead" -> {
                        val address = call.argument<String>("address") ?: ""
                        result.success(markThreadRead(address))
                    }
                    "deleteSmsThread" -> {
                        val address = call.argument<String>("address") ?: ""
                        result.success(deleteSmsThread(address))
                    }
                    "deleteSmsMessage" -> {
                        val messageId = call.argument<String>("messageId") ?: ""
                        result.success(deleteSmsMessage(messageId))
                    }
                    "sendSms" -> handleSendSms(call, result)
                    "getCallGuardStatus" -> result.success(buildCallGuardStatusMap())
                    "requestOverlayPermission" -> handleRequestOverlayPermission(result)
                    "startCallGuard" -> handleStartCallGuard(result)
                    "stopCallGuard" -> {
                        CallGuardService.stop(this)
                        result.success(true)
                    }
                    "pickAndScanImage" -> handlePickAndScanImage(result)
                    "deleteCallGuardPreview" -> handleDeleteCallGuardPreview(call, result)
                    "clearCallGuardPreviews" -> handleClearCallGuardPreviews(result)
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

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, CALL_GUARD_EVENTS_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    callGuardEventSink = events
                    if (CallGuardService.isRunning()) {
                        CallGuardService.latestUpdate()?.let { latest ->
                            mainHandler.post { events?.success(latest) }
                        }
                    }
                }

                override fun onCancel(arguments: Any?) {
                    callGuardEventSink = null
                }
            })
    }

    override fun onDestroy() {
        imageScanExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun handleIncomingIntent(intent: Intent?, isColdStart: Boolean) {
        if (intent == null) return
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return

        // 1. Tap on Hinto Muna scam alert notification -> inspect SMS body immediately
        val alertBody = intent.getStringExtra(SmsReceiver.EXTRA_ALERT_SMS_BODY)?.trim()
        if (!alertBody.isNullOrEmpty()) {
            intent.removeExtra(SmsReceiver.EXTRA_ALERT_SMS_BODY)
            intent.removeExtra(SmsReceiver.EXTRA_ALERT_SMS_SENDER)
            deliverIncomingText(alertBody, isColdStart)
            return
        }

        // 2. Tap on regular SMS notification (sender without scam alert body) -> open thread
        val alertSender = intent.getStringExtra(SmsReceiver.EXTRA_ALERT_SMS_SENDER)?.trim()
        if (!alertSender.isNullOrEmpty()) {
            intent.removeExtra(SmsReceiver.EXTRA_ALERT_SMS_SENDER)
            initialSmsTarget = alertSender
            return
        }

        // 3. sms:/smsto:/mms:/mmsto: deep links (ACTION_SENDTO / ACTION_VIEW / ACTION_SEND)
        val smsTarget = extractSmsTarget(intent)
        if (!smsTarget.isNullOrEmpty()) {
            initialSmsTarget = smsTarget
            return
        }

        // 4. Standard Android Share-Sheet intake (`ACTION_SEND` text/plain)
        if (intent.action == Intent.ACTION_SEND && intent.type == "text/plain") {
            val text = extractSharedText(intent) ?: return
            deliverIncomingText(text, isColdStart)
        }
    }

    private fun extractSmsTarget(intent: Intent): String? {
        val action = intent.action ?: return null
        if (action != Intent.ACTION_SENDTO &&
            action != Intent.ACTION_VIEW &&
            action != Intent.ACTION_SEND
        ) {
            return null
        }
        val uri = intent.data ?: return null
        val scheme = uri.scheme?.lowercase(Locale.ROOT) ?: return null
        if (scheme != "sms" && scheme != "smsto" && scheme != "mms" && scheme != "mmsto") {
            return null
        }
        val rawPart = uri.schemeSpecificPart.orEmpty()
            .substringBefore('?')
            .trimStart('/')
            .substringBefore(';')
            .substringBefore(',')
            .trim()
        val decoded = try {
            Uri.decode(rawPart).trim()
        } catch (_: Exception) {
            rawPart
        }
        return decoded.ifEmpty { null }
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

    private fun isDefaultSmsApp(): Boolean {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                val roleManager = getSystemService(RoleManager::class.java)
                if (roleManager != null && roleManager.isRoleAvailable(RoleManager.ROLE_SMS)) {
                    return roleManager.isRoleHeld(RoleManager.ROLE_SMS)
                }
            }
            Telephony.Sms.getDefaultSmsPackage(this) == packageName
        } catch (_: Exception) {
            try {
                Telephony.Sms.getDefaultSmsPackage(this) == packageName
            } catch (_: Exception) {
                false
            }
        }
    }

    private fun buildSmsStatusMap(): Map<String, Any> {
        val isDefault = isDefaultSmsApp()
        val hasRead = ContextCompat.checkSelfPermission(this, Manifest.permission.READ_SMS) == PackageManager.PERMISSION_GRANTED
        val hasReceive = ContextCompat.checkSelfPermission(this, Manifest.permission.RECEIVE_SMS) == PackageManager.PERMISSION_GRANTED
        val hasSend = ContextCompat.checkSelfPermission(this, Manifest.permission.SEND_SMS) == PackageManager.PERMISSION_GRANTED
        val hasContacts = ContextCompat.checkSelfPermission(this, Manifest.permission.READ_CONTACTS) == PackageManager.PERMISSION_GRANTED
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
            "hasContactsPermission" to hasContacts,
            "autoAlertEnabled" to autoAlert
        )
    }

    private fun handleRequestSmsPermissions(result: MethodChannel.Result) {
        val perms = mutableListOf(
            Manifest.permission.READ_SMS,
            Manifest.permission.RECEIVE_SMS,
            Manifest.permission.SEND_SMS,
            Manifest.permission.READ_CONTACTS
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
        when (requestCode) {
            REQ_DEFAULT_SMS_ROLE -> {
                pendingRoleResult?.success(buildSmsStatusMap())
                pendingRoleResult = null
            }
            REQ_MEDIA_PROJECTION -> {
                val pending = pendingMediaProjectionResult
                pendingMediaProjectionResult = null
                if (resultCode == RESULT_OK && data != null) {
                    try {
                        CallGuardService.start(this, resultCode, data)
                        pending?.success(true)
                    } catch (_: Exception) {
                        pending?.success(false)
                    }
                } else {
                    pending?.success(false)
                }
            }
            REQ_PICK_IMAGE -> {
                val pending = pendingPickImageResult
                pendingPickImageResult = null
                val imageUri = data?.data
                    ?: data?.clipData?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.uri
                if (resultCode != RESULT_OK || imageUri == null || pending == null) {
                    if (resultCode == RESULT_OK && imageUri == null) {
                        Log.w(TAG, "REQ_PICK_IMAGE returned RESULT_OK without a readable image URI")
                    }
                    pending?.success(null)
                    return
                }
                scanPickedImageAsync(imageUri, pending)
            }
        }
    }

    private fun canDrawOverlays(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(this)
        } else {
            true
        }
    }

    private fun buildCallGuardStatusMap(): Map<String, Any> {
        return mapOf(
            "isRunning" to CallGuardService.isRunning(),
            "hasOverlayPermission" to canDrawOverlays(),
            "modelReady" to DeepfakeDetector.isModelAssetAvailable(this)
        )
    }

    private fun handleRequestOverlayPermission(result: MethodChannel.Result) {
        if (canDrawOverlays()) {
            result.success(true)
            return
        }
        try {
            val intent = Intent(
                Settings.ACTION_MANAGE_OVERLAY_PERMISSION,
                Uri.parse("package:$packageName")
            )
            startActivity(intent)
        } catch (_: Exception) {
            runCatching {
                startActivity(Intent(Settings.ACTION_MANAGE_OVERLAY_PERMISSION))
            }
        }
        result.success(false)
    }

    private fun handleStartCallGuard(result: MethodChannel.Result) {
        if (CallGuardService.isRunning()) {
            result.success(true)
            return
        }
        try {
            val projectionManager =
                getSystemService(Context.MEDIA_PROJECTION_SERVICE) as? MediaProjectionManager
            if (projectionManager == null) {
                result.success(false)
                return
            }
            pendingMediaProjectionResult?.success(false)
            pendingMediaProjectionResult = result
            @Suppress("DEPRECATION")
            startActivityForResult(
                projectionManager.createScreenCaptureIntent(),
                REQ_MEDIA_PROJECTION
            )
        } catch (_: Exception) {
            pendingMediaProjectionResult = null
            result.success(false)
        }
    }

    private fun handlePickAndScanImage(result: MethodChannel.Result) {
        val candidates = mutableListOf<Intent>()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            candidates.add(
                Intent(MediaStore.ACTION_PICK_IMAGES).apply {
                    type = "image/*"
                    addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
                }
            )
        }
        candidates.add(
            Intent(Intent.ACTION_GET_CONTENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "image/*"
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        )
        candidates.add(
            Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                addCategory(Intent.CATEGORY_OPENABLE)
                type = "image/*"
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }
        )

        pendingPickImageResult?.success(null)
        pendingPickImageResult = result
        var lastError: Exception? = null
        for (pickIntent in candidates) {
            try {
                @Suppress("DEPRECATION")
                startActivityForResult(pickIntent, REQ_PICK_IMAGE)
                return
            } catch (e: Exception) {
                lastError = e
                Log.w(TAG, "Image picker launch failed for action=${pickIntent.action}", e)
            }
        }
        Log.e(TAG, "All image picker intents failed", lastError)
        pendingPickImageResult = null
        result.success(null)
    }

    private fun handleDeleteCallGuardPreview(call: MethodCall, result: MethodChannel.Result) {
        val rawPath = call.argument<String>("path")?.trim()
        if (rawPath.isNullOrEmpty()) {
            result.success(false)
            return
        }
        try {
            val previewsDir = File(filesDir, CALL_GUARD_PREVIEWS_DIR).canonicalFile
            val targetFile = File(rawPath).canonicalFile
            if (!targetFile.path.startsWith(previewsDir.path + File.separator) || !targetFile.isFile) {
                result.success(false)
                return
            }
            result.success(targetFile.delete())
        } catch (e: Exception) {
            Log.e(TAG, "Failed to delete call guard preview at $rawPath", e)
            result.success(false)
        }
    }

    private fun handleClearCallGuardPreviews(result: MethodChannel.Result) {
        try {
            val previewsDir = File(filesDir, CALL_GUARD_PREVIEWS_DIR).canonicalFile
            if (!previewsDir.exists()) {
                result.success(true)
                return
            }
            val prefix = previewsDir.path + File.separator
            var allDeleted = true
            previewsDir.listFiles()?.forEach { child ->
                val canonicalChild = child.canonicalFile
                if (canonicalChild.path.startsWith(prefix) && canonicalChild.isFile) {
                    if (!canonicalChild.delete()) {
                        allDeleted = false
                    }
                }
            }
            result.success(allDeleted)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to clear call guard previews", e)
            result.success(false)
        }
    }

    private fun scanPickedImageAsync(uri: Uri, pendingResult: MethodChannel.Result) {
        val appContext = applicationContext
        try {
            imageScanExecutor.execute {
                var bitmap: Bitmap? = null
                val scanResult: Map<String, Any?>? = try {
                    bitmap = decodeSampledBitmap(appContext, uri)
                    if (bitmap != null) {
                        val resultMap = DeepfakeDetector(appContext).use { detector ->
                            detector.analyzeSingleBitmap(
                                bitmap = bitmap,
                                isRunning = CallGuardService.isRunning()
                            )
                        }
                        val previewPath = saveCallGuardPreviewJpeg(
                            context = appContext,
                            bitmap = bitmap,
                            fileName = "cg_photo_${System.currentTimeMillis()}.jpg",
                            maxLongEdge = PREVIEW_MAX_LONG_EDGE,
                            quality = PHOTO_PREVIEW_JPEG_QUALITY
                        )
                        if (previewPath != null) {
                            resultMap.toMutableMap().apply {
                                put("previewImagePath", previewPath)
                            }
                        } else {
                            resultMap
                        }
                    } else {
                        Log.e(TAG, "decodeSampledBitmap returned null for picked URI: $uri")
                        null
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Photo deepfake scan failed for URI: $uri", e)
                    null
                } finally {
                    runCatching { bitmap?.recycle() }
                }
                mainHandler.post {
                    runCatching { pendingResult.success(scanResult) }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to enqueue picked image scan task", e)
            mainHandler.post { runCatching { pendingResult.success(null) } }
        }
    }

    private fun decodeSampledBitmap(context: Context, uri: Uri): Bitmap? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            try {
                val source = ImageDecoder.createSource(context.contentResolver, uri)
                val decoded = ImageDecoder.decodeBitmap(source) { decoder, info, _ ->
                    decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                    val w = info.size.width
                    val h = info.size.height
                    if (w > 0 && h > 0) {
                        val pixels = w.toLong() * h.toLong()
                        if (pixels > MAX_DECODE_PIXELS) {
                            val scale = sqrt(MAX_DECODE_PIXELS.toDouble() / pixels.toDouble())
                            val targetW = (w * scale).roundToInt().coerceAtLeast(1)
                            val targetH = (h * scale).roundToInt().coerceAtLeast(1)
                            decoder.setTargetSize(targetW, targetH)
                        }
                    }
                }
                return ensureArgb8888SoftwareBitmap(decoded)
            } catch (e: Exception) {
                Log.e(TAG, "ImageDecoder failed for $uri; falling back to BitmapFactory", e)
            }
        }

        return try {
            decodeWithBitmapFactory(context, uri)
        } catch (e: Exception) {
            Log.e(TAG, "BitmapFactory fallback failed for $uri", e)
            null
        }
    }

    private fun decodeWithBitmapFactory(context: Context, uri: Uri): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        val boundsStream = context.contentResolver.openInputStream(uri)
        if (boundsStream == null) {
            Log.e(TAG, "openInputStream returned null for bounds decode: $uri")
            return null
        }
        boundsStream.use { stream ->
            BitmapFactory.decodeStream(stream, null, bounds)
        }

        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
            Log.e(
                TAG,
                "BitmapFactory bounds decode returned invalid dimensions (${bounds.outWidth}x${bounds.outHeight}) for $uri"
            )
            return null
        }

        var sampleSize = 1
        while ((bounds.outWidth / sampleSize).toLong() * (bounds.outHeight / sampleSize).toLong() > MAX_DECODE_PIXELS) {
            sampleSize *= 2
        }

        val decodeOpts = BitmapFactory.Options().apply {
            inSampleSize = sampleSize
            inPreferredConfig = Bitmap.Config.ARGB_8888
        }
        val decodeStream = context.contentResolver.openInputStream(uri)
        if (decodeStream == null) {
            Log.e(TAG, "openInputStream returned null for pixel decode: $uri")
            return null
        }
        val raw = decodeStream.use { stream ->
            BitmapFactory.decodeStream(stream, null, decodeOpts)
        }
        if (raw == null) {
            Log.e(TAG, "BitmapFactory.decodeStream returned null for $uri")
            return null
        }

        val rotationDegrees = try {
            context.contentResolver.openInputStream(uri)?.use { stream ->
                when (
                    ExifInterface(stream).getAttributeInt(
                        ExifInterface.TAG_ORIENTATION,
                        ExifInterface.ORIENTATION_NORMAL
                    )
                ) {
                    ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                    ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                    ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                    else -> 0f
                }
            } ?: 0f
        } catch (e: Exception) {
            Log.w(TAG, "EXIF orientation read failed for $uri", e)
            0f
        }

        val oriented = if (rotationDegrees == 0f) {
            raw
        } else {
            val matrix = Matrix().apply { postRotate(rotationDegrees) }
            val rotated = Bitmap.createBitmap(raw, 0, 0, raw.width, raw.height, matrix, true)
            if (rotated !== raw) raw.recycle()
            rotated
        }
        return ensureArgb8888SoftwareBitmap(oriented)
    }

    private fun ensureArgb8888SoftwareBitmap(bitmap: Bitmap): Bitmap {
        if (bitmap.config == Bitmap.Config.ARGB_8888) return bitmap
        val copy = bitmap.copy(Bitmap.Config.ARGB_8888, false)
        if (copy != null && copy !== bitmap) {
            bitmap.recycle()
            return copy
        }
        return bitmap
    }

    private fun loadSmsThreads(): List<Map<String, Any?>> {
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.READ_SMS) != PackageManager.PERMISSION_GRANTED) {
            return emptyList()
        }
        val canReadContacts = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_CONTACTS
        ) == PackageManager.PERMISSION_GRANTED
        val contactCache = hashMapOf<String, String>()
        val threads = linkedMapOf<String, MutableMap<String, Any?>>()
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
                if (idxAddr < 0 || idxBody < 0 || idxDate < 0 || idxType < 0 || idxRead < 0) {
                    return emptyList()
                }

                var rowsScanned = 0
                while (cursor.moveToNext() && rowsScanned < 2000) {
                    rowsScanned++
                    val address = cursor.getString(idxAddr)?.trim().orEmpty()
                    if (address.isEmpty()) continue
                    val existing = threads[address]
                    if (existing == null && threads.size >= 60) continue

                    val body = cursor.getString(idxBody)?.trim().orEmpty()
                    val date = cursor.getLong(idxDate)
                    val type = cursor.getInt(idxType)
                    val read = cursor.getInt(idxRead) == 1
                    val isUnreadIncoming = !read && type == Telephony.Sms.MESSAGE_TYPE_INBOX
                    val threadId = if (idxThread >= 0) cursor.getLong(idxThread) else address.hashCode().toLong()

                    if (existing == null) {
                        val contactName: String? = if (canReadContacts) {
                            val cached = contactCache[address]
                            if (cached != null) {
                                cached.ifEmpty { null }
                            } else {
                                val resolved = SmsReceiver.resolveContactName(this, address).orEmpty()
                                contactCache[address] = resolved
                                resolved.ifEmpty { null }
                            }
                        } else {
                            null
                        }
                        threads[address] = mutableMapOf(
                            "threadId" to threadId,
                            "address" to address,
                            "contactName" to contactName,
                            "body" to body,
                            "timestamp" to date,
                            "type" to type,
                            "isRead" to !isUnreadIncoming,
                            "unreadCount" to if (isUnreadIncoming) 1 else 0,
                            "messageCount" to 1
                        )
                    } else {
                        existing["messageCount"] = (existing["messageCount"] as Int) + 1
                        if (isUnreadIncoming) {
                            existing["unreadCount"] = (existing["unreadCount"] as Int) + 1
                            existing["isRead"] = false
                        }
                    }
                }
            }
        } catch (_: Exception) {
            return emptyList()
        }
        return threads.values.toList()
    }

    private fun loadContacts(): List<Map<String, String>> {
        if (ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.READ_CONTACTS
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            return emptyList()
        }
        val contacts = mutableListOf<Map<String, String>>()
        val seenKeys = hashSetOf<String>()
        val projection = arrayOf(
            ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME,
            ContactsContract.CommonDataKinds.Phone.NUMBER,
            ContactsContract.CommonDataKinds.Phone.NORMALIZED_NUMBER
        )
        try {
            contentResolver.query(
                ContactsContract.CommonDataKinds.Phone.CONTENT_URI,
                projection,
                "${ContactsContract.CommonDataKinds.Phone.NUMBER} IS NOT NULL",
                null,
                "${ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME} COLLATE NOCASE ASC"
            )?.use { cursor ->
                val idxName = cursor.getColumnIndex(ContactsContract.CommonDataKinds.Phone.DISPLAY_NAME)
                val idxNumber = cursor.getColumnIndex(ContactsContract.CommonDataKinds.Phone.NUMBER)
                val idxNormalized = cursor.getColumnIndex(ContactsContract.CommonDataKinds.Phone.NORMALIZED_NUMBER)
                if (idxNumber < 0) return emptyList()

                while (cursor.moveToNext() && contacts.size < 250) {
                    val phoneNumber = cursor.getString(idxNumber)?.trim().orEmpty()
                    if (phoneNumber.isEmpty()) continue
                    val displayName = if (idxName >= 0) {
                        cursor.getString(idxName)?.trim().orEmpty()
                    } else {
                        ""
                    }
                    val normalized = if (idxNormalized >= 0) {
                        cursor.getString(idxNormalized)?.trim().orEmpty()
                    } else {
                        ""
                    }
                    val resolvedName = displayName.ifEmpty { phoneNumber }
                    val phoneKey = normalizePhoneKey(normalized.ifEmpty { phoneNumber })
                    val dedupeKey = "${resolvedName.lowercase(Locale.ROOT)}|$phoneKey"
                    if (!seenKeys.add(dedupeKey)) continue

                    contacts.add(
                        mapOf(
                            "name" to resolvedName,
                            "phoneNumber" to phoneNumber
                        )
                    )
                }
            }
        } catch (_: Exception) {
            return emptyList()
        }
        return contacts
    }

    private fun normalizePhoneKey(raw: String): String {
        val cleaned = raw.filter { it.isDigit() || it == '+' }
        return when {
            cleaned.startsWith("+63") && cleaned.length == 13 -> cleaned
            cleaned.startsWith("63") && cleaned.length == 12 -> "+$cleaned"
            cleaned.startsWith("09") && cleaned.length == 11 -> "+63${cleaned.substring(1)}"
            else -> cleaned.ifEmpty { raw.trim() }
        }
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
                if (idxId < 0 || idxBody < 0 || idxDate < 0 || idxType < 0) {
                    return emptyList()
                }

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

    private fun markThreadRead(address: String): Boolean {
        if (address.isBlank()) return false
        return try {
            val values = ContentValues().apply {
                put(Telephony.Sms.READ, 1)
                put(Telephony.Sms.SEEN, 1)
            }
            contentResolver.update(
                Telephony.Sms.Inbox.CONTENT_URI,
                values,
                "${Telephony.Sms.ADDRESS} = ? AND ${Telephony.Sms.READ} = 0",
                arrayOf(address)
            )
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun deleteSmsThread(address: String): Boolean {
        if (address.isBlank()) return false
        return try {
            val deleted = contentResolver.delete(
                Telephony.Sms.CONTENT_URI,
                "${Telephony.Sms.ADDRESS} = ?",
                arrayOf(address)
            )
            deleted > 0
        } catch (_: Exception) {
            false
        }
    }

    private fun deleteSmsMessage(messageId: String): Boolean {
        val id = messageId.trim()
        if (id.isEmpty() || id.toLongOrNull() == null) return false
        return try {
            val deleted = contentResolver.delete(
                Telephony.Sms.CONTENT_URI,
                "${Telephony.Sms._ID} = ?",
                arrayOf(id)
            )
            deleted > 0
        } catch (_: Exception) {
            false
        }
    }

    private fun resolveSmsManager(): SmsManager? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val base = getSystemService(SmsManager::class.java)
                val defaultSubId = SubscriptionManager.getDefaultSmsSubscriptionId()
                if (base != null && defaultSubId != SubscriptionManager.INVALID_SUBSCRIPTION_ID) {
                    base.createForSubscriptionId(defaultSubId)
                } else {
                    base
                }
            } else {
                @Suppress("DEPRECATION")
                SmsManager.getDefault()
            }
        } catch (_: Exception) {
            try {
                @Suppress("DEPRECATION")
                SmsManager.getDefault()
            } catch (_: Exception) {
                null
            }
        }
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
            val smsManager = resolveSmsManager()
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
            if (isDefaultSmsApp()) {
                try {
                    val values = ContentValues().apply {
                        put(Telephony.Sms.ADDRESS, address)
                        put(Telephony.Sms.BODY, body)
                        put(Telephony.Sms.DATE, System.currentTimeMillis())
                        put(Telephony.Sms.READ, 1)
                        put(Telephony.Sms.SEEN, 1)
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
                clipData = ClipData.newRawUri("Salag Warning Card", contentUri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val chooser = Intent.createChooser(shareIntent, "Share Salag Warning Card").apply {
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
