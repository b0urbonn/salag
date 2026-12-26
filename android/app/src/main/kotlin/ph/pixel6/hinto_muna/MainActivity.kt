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
import android.net.VpnService
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import android.provider.CallLog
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
import io.flutter.plugin.common.BinaryMessenger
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
        private const val TAG = "GuardiaMainActivity"
        private const val BRIDGE_CHANNEL = "ph.pixel6.hinto_muna/bridge"
        private const val SHARED_TEXT_CHANNEL = "ph.pixel6.hinto_muna/shared_text"
        private const val SHARED_IMAGE_CHANNEL = "ph.pixel6.hinto_muna/shared_image"
        private const val SMS_EVENTS_CHANNEL = "ph.pixel6.hinto_muna/sms_events"
        private const val CALL_GUARD_EVENTS_CHANNEL = "ph.pixel6.hinto_muna/call_guard_events"
        private const val NAV_EVENTS_CHANNEL = "ph.pixel6.hinto_muna/nav_events"
        private const val LLM_EVENTS_CHANNEL = "ph.pixel6.hinto_muna/llm_events"
        private const val SQL_BIND_CHUNK_SIZE = 200
        private const val MAX_SMS_THREADS = 120
        private const val MAX_SMS_ROWS_SCANNED = 4000
        private const val MAX_MESSAGES_PER_THREAD = 300
        private const val REQ_SMS_PERMISSIONS = 4101
        private const val REQ_DEFAULT_SMS_ROLE = 4102
        private const val REQ_MEDIA_PROJECTION = 4103
        private const val REQ_PICK_IMAGE = 4104
        private const val REQ_PICK_CHAT_IMAGE = 4105
        private const val REQ_CALL_SCREENING_ROLE = 4106
        private const val REQ_WEB_GUARD_VPN = 4107
        private const val REQ_CALL_LOG_PERMISSION = 4108
        private const val MAX_DEVICE_CALL_LOGS = 500
        private const val MAX_DECODE_PIXELS = 1_500_000L
        const val CALL_GUARD_PREVIEWS_DIR = "call_guard_previews"
        const val CHAT_IMAGES_DIR = "chat_images"
        private const val PREVIEW_MAX_LONG_EDGE = 720
        private const val CHAT_IMAGE_MAX_LONG_EDGE = 1280
        private const val PHOTO_PREVIEW_JPEG_QUALITY = 84

        private val mainHandler = Handler(Looper.getMainLooper())
        @Volatile
        private var liveSmsEventSink: EventChannel.EventSink? = null
        @Volatile
        private var callGuardEventSink: EventChannel.EventSink? = null
        @Volatile
        private var llmEventSink: EventChannel.EventSink? = null

        // Exposed so GuardiaBubbleService can invoke Dart methods (e.g.
        // bubbleScanText) while the app is backgrounded but its Flutter
        // engine is still alive. Null-safe: callers must handle a dead
        // engine (app swiped away) by falling back to an Activity intent.
        @Volatile
        var bridgeBinaryMessenger: BinaryMessenger? = null
            private set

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

        fun hasCallGuardEventListener(): Boolean = callGuardEventSink != null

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
    private val smsIoExecutor = Executors.newSingleThreadExecutor()
    private val webGuardIoExecutor = Executors.newSingleThreadExecutor()
    @Volatile
    private var initialSharedText: String? = null
    @Volatile
    private var initialSharedImagePath: String? = null
    @Volatile
    private var initialSmsAlertInspect: Map<String, String?>? = null
    private var initialSmsTarget: String? = null
    private var initialOpenCallGuard: Boolean = false
    private var initialBubbleNavType: String? = null
    private var sharedTextEventSink: EventChannel.EventSink? = null
    private var sharedImageEventSink: EventChannel.EventSink? = null
    private var navEventSink: EventChannel.EventSink? = null
    private var pendingPermissionResult: MethodChannel.Result? = null
    private var pendingCallLogPermissionResult: MethodChannel.Result? = null
    private var pendingRoleResult: MethodChannel.Result? = null
    private var pendingMediaProjectionResult: MethodChannel.Result? = null
    private var pendingPickImageResult: MethodChannel.Result? = null
    private var pendingPickChatImageResult: MethodChannel.Result? = null
    private var pendingCallScreeningResult: MethodChannel.Result? = null
    private val webGuardResultLock = Any()
    private var pendingWebGuardVpnResult: MethodChannel.Result? = null
    private var attachedBinaryMessenger: BinaryMessenger? = null

    private fun getOrCreateLlmEngine(): GuardiaLlmEngine {
        val engine = GuardiaLlmEngine.getInstance(applicationContext)
        engine.setEventEmitter { payload ->
            mainHandler.post {
                llmEventSink?.success(payload)
            }
        }
        return engine
    }

    override fun onResume() {
        super.onResume()
        val inMultiWindow = Build.VERSION.SDK_INT >= Build.VERSION_CODES.N && isInMultiWindowMode
        CallGuardService.isAppForegroundFullScreen = !inMultiWindow
    }

    override fun onPause() {
        CallGuardService.isAppForegroundFullScreen = false
        super.onPause()
    }

    override fun onTrimMemory(level: Int) {
        super.onTrimMemory(level)
        GuardiaLlmEngine.getInstance(applicationContext).onLowMemoryTrim(level)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        SmsReceiver.ensureNotificationChannels(this)
        // Resume the Floating Deepfake Bubble if the user left it enabled —
        // the service is not sticky across process death/reboot. It also
        // runs while "hidden" so the notification's Show action still works.
        if (!GuardiaBubbleService.isServiceRunning &&
            GuardiaBubbleService.isEnabled(this) &&
            canDrawOverlays()
        ) {
            try {
                ContextCompat.startForegroundService(
                    this,
                    Intent(this, GuardiaBubbleService::class.java),
                )
            } catch (e: Exception) {
                Log.w(TAG, "Could not resume bubble service", e)
            }
        }
        handleIncomingIntent(intent, isColdStart = true)
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        handleIncomingIntent(intent, isColdStart = false)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        attachedBinaryMessenger = messenger
        bridgeBinaryMessenger = messenger

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, BRIDGE_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "consumeInitialSharedText" -> {
                        val text = initialSharedText
                        initialSharedText = null
                        result.success(text)
                    }
                    "consumeInitialSharedImage" -> {
                        val img = initialSharedImagePath
                        initialSharedImagePath = null
                        result.success(img)
                    }
                    "consumeInitialSmsTarget" -> {
                        val target = initialSmsTarget
                        initialSmsTarget = null
                        result.success(target)
                    }
                    "consumeInitialOpenCallGuard" -> {
                        val open = initialOpenCallGuard
                        initialOpenCallGuard = false
                        result.success(open)
                    }
                    "consumeInitialBubbleNav" -> {
                        val type = initialBubbleNavType
                        initialBubbleNavType = null
                        result.success(type)
                    }
                    "consumeInitialSmsAlertInspect" -> {
                        val payload = initialSmsAlertInspect
                        initialSmsAlertInspect = null
                        result.success(payload)
                    }
                    "moveTaskToBack" -> {
                        val moved = runCatching { moveTaskToBack(true) }.getOrDefault(false)
                        result.success(moved)
                    }
                    "loadNativeSmsAlerts" -> runAsyncOnSmsIo(result, emptyList<Map<String, Any?>>()) {
                        SmsReceiver.loadNativeSmsAlerts(applicationContext)
                    }
                    "clearNativeSmsAlerts" -> {
                        SmsReceiver.clearNativeSmsAlerts(applicationContext)
                        result.success(true)
                    }
                    "shareWarningCardPng" -> handleShareWarningCardPng(call, result)
                    "openDialer" -> handleOpenDialer(call, result)
                    "openSystemDialer" -> handleOpenSystemDialer(result)
                    "openSmsComposer" -> handleOpenSmsComposer(call, result)
                    "openExternalUrl" -> handleOpenExternalUrl(call, result)
                    "openPlayStoreListing" -> handleOpenPlayStoreListing(result)
                    "getSmsStatus" -> result.success(buildSmsStatusMap())
                    "getDistributionChannel" -> result.success(BuildConfig.DISTRIBUTION_CHANNEL)
                    "getBubbleStatus" -> result.success(
                        mapOf(
                            "enabled" to GuardiaBubbleService.isEnabled(this),
                            "hidden" to GuardiaBubbleService.isHidden(this),
                            "hasOverlayPermission" to canDrawOverlays(),
                        )
                    )
                    "setBubbleEnabled" -> {
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        result.success(handleSetBubbleEnabled(enabled))
                    }
                    "setBubbleHidden" -> {
                        val hidden = call.argument<Boolean>("hidden") ?: false
                        result.success(handleSetBubbleHidden(hidden))
                    }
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
                    "loadSmsThreads" -> runAsyncOnSmsIo(result, emptyList<Map<String, Any?>>()) {
                        loadSmsThreads()
                    }
                    "loadSmsThreadMessages" -> {
                        val address = call.argument<String>("address") ?: ""
                        val threadId = (call.argument<Number>("threadId"))?.toLong()
                        runAsyncOnSmsIo(result, emptyList<Map<String, Any>>()) {
                            loadSmsThreadMessages(address, threadId)
                        }
                    }
                    "loadContacts" -> runAsyncOnSmsIo(result, emptyList<Map<String, String>>()) {
                        loadContacts()
                    }
                    "markThreadRead" -> {
                        val address = call.argument<String>("address") ?: ""
                        val threadId = (call.argument<Number>("threadId"))?.toLong()
                        runAsyncOnSmsIo(result, false) {
                            markThreadRead(address, threadId)
                        }
                    }
                    "markThreadsRead" -> {
                        val addresses = (call.argument<List<*>>("addresses") ?: emptyList<Any?>())
                            .mapNotNull { it?.toString()?.trim()?.takeIf { s -> s.isNotEmpty() } }
                        val threadIds = (call.argument<List<*>>("threadIds") ?: emptyList<Any?>())
                            .mapNotNull { (it as? Number)?.toLong()?.takeIf { id -> id > 0L } }
                        runAsyncOnSmsIo(result, 0) {
                            markThreadsRead(addresses, threadIds)
                        }
                    }
                    "deleteSmsThread" -> {
                        val address = call.argument<String>("address") ?: ""
                        val threadId = (call.argument<Number>("threadId"))?.toLong()
                        runAsyncOnSmsIo(result, false) {
                            deleteSmsThread(address, threadId)
                        }
                    }
                    "deleteSmsThreads" -> {
                        val addresses = (call.argument<List<*>>("addresses") ?: emptyList<Any?>())
                            .mapNotNull { it?.toString()?.trim()?.takeIf { s -> s.isNotEmpty() } }
                        val threadIds = (call.argument<List<*>>("threadIds") ?: emptyList<Any?>())
                            .mapNotNull { (it as? Number)?.toLong()?.takeIf { id -> id > 0L } }
                        runAsyncOnSmsIo(result, 0) {
                            deleteSmsThreads(addresses, threadIds)
                        }
                    }
                    "deleteSmsMessage" -> {
                        val messageId = call.argument<String>("messageId") ?: ""
                        runAsyncOnSmsIo(result, false) {
                            deleteSmsMessage(messageId)
                        }
                    }
                    "deleteSmsMessages" -> {
                        val messageIds = (call.argument<List<*>>("messageIds") ?: emptyList<Any?>())
                            .mapNotNull { it?.toString()?.trim()?.takeIf { s -> s.isNotEmpty() } }
                        runAsyncOnSmsIo(result, 0) {
                            deleteSmsMessages(messageIds)
                        }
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
                    "pickChatImage" -> handlePickChatImage(result)
                    "scanImagePathForDeepfake" -> handleScanImagePathForDeepfake(call, result)
                    "deleteCallGuardPreview" -> handleDeleteCallGuardPreview(call, result)
                    "clearCallGuardPreviews" -> handleClearCallGuardPreviews(result)
                    "clearChatImages" -> handleClearChatImages(result)
                    "llmIsModelLoaded" -> {
                        result.success(getOrCreateLlmEngine().isModelLoaded())
                    }
                    "llmGetLoadedModelPath" -> {
                        result.success(getOrCreateLlmEngine().getLoadedModelPath())
                    }
                    "llmGetDeviceInfo" -> {
                        result.success(getOrCreateLlmEngine().getDeviceInfo())
                    }
                    "llmLoadModel" -> {
                        @Suppress("UNCHECKED_CAST")
                        val cfg = (call.arguments as? Map<String, Any?>) ?: emptyMap()
                        getOrCreateLlmEngine().loadModel(cfg) { ok, err ->
                            mainHandler.post {
                                if (ok) {
                                    result.success(true)
                                } else {
                                    result.error("ERR_LLM_LOAD", err ?: "Failed to load model", null)
                                }
                            }
                        }
                    }
                    "llmUnloadModel" -> {
                        getOrCreateLlmEngine().unloadModel {
                            mainHandler.post { result.success(true) }
                        }
                    }
                    "llmGenerateResponse" -> {
                        @Suppress("UNCHECKED_CAST")
                        val args = (call.arguments as? Map<String, Any?>) ?: emptyMap()
                        getOrCreateLlmEngine().generateResponse(args) { text, err ->
                            mainHandler.post {
                                if (text != null) {
                                    result.success(text)
                                } else {
                                    result.error("ERR_LLM_GEN", err ?: "Generation failed", null)
                                }
                            }
                        }
                    }
                    "llmCancelGeneration" -> {
                        getOrCreateLlmEngine().cancelGeneration()
                        result.success(true)
                    }
                    "llmResetConversation" -> {
                        getOrCreateLlmEngine().resetConversation()
                        result.success(true)
                    }
                    "getCallScreeningStatus" -> result.success(buildCallScreeningStatusMap())
                    "requestCallScreeningRole" -> handleRequestCallScreeningRole(result)
                    "syncCallBlockConfig" -> handleSyncCallBlockConfig(call, result)
                    "loadNativeBlockedCallLogs" -> result.success(loadNativeBlockedCallLogs())
                    "clearNativeBlockedCallLogs" -> result.success(clearNativeBlockedCallLogs())
                    "getCallLogStatus" -> result.success(buildCallLogStatusMap())
                    "requestCallLogPermission" -> handleRequestCallLogPermission(result)
                    "loadDeviceCallLogs" -> runAsyncOnSmsIo(result, emptyList<Map<String, Any?>>()) {
                        loadDeviceCallLogs()
                    }
                    "getWebGuardStatus" -> runAsyncOnWebGuardIo(result, emptyMap<String, Any>()) {
                        GuardiaWebGuardVpnService.getStatusMap(applicationContext)
                    }
                    "getWebGuardFilterLists" -> result.success(
                        WebGuardFilterListManager.getAllListsInfo(applicationContext)
                    )
                    "toggleWebGuardFilterList" -> {
                        val listId = call.argument<String>("id").orEmpty()
                        val enabled = call.argument<Boolean>("enabled") ?: false
                        runAsyncOnWebGuardIo(result, emptyList<Map<String, Any>>()) {
                            WebGuardFilterListManager.toggleList(applicationContext, listId, enabled)
                        }
                    }
                    "refreshWebGuardFilterLists" -> {
                        val targetId = call.argument<String>("id")?.trim()?.ifEmpty { null }
                        val onlyIfStaleMs = (call.argument<Number>("onlyIfStaleMs"))?.toLong() ?: 0L
                        runAsyncOnWebGuardIo(result, emptyMap<String, Any>()) {
                            WebGuardFilterListManager.refreshLists(
                                context = applicationContext,
                                targetListId = targetId,
                                onlyIfStaleMs = onlyIfStaleMs
                            )
                        }
                    }
                    "addCustomWebGuardFilterList" -> {
                        val name = call.argument<String>("name").orEmpty()
                        val url = call.argument<String>("url").orEmpty()
                        runAsyncOnWebGuardIo(result, mapOf("ok" to false, "error" to "Failed to add list")) {
                            WebGuardFilterListManager.addCustomList(applicationContext, name, url)
                        }
                    }
                    "removeCustomWebGuardFilterList" -> {
                        val listId = call.argument<String>("id").orEmpty()
                        runAsyncOnWebGuardIo(result, emptyList<Map<String, Any>>()) {
                            WebGuardFilterListManager.removeCustomList(applicationContext, listId)
                        }
                    }
                    "startWebGuard" -> handleStartWebGuard(result)
                    "stopWebGuard" -> {
                        GuardiaWebGuardVpnService.stop(applicationContext)
                        result.success(true)
                    }
                    "syncWebGuardConfig" -> handleSyncWebGuardConfig(call, result)
                    "pauseWebGuard" -> {
                        val minutes = (call.argument<Number>("durationMinutes"))?.toInt() ?: 0
                        result.success(
                            GuardiaWebGuardVpnService.setPauseDuration(applicationContext, minutes)
                        )
                    }
                    "runWebGuardDnsSelfTest" -> {
                        result.success(
                            GuardiaWebGuardVpnService.runDnsSelfTest(applicationContext)
                        )
                    }
                    "scanOemAdwarePackages" -> {
                        runAsyncOnSmsIo(result, emptyMap<String, Any>()) {
                            OemAdwareScanner.scanDevice(applicationContext)
                        }
                    }
                    "openAndroidSettingsTarget" -> {
                        val target = call.argument<String>("target").orEmpty()
                        val pkg = call.argument<String>("packageName")
                        result.success(
                            OemAdwareScanner.openAndroidSettingsTarget(this, target, pkg)
                        )
                    }
                    "requestUninstallPackage" -> {
                        val pkg = call.argument<String>("packageName").orEmpty()
                        result.success(
                            OemAdwareScanner.requestUninstallPackage(this, pkg)
                        )
                    }
                    "loadWebGuardLogs" -> result.success(
                        GuardiaWebGuardVpnService.loadLogs(applicationContext)
                    )
                    "clearWebGuardLogs" -> result.success(
                        GuardiaWebGuardVpnService.clearLogs(applicationContext)
                    )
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
                    val missedDetections = CallGuardService.drainPendingDetectionEvents()
                    if (missedDetections.isNotEmpty()) {
                        mainHandler.post {
                            for (evt in missedDetections) {
                                events?.success(evt)
                            }
                        }
                    }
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

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, NAV_EVENTS_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    navEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    navEventSink = null
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, SHARED_IMAGE_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    sharedImageEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    sharedImageEventSink = null
                }
            })

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, LLM_EVENTS_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    llmEventSink = events
                }

                override fun onCancel(arguments: Any?) {
                    llmEventSink = null
                }
            })
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        if (bridgeBinaryMessenger === messenger) {
            bridgeBinaryMessenger = null
        }
        if (attachedBinaryMessenger === messenger) {
            attachedBinaryMessenger = null
        }
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onDestroy() {
        attachedBinaryMessenger?.let { messenger ->
            if (bridgeBinaryMessenger === messenger) {
                bridgeBinaryMessenger = null
            }
            attachedBinaryMessenger = null
        }
        CallGuardService.isAppForegroundFullScreen = false
        takePendingWebGuardVpnResult()
        // Keep GuardiaLlmEngine singleton alive across Activity recreations so loaded
        // multi-GB on-device weights stay warm; only detach the stale EventSink.
        llmEventSink = null
        imageScanExecutor.shutdownNow()
        smsIoExecutor.shutdownNow()
        webGuardIoExecutor.shutdownNow()
        super.onDestroy()
    }

    private fun <T> runAsyncOnWebGuardIo(
        result: MethodChannel.Result,
        fallback: T,
        block: () -> T
    ) {
        try {
            webGuardIoExecutor.execute {
                val value = try {
                    block()
                } catch (e: Exception) {
                    Log.w(TAG, "Background Web Guard I/O failed", e)
                    fallback
                }
                mainHandler.post {
                    runCatching { result.success(value) }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Could not enqueue Web Guard I/O task", e)
            runCatching { result.success(fallback) }
        }
    }

    private fun <T> runAsyncOnSmsIo(
        result: MethodChannel.Result,
        fallback: T,
        block: () -> T
    ) {
        try {
            smsIoExecutor.execute {
                val value = try {
                    block()
                } catch (e: Exception) {
                    Log.w(TAG, "Background SMS I/O failed", e)
                    fallback
                }
                mainHandler.post {
                    runCatching { result.success(value) }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Could not enqueue SMS I/O task", e)
            runCatching { result.success(fallback) }
        }
    }

    private fun handleIncomingIntent(intent: Intent?, isColdStart: Boolean) {
        if (intent == null) return
        if ((intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY) != 0) return

        // 0a. Floating Deepfake Bubble toolbar actions -> open CallGuardScreen
        //     ("open_app") or open + auto-start detection ("start_detection").
        val bubbleAction = intent.getStringExtra(GuardiaBubbleService.EXTRA_BUBBLE_ACTION)
        if (!bubbleAction.isNullOrEmpty()) {
            intent.removeExtra(GuardiaBubbleService.EXTRA_BUBBLE_ACTION)
            val navType = when (bubbleAction) {
                GuardiaBubbleService.ACTION_START_DETECTION -> "start_call_guard"
                GuardiaBubbleService.ACTION_SHOW_ALERT_RESULT -> "open_call_guard_alert"
                else -> "open_call_guard"
            }
            deliverNavEvent(navType, isColdStart)
            return
        }

        // 0b. Tap on Call Guard floating HUD pill or ongoing notification -> open CallGuardScreen
        if (intent.getBooleanExtra(CallGuardService.EXTRA_OPEN_CALL_GUARD, false)) {
            intent.removeExtra(CallGuardService.EXTRA_OPEN_CALL_GUARD)
            deliverCallGuardNav(isColdStart)
            return
        }

        // 1. Tap on Guardia scam alert notification -> inspect SMS body with preserved sender & sms source
        val alertBody = intent.getStringExtra(SmsReceiver.EXTRA_ALERT_SMS_BODY)?.trim()
        if (!alertBody.isNullOrEmpty()) {
            val sender = intent.getStringExtra(SmsReceiver.EXTRA_ALERT_SMS_SENDER)?.trim()
            intent.removeExtra(SmsReceiver.EXTRA_ALERT_SMS_BODY)
            intent.removeExtra(SmsReceiver.EXTRA_ALERT_SMS_SENDER)
            deliverSmsAlertInspectNav(alertBody, sender, isColdStart)
            return
        }

        // 2. Tap on regular SMS notification (sender without scam alert body) -> open thread
        val alertSender = intent.getStringExtra(SmsReceiver.EXTRA_ALERT_SMS_SENDER)?.trim()
        if (!alertSender.isNullOrEmpty()) {
            intent.removeExtra(SmsReceiver.EXTRA_ALERT_SMS_SENDER)
            deliverSmsTargetNav(alertSender, isColdStart)
            return
        }

        // 3. sms:/smsto:/mms:/mmsto: deep links (ACTION_SENDTO / ACTION_VIEW / ACTION_SEND)
        val smsTarget = extractSmsTarget(intent)
        if (!smsTarget.isNullOrEmpty()) {
            deliverSmsTargetNav(smsTarget, isColdStart)
            return
        }

        // 4. Standard Android Share-Sheet intake (`ACTION_SEND` text/plain or image/*)
        if (intent.action == Intent.ACTION_SEND && intent.type == "text/plain") {
            val text = extractSharedText(intent) ?: return
            deliverIncomingText(text, isColdStart)
        } else if (intent.action == Intent.ACTION_SEND && intent.type?.startsWith("image/") == true) {
            @Suppress("DEPRECATION")
            val imageUri = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
                intent.getParcelableExtra(Intent.EXTRA_STREAM, Uri::class.java)
            } else {
                intent.getParcelableExtra(Intent.EXTRA_STREAM)
            }
            if (imageUri != null) {
                copyChatImageAsync(imageUri) { savedPath ->
                    if (savedPath != null) {
                        deliverIncomingImage(savedPath)
                    }
                }
            }
        }
    }

    private fun deliverIncomingImage(path: String) {
        mainHandler.post {
            val sink = sharedImageEventSink
            if (sink != null) {
                sink.success(path)
            } else {
                initialSharedImagePath = path
            }
        }
    }

    private fun deliverCallGuardNav(isColdStart: Boolean) {
        deliverNavEvent("open_call_guard", isColdStart)
    }

    private fun deliverNavEvent(type: String, isColdStart: Boolean) {
        fun storeInitial() {
            when (type) {
                "open_call_guard" -> initialOpenCallGuard = true
                else -> initialBubbleNavType = type
            }
        }
        if (isColdStart) {
            storeInitial()
            return
        }
        mainHandler.post {
            val sink = navEventSink
            if (sink != null) {
                sink.success(mapOf("type" to type))
            } else {
                storeInitial()
            }
        }
    }

    private fun handleSetBubbleEnabled(enabled: Boolean): Boolean {
        val prefs = GuardiaBubbleService.prefs(this)
        if (!enabled) {
            prefs.edit()
                .putBoolean(GuardiaBubbleService.KEY_ENABLED, false)
                .putBoolean(GuardiaBubbleService.KEY_HIDDEN, false)
                .apply()
            stopService(Intent(this, GuardiaBubbleService::class.java))
            return true
        }
        if (!canDrawOverlays()) {
            // Permission missing/revoked: keep stored pref off, report failure
            // so Settings can show the grant-required state.
            prefs.edit()
                .putBoolean(GuardiaBubbleService.KEY_ENABLED, false)
                .putBoolean(GuardiaBubbleService.KEY_HIDDEN, false)
                .apply()
            return false
        }
        prefs.edit()
            .putBoolean(GuardiaBubbleService.KEY_ENABLED, true)
            .putBoolean(GuardiaBubbleService.KEY_HIDDEN, false)
            .apply()
        try {
            ContextCompat.startForegroundService(
                this,
                Intent(this, GuardiaBubbleService::class.java),
            )
            return true
        } catch (e: Exception) {
            Log.w(TAG, "Could not start bubble service", e)
            prefs.edit()
                .putBoolean(GuardiaBubbleService.KEY_ENABLED, false)
                .putBoolean(GuardiaBubbleService.KEY_HIDDEN, false)
                .apply()
            return false
        }
    }

    private fun handleSetBubbleHidden(hidden: Boolean): Boolean {
        GuardiaBubbleService.prefs(this).edit()
            .putBoolean(GuardiaBubbleService.KEY_HIDDEN, hidden)
            .apply()
        return try {
            if (GuardiaBubbleService.isServiceRunning) {
                startService(
                    Intent(this, GuardiaBubbleService::class.java)
                        .setAction(GuardiaBubbleService.ACTION_SET_HIDDEN)
                        .putExtra(GuardiaBubbleService.EXTRA_HIDDEN, hidden)
                )
            } else if (!hidden && GuardiaBubbleService.isEnabled(this) &&
                canDrawOverlays()
            ) {
                ContextCompat.startForegroundService(
                    this,
                    Intent(this, GuardiaBubbleService::class.java),
                )
            }
            true
        } catch (e: Exception) {
            Log.w(TAG, "Could not update bubble hidden state", e)
            false
        }
    }

    private fun deliverSmsTargetNav(target: String, isColdStart: Boolean) {
        val sink = navEventSink
        if (isColdStart || sink == null) {
            initialSmsTarget = target
        } else {
            mainHandler.post {
                navEventSink?.success(
                    mapOf(
                        "type" to "open_sms_thread",
                        "address" to target
                    )
                )
            }
        }
    }

    private fun deliverSmsAlertInspectNav(body: String, sender: String?, isColdStart: Boolean) {
        val sink = navEventSink
        if (isColdStart || sink == null) {
            initialSmsAlertInspect = mapOf("body" to body, "sender" to sender)
        } else {
            mainHandler.post {
                navEventSink?.success(
                    mapOf(
                        "type" to "inspect_sms_alert",
                        "body" to body,
                        "sender" to sender
                    )
                )
            }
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

        // Google Play Default SMS Handler compliance: SMS access is active only
        // while Guardia actively holds ROLE_SMS.
        return mapOf(
            "isDefaultSms" to isDefault,
            "hasSmsPermissions" to (isDefault && hasRead && hasReceive),
            "canSendSms" to (isDefault && hasSend),
            "hasNotificationPermission" to hasNotif,
            "hasContactsPermission" to hasContacts,
            "autoAlertEnabled" to autoAlert
        )
    }

    private fun shouldExplainRuntimePermissions(permissions: List<String>): Boolean {
        return permissions.any { permission ->
            ActivityCompat.shouldShowRequestPermissionRationale(this, permission)
        }
    }

    private fun showPermissionRationale(missingPermissions: List<String>) {
        // Rationale and prominent disclosure are presented in Flutter before invoking
        // runtime permission prompts; log rationale state for diagnostics.
        if (shouldExplainRuntimePermissions(missingPermissions)) {
            Log.i(TAG, "Runtime permission explanation active for: ${missingPermissions.joinToString()}")
        }
    }

    private fun handleRequestSmsPermissions(result: MethodChannel.Result) {
        // Google Play Default SMS Handler policy: prompt user to set Default SMS
        // handler BEFORE requesting/using restricted SMS permissions.
        if (!isDefaultSmsApp()) {
            handleRequestDefaultSmsRole(result)
            return
        }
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
        showPermissionRationale(missing)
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
            pendingRoleResult = null
            result.success(buildSmsStatusMap())
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        when (requestCode) {
            REQ_SMS_PERMISSIONS -> {
                val pending = pendingPermissionResult
                pendingPermissionResult = null
                pending?.success(buildSmsStatusMap())
            }
            REQ_CALL_LOG_PERMISSION -> {
                val pending = pendingCallLogPermissionResult
                pendingCallLogPermissionResult = null
                pending?.success(buildCallLogStatusMap())
            }
        }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        when (requestCode) {
            REQ_DEFAULT_SMS_ROLE -> {
                val pending = pendingRoleResult
                pendingRoleResult = null
                pending?.success(buildSmsStatusMap())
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
            REQ_PICK_CHAT_IMAGE -> {
                val pending = pendingPickChatImageResult
                pendingPickChatImageResult = null
                val imageUri = data?.data
                    ?: data?.clipData?.takeIf { it.itemCount > 0 }?.getItemAt(0)?.uri
                if (resultCode != RESULT_OK || imageUri == null || pending == null) {
                    pending?.success(null)
                    return
                }
                copyChatImageAsync(imageUri) { savedPath ->
                    mainHandler.post { runCatching { pending.success(savedPath) } }
                }
            }
            REQ_CALL_SCREENING_ROLE -> {
                val pending = pendingCallScreeningResult
                pendingCallScreeningResult = null
                pending?.success(buildCallScreeningStatusMap())
            }
            REQ_WEB_GUARD_VPN -> {
                val pending = takePendingWebGuardVpnResult()
                if (resultCode == RESULT_OK) {
                    val started = GuardiaWebGuardVpnService.start(applicationContext)
                    replyWebGuardVpnResult(
                        pending,
                        buildWebGuardStartReply(started = started, denied = !started)
                    )
                } else {
                    replyWebGuardVpnResult(
                        pending,
                        buildWebGuardStartReply(started = false, denied = true)
                    )
                }
            }
        }
    }

    private fun buildWebGuardStartReply(started: Boolean, denied: Boolean): Map<String, Any> {
        val status = GuardiaWebGuardVpnService.getStatusMap(applicationContext).toMutableMap()
        status["started"] = started
        status["denied"] = denied
        return status
    }

    private fun replyWebGuardVpnResult(
        result: MethodChannel.Result?,
        payload: Map<String, Any>
    ) {
        if (result == null) return
        mainHandler.post {
            runCatching { result.success(payload) }
        }
    }

    private fun takePendingWebGuardVpnResult(): MethodChannel.Result? {
        return synchronized(webGuardResultLock) {
            val pending = pendingWebGuardVpnResult
            pendingWebGuardVpnResult = null
            pending
        }
    }

    private fun replacePendingWebGuardVpnResult(
        next: MethodChannel.Result
    ): MethodChannel.Result? {
        return synchronized(webGuardResultLock) {
            val stale = pendingWebGuardVpnResult
            pendingWebGuardVpnResult = next
            stale
        }
    }

    private fun handleStartWebGuard(result: MethodChannel.Result) {
        try {
            val vpnIntent = VpnService.prepare(this)
            if (vpnIntent == null) {
                val started = GuardiaWebGuardVpnService.start(applicationContext)
                result.success(buildWebGuardStartReply(started = started, denied = false))
                return
            }
            val stale = replacePendingWebGuardVpnResult(result)
            if (stale != null) {
                replyWebGuardVpnResult(
                    stale,
                    buildWebGuardStartReply(started = false, denied = true)
                )
            }
            @Suppress("DEPRECATION")
            startActivityForResult(vpnIntent, REQ_WEB_GUARD_VPN)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to prepare or start Guardia Web Guard VPN", e)
            val pending = takePendingWebGuardVpnResult()
            if (pending != null && pending !== result) {
                replyWebGuardVpnResult(
                    pending,
                    buildWebGuardStartReply(started = false, denied = true)
                )
            }
            runCatching {
                result.success(buildWebGuardStartReply(started = false, denied = true))
            }
        }
    }

    private fun handleSyncWebGuardConfig(call: MethodCall, result: MethodChannel.Result) {
        try {
            val customDomains = (call.argument<List<*>>("customDomains") ?: emptyList<Any?>())
                .mapNotNull { it?.toString()?.trim()?.takeIf { s -> s.isNotEmpty() } }
            val gamblingDomains = (call.argument<List<*>>("gamblingDomains") ?: emptyList<Any?>())
                .mapNotNull { it?.toString()?.trim()?.takeIf { s -> s.isNotEmpty() } }
            val focusDomains = (call.argument<List<*>>("focusDomains") ?: emptyList<Any?>())
                .mapNotNull { it?.toString()?.trim()?.takeIf { s -> s.isNotEmpty() } }
            val allowlistDomains = (call.argument<List<*>>("allowlistDomains") ?: emptyList<Any?>())
                .mapNotNull { it?.toString()?.trim()?.takeIf { s -> s.isNotEmpty() } }
            val blockGamblingPack = call.argument<Boolean>("blockGamblingPack") ?: true
            val blockScamDgaPack = call.argument<Boolean>("blockScamDgaPack") ?: true
            val blockAutoInstallPack = call.argument<Boolean>("blockAutoInstallPack") ?: true
            val blockMalvertisingPack = call.argument<Boolean>("blockMalvertisingPack") ?: true
            val blockAdsTrackersPack = call.argument<Boolean>("blockAdsTrackersPack")
                ?: WebGuardRulePacks.isFullAdBlockSupported
            val pauseUntilEpochMs = (call.argument<Number>("pauseUntilEpochMs"))?.toLong()

            runAsyncOnWebGuardIo(result, false) {
                GuardiaWebGuardVpnService.saveConfig(
                    context = applicationContext,
                    customDomains = customDomains,
                    gamblingDomains = gamblingDomains,
                    focusDomains = focusDomains,
                    allowlistDomains = allowlistDomains,
                    blockGamblingPack = blockGamblingPack,
                    blockScamDgaPack = blockScamDgaPack,
                    blockAutoInstallPack = blockAutoInstallPack,
                    blockMalvertisingPack = blockMalvertisingPack,
                    blockAdsTrackersPack = blockAdsTrackersPack,
                    pauseUntilEpochMs = pauseUntilEpochMs
                )
                true
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to sync Web Guard config", e)
            result.success(false)
        }
    }

    private fun buildCallScreeningStatusMap(): Map<String, Any> {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            return mapOf("available" to false, "isDefaultScreening" to false)
        }
        return try {
            val roleManager = getSystemService(RoleManager::class.java)
            val available = roleManager?.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING) == true
            val held = available && roleManager.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)
            mapOf("available" to available, "isDefaultScreening" to held)
        } catch (_: Exception) {
            mapOf("available" to false, "isDefaultScreening" to false)
        }
    }

    private fun handleRequestCallScreeningRole(result: MethodChannel.Result) {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.Q) {
            result.success(buildCallScreeningStatusMap())
            return
        }
        try {
            val roleManager = getSystemService(RoleManager::class.java)
            if (roleManager == null || !roleManager.isRoleAvailable(RoleManager.ROLE_CALL_SCREENING)) {
                result.success(buildCallScreeningStatusMap())
                return
            }
            if (roleManager.isRoleHeld(RoleManager.ROLE_CALL_SCREENING)) {
                result.success(buildCallScreeningStatusMap())
                return
            }
            pendingCallScreeningResult?.success(buildCallScreeningStatusMap())
            pendingCallScreeningResult = result
            val intent = roleManager.createRequestRoleIntent(RoleManager.ROLE_CALL_SCREENING)
            @Suppress("DEPRECATION")
            startActivityForResult(intent, REQ_CALL_SCREENING_ROLE)
        } catch (_: Exception) {
            pendingCallScreeningResult = null
            result.success(buildCallScreeningStatusMap())
        }
    }

    private fun handleSyncCallBlockConfig(call: MethodCall, result: MethodChannel.Result) {
        try {
            val prefs = getSharedPreferences(
                GuardiaCallScreeningService.PREFS_NAME,
                Context.MODE_PRIVATE
            )
            val blockListEnabled = call.argument<Boolean>("blockBlocklist") ?: true
            val blockUnknown = call.argument<Boolean>("blockUnknownHidden") ?: false
            val blockScamCountries = call.argument<Boolean>("blockScamCountries") ?: false
            val blockIntl = call.argument<Boolean>("blockInternational") ?: false
            val blocked = (call.argument<List<*>>("blockedNumbers") ?: emptyList<Any?>())
                .mapNotNull { it?.toString()?.trim()?.takeIf { s -> s.isNotEmpty() } }
                .map { GuardiaCallScreeningService.normalizeDigits(it) }
                .filter { it.isNotEmpty() }
                .toSet()
            val blockedPrefixes = (call.argument<List<*>>("blockedPrefixes") ?: emptyList<Any?>())
                .mapNotNull { it?.toString()?.trim()?.removeSuffix("*")?.takeIf { s -> s.isNotEmpty() } }
                .map { GuardiaCallScreeningService.normalizeDigits(it) }
                .filter { it.isNotEmpty() }
                .toSet()
            val approved = (call.argument<List<*>>("approvedNumbers") ?: emptyList<Any?>())
                .mapNotNull { it?.toString()?.trim()?.takeIf { s -> s.isNotEmpty() } }
                .map { GuardiaCallScreeningService.normalizeDigits(it) }
                .filter { it.isNotEmpty() }
                .toSet()
            prefs.edit()
                .putBoolean(GuardiaCallScreeningService.KEY_BLOCK_LIST_ENABLED, blockListEnabled)
                .putBoolean(GuardiaCallScreeningService.KEY_BLOCK_UNKNOWN, blockUnknown)
                .putBoolean(GuardiaCallScreeningService.KEY_BLOCK_SCAM_COUNTRIES, blockScamCountries)
                .putBoolean(GuardiaCallScreeningService.KEY_BLOCK_INTL, blockIntl)
                .putStringSet(GuardiaCallScreeningService.KEY_BLOCKED_NUMBERS, blocked)
                .putStringSet(GuardiaCallScreeningService.KEY_BLOCKED_PREFIXES, blockedPrefixes)
                .putStringSet(GuardiaCallScreeningService.KEY_APPROVED_NUMBERS, approved)
                .apply()
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun clearNativeBlockedCallLogs(): Boolean {
        return GuardiaCallScreeningService.clearLogs(applicationContext)
    }

    private fun loadNativeBlockedCallLogs(): List<Map<String, Any?>> {
        return GuardiaCallScreeningService.loadLogs(applicationContext)
    }

    private fun buildCallLogStatusMap(): Map<String, Any> {
        val supported = BuildConfig.ENABLE_FULL_CALL_LOG
        val hasPermission = supported &&
            ContextCompat.checkSelfPermission(this, Manifest.permission.READ_CALL_LOG) == PackageManager.PERMISSION_GRANTED
        val hasContacts = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_CONTACTS
        ) == PackageManager.PERMISSION_GRANTED
        return mapOf(
            "supported" to supported,
            "hasPermission" to hasPermission,
            "hasContactsPermission" to hasContacts
        )
    }

    private fun handleRequestCallLogPermission(result: MethodChannel.Result) {
        if (!BuildConfig.ENABLE_FULL_CALL_LOG) {
            result.success(buildCallLogStatusMap())
            return
        }
        val perms = mutableListOf(Manifest.permission.READ_CALL_LOG)
        if (ContextCompat.checkSelfPermission(this, Manifest.permission.READ_CONTACTS) != PackageManager.PERMISSION_GRANTED) {
            perms.add(Manifest.permission.READ_CONTACTS)
        }
        val missing = perms.filter {
            ContextCompat.checkSelfPermission(this, it) != PackageManager.PERMISSION_GRANTED
        }
        if (missing.isEmpty()) {
            result.success(buildCallLogStatusMap())
            return
        }
        pendingCallLogPermissionResult?.success(buildCallLogStatusMap())
        pendingCallLogPermissionResult = result
        try {
            ActivityCompat.requestPermissions(this, missing.toTypedArray(), REQ_CALL_LOG_PERMISSION)
        } catch (e: Exception) {
            pendingCallLogPermissionResult = null
            result.success(buildCallLogStatusMap())
        }
    }

    private fun loadDeviceCallLogs(): List<Map<String, Any?>> {
        if (!BuildConfig.ENABLE_FULL_CALL_LOG) return emptyList()
        if (ContextCompat.checkSelfPermission(
                this,
                Manifest.permission.READ_CALL_LOG
            ) != PackageManager.PERMISSION_GRANTED
        ) {
            return emptyList()
        }

        val canReadContacts = ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.READ_CONTACTS
        ) == PackageManager.PERMISSION_GRANTED
        val contactCache = HashMap<String, String>()
        val results = ArrayList<Map<String, Any?>>(128)
        val projection = arrayOf(
            CallLog.Calls._ID,
            CallLog.Calls.NUMBER,
            CallLog.Calls.CACHED_NAME,
            CallLog.Calls.TYPE,
            CallLog.Calls.DATE,
            CallLog.Calls.DURATION,
            CallLog.Calls.NUMBER_PRESENTATION
        )

        try {
            contentResolver.query(
                CallLog.Calls.CONTENT_URI,
                projection,
                null,
                null,
                "${CallLog.Calls.DATE} DESC"
            )?.use { cursor ->
                val idxId = cursor.getColumnIndex(CallLog.Calls._ID)
                val idxNumber = cursor.getColumnIndex(CallLog.Calls.NUMBER)
                val idxName = cursor.getColumnIndex(CallLog.Calls.CACHED_NAME)
                val idxType = cursor.getColumnIndex(CallLog.Calls.TYPE)
                val idxDate = cursor.getColumnIndex(CallLog.Calls.DATE)
                val idxDuration = cursor.getColumnIndex(CallLog.Calls.DURATION)
                val idxPresentation = cursor.getColumnIndex(CallLog.Calls.NUMBER_PRESENTATION)

                while (cursor.moveToNext() && results.size < MAX_DEVICE_CALL_LOGS) {
                    val rowId = if (idxId >= 0) cursor.getLong(idxId) else results.size.toLong()
                    val rawNumber = if (idxNumber >= 0) cursor.getString(idxNumber)?.trim().orEmpty() else ""
                    val presentation = if (idxPresentation >= 0) {
                        cursor.getInt(idxPresentation)
                    } else {
                        CallLog.Calls.PRESENTATION_ALLOWED
                    }
                    val displayNumber = when {
                        presentation == CallLog.Calls.PRESENTATION_RESTRICTED -> "Private / Hidden Number"
                        presentation == CallLog.Calls.PRESENTATION_UNKNOWN -> "Unknown Caller"
                        presentation == CallLog.Calls.PRESENTATION_PAYPHONE -> "Payphone"
                        rawNumber.isEmpty() -> "Unknown / Hidden Number"
                        else -> rawNumber
                    }

                    val typeInt = if (idxType >= 0) cursor.getInt(idxType) else CallLog.Calls.INCOMING_TYPE
                    val callType = when (typeInt) {
                        CallLog.Calls.INCOMING_TYPE -> "incoming"
                        CallLog.Calls.OUTGOING_TYPE -> "outgoing"
                        CallLog.Calls.MISSED_TYPE -> "missed"
                        CallLog.Calls.REJECTED_TYPE -> "rejected"
                        CallLog.Calls.BLOCKED_TYPE -> "blocked"
                        CallLog.Calls.VOICEMAIL_TYPE -> "voicemail"
                        else -> "incoming"
                    }
                    val wasBlocked = typeInt == CallLog.Calls.BLOCKED_TYPE
                    val dateMs = if (idxDate >= 0) cursor.getLong(idxDate) else 0L
                    val durationSec = if (idxDuration >= 0) cursor.getInt(idxDuration).coerceAtLeast(0) else 0

                    var contactName = if (idxName >= 0) cursor.getString(idxName)?.trim()?.ifEmpty { null } else null
                    if (contactName == null && canReadContacts && rawNumber.any { it.isDigit() }) {
                        val key = normalizePhoneKey(rawNumber)
                        val cached = contactCache[key]
                        contactName = if (cached != null) {
                            cached.ifEmpty { null }
                        } else {
                            val resolved = SmsReceiver.resolveContactName(this, rawNumber).orEmpty()
                            contactCache[key] = resolved
                            resolved.ifEmpty { null }
                        }
                    }

                    val defaultReason = when (callType) {
                        "blocked" -> "Blocked call"
                        "missed" -> "Missed call"
                        "rejected" -> "Declined call"
                        "outgoing" -> "Outgoing call"
                        "voicemail" -> "Voicemail"
                        else -> "Incoming call"
                    }

                    results.add(
                        mapOf(
                            "id" to "devcall_$rowId",
                            "number" to displayNumber,
                            "contactName" to contactName,
                            "callType" to callType,
                            "durationSeconds" to durationSec,
                            "timestamp" to dateMs,
                            "wasBlocked" to wasBlocked,
                            "reason" to defaultReason,
                            "source" to "device_call_log"
                        )
                    )
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Failed reading Android device call log", e)
            return emptyList()
        }
        return results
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

    private fun handlePickChatImage(result: MethodChannel.Result) {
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

        pendingPickChatImageResult?.success(null)
        pendingPickChatImageResult = result
        for (pickIntent in candidates) {
            try {
                @Suppress("DEPRECATION")
                startActivityForResult(pickIntent, REQ_PICK_CHAT_IMAGE)
                return
            } catch (e: Exception) {
                Log.w(TAG, "Chat image picker failed for action=${pickIntent.action}", e)
            }
        }
        pendingPickChatImageResult = null
        result.success(null)
    }

    private fun copyChatImageAsync(uri: Uri, onDone: (String?) -> Unit) {
        val appContext = applicationContext
        try {
            imageScanExecutor.execute {
                var bitmap: Bitmap? = null
                var scaled: Bitmap? = null
                val outPath: String? = try {
                    bitmap = decodeSampledBitmap(appContext, uri)
                    if (bitmap != null) {
                        val dir = File(appContext.filesDir, CHAT_IMAGES_DIR)
                        if (!dir.exists()) dir.mkdirs()
                        val target = File(dir, "chat_${System.currentTimeMillis()}.jpg")
                        val longEdge = maxOf(bitmap.width, bitmap.height)
                        val toSave = if (longEdge > CHAT_IMAGE_MAX_LONG_EDGE) {
                            val scale = CHAT_IMAGE_MAX_LONG_EDGE.toFloat() / longEdge.toFloat()
                            val dstW = (bitmap.width * scale).roundToInt().coerceAtLeast(1)
                            val dstH = (bitmap.height * scale).roundToInt().coerceAtLeast(1)
                            Bitmap.createScaledBitmap(bitmap, dstW, dstH, true).also {
                                if (it !== bitmap) scaled = it
                            }
                        } else {
                            bitmap
                        }
                        val ok = FileOutputStream(target).use { out ->
                            val compressed = toSave.compress(Bitmap.CompressFormat.JPEG, 88, out)
                            out.flush()
                            compressed
                        }
                        if (ok) {
                            target.absolutePath
                        } else {
                            runCatching { target.delete() }
                            null
                        }
                    } else {
                        null
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to copy chat image from $uri", e)
                    null
                } finally {
                    runCatching { scaled?.recycle() }
                    runCatching { bitmap?.recycle() }
                }
                onDone(outPath)
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to enqueue chat image copy", e)
            onDone(null)
        }
    }

    private fun handleScanImagePathForDeepfake(call: MethodCall, result: MethodChannel.Result) {
        val rawPath = call.argument<String>("path")?.trim().orEmpty()
        if (rawPath.isEmpty()) {
            result.success(null)
            return
        }
        val appContext = applicationContext
        try {
            imageScanExecutor.execute {
                var bitmap: Bitmap? = null
                val scanResult: Map<String, Any?>? = try {
                    val allowedRoots = listOf(
                        File(appContext.filesDir, CHAT_IMAGES_DIR).canonicalFile,
                        File(appContext.filesDir, CALL_GUARD_PREVIEWS_DIR).canonicalFile,
                        appContext.cacheDir.canonicalFile
                    )
                    val targetFile = File(rawPath).canonicalFile
                    val isAllowedPath = allowedRoots.any { root ->
                        targetFile.path.startsWith(root.path + File.separator)
                    }
                    if (!isAllowedPath || !targetFile.isFile) {
                        Log.w(TAG, "Blocked deepfake scan outside allowed app directories: $rawPath")
                        null
                    } else {
                        bitmap = decodeSampledFile(targetFile)
                        if (bitmap != null) {
                            DeepfakeDetector(appContext).use { detector ->
                                detector.analyzeSingleBitmap(
                                    bitmap = bitmap,
                                    isRunning = CallGuardService.isRunning()
                                )
                            }
                        } else null
                    }
                } catch (e: Exception) {
                    Log.e(TAG, "Deepfake scan failed for chat image path: $rawPath", e)
                    null
                } finally {
                    runCatching { bitmap?.recycle() }
                }
                mainHandler.post { runCatching { result.success(scanResult) } }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Failed to enqueue chat image deepfake scan", e)
            result.success(null)
        }
    }

    private fun decodeSampledFile(file: File): Bitmap? {
        val bounds = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.absolutePath, bounds)
        if (bounds.outWidth <= 0 || bounds.outHeight <= 0) {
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
        val raw = BitmapFactory.decodeFile(file.absolutePath, decodeOpts) ?: return null

        val rotationDegrees = try {
            when (
                ExifInterface(file.absolutePath).getAttributeInt(
                    ExifInterface.TAG_ORIENTATION,
                    ExifInterface.ORIENTATION_NORMAL
                )
            ) {
                ExifInterface.ORIENTATION_ROTATE_90 -> 90f
                ExifInterface.ORIENTATION_ROTATE_180 -> 180f
                ExifInterface.ORIENTATION_ROTATE_270 -> 270f
                else -> 0f
            }
        } catch (_: Exception) {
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

    private fun handleClearChatImages(result: MethodChannel.Result) {
        try {
            val chatImagesDir = File(filesDir, CHAT_IMAGES_DIR).canonicalFile
            if (!chatImagesDir.exists()) {
                result.success(true)
                return
            }
            val prefix = chatImagesDir.path + File.separator
            var allDeleted = true
            chatImagesDir.listFiles()?.forEach { child ->
                val canonicalChild = child.canonicalFile
                if (canonicalChild.path.startsWith(prefix) && canonicalChild.isFile) {
                    if (!canonicalChild.delete()) {
                        allDeleted = false
                    }
                }
            }
            result.success(allDeleted)
        } catch (e: Exception) {
            Log.e(TAG, "Failed to clear chat images", e)
            result.success(false)
        }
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
        if (!isDefaultSmsApp() ||
            ContextCompat.checkSelfPermission(this, Manifest.permission.READ_SMS) != PackageManager.PERMISSION_GRANTED
        ) {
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
                while (cursor.moveToNext() && rowsScanned < MAX_SMS_ROWS_SCANNED) {
                    rowsScanned++
                    val address = cursor.getString(idxAddr)?.trim().orEmpty()
                    if (address.isEmpty()) continue
                    val rawThreadId = if (idxThread >= 0) cursor.getLong(idxThread) else 0L
                    val phoneKey = normalizePhoneKey(address)
                    val groupKey = if (rawThreadId > 0L) "tid:$rawThreadId" else "addr:$phoneKey"
                    val existing = threads[groupKey]
                    if (existing == null && threads.size >= MAX_SMS_THREADS) continue

                    val body = cursor.getString(idxBody)?.trim().orEmpty()
                    val date = cursor.getLong(idxDate)
                    val type = cursor.getInt(idxType)
                    val read = cursor.getInt(idxRead) == 1
                    val isUnreadIncoming = !read && type == Telephony.Sms.MESSAGE_TYPE_INBOX
                    val threadId = if (rawThreadId > 0L) rawThreadId else address.hashCode().toLong()

                    if (existing == null) {
                        val contactName: String? = if (canReadContacts) {
                            val cached = contactCache[phoneKey]
                            if (cached != null) {
                                cached.ifEmpty { null }
                            } else {
                                val resolved = SmsReceiver.resolveContactName(this, address).orEmpty()
                                contactCache[phoneKey] = resolved
                                resolved.ifEmpty { null }
                            }
                        } else {
                            null
                        }
                        threads[groupKey] = mutableMapOf(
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
        if (!isDefaultSmsApp() ||
            ContextCompat.checkSelfPermission(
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

    private fun addressVariants(raw: String): List<String> {
        val trimmed = raw.trim()
        if (trimmed.isEmpty()) return emptyList()
        val variants = linkedSetOf(trimmed)
        val cleaned = trimmed.filter { it.isDigit() || it == '+' }
        if (cleaned.isNotEmpty()) {
            variants.add(cleaned)
            when {
                cleaned.startsWith("+63") && cleaned.length == 13 -> {
                    variants.add("0${cleaned.substring(3)}")
                    variants.add(cleaned.substring(1))
                }
                cleaned.startsWith("63") && cleaned.length == 12 -> {
                    variants.add("+$cleaned")
                    variants.add("0${cleaned.substring(2)}")
                }
                cleaned.startsWith("09") && cleaned.length == 11 -> {
                    variants.add("+63${cleaned.substring(1)}")
                    variants.add("63${cleaned.substring(1)}")
                }
            }
        }
        return variants.toList()
    }

    private fun buildInClause(column: String, count: Int): String {
        val placeholders = List(count) { "?" }.joinToString(",")
        return "$column IN ($placeholders)"
    }

    private fun loadSmsThreadMessages(address: String, threadId: Long?): List<Map<String, Any>> {
        if ((address.isBlank() && (threadId == null || threadId <= 0L)) ||
            !isDefaultSmsApp() ||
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
        val selection: String
        val selectionArgs: Array<String>
        if (threadId != null && threadId > 0L) {
            selection = "${Telephony.Sms.THREAD_ID} = ?"
            selectionArgs = arrayOf(threadId.toString())
        } else {
            val variants = addressVariants(address)
            if (variants.isEmpty()) return emptyList()
            selection = buildInClause(Telephony.Sms.ADDRESS, variants.size)
            selectionArgs = variants.toTypedArray()
        }
        try {
            contentResolver.query(
                Telephony.Sms.CONTENT_URI,
                projection,
                selection,
                selectionArgs,
                "${Telephony.Sms.DATE} DESC"
            )?.use { cursor ->
                val idxId = cursor.getColumnIndex(Telephony.Sms._ID)
                val idxAddr = cursor.getColumnIndex(Telephony.Sms.ADDRESS)
                val idxBody = cursor.getColumnIndex(Telephony.Sms.BODY)
                val idxDate = cursor.getColumnIndex(Telephony.Sms.DATE)
                val idxType = cursor.getColumnIndex(Telephony.Sms.TYPE)
                if (idxId < 0 || idxBody < 0 || idxDate < 0 || idxType < 0) {
                    return emptyList()
                }

                while (cursor.moveToNext() && list.size < MAX_MESSAGES_PER_THREAD) {
                    val rowAddress = if (idxAddr >= 0) {
                        cursor.getString(idxAddr)?.trim().orEmpty().ifEmpty { address }
                    } else {
                        address
                    }
                    list.add(
                        mapOf(
                            "id" to cursor.getLong(idxId).toString(),
                            "address" to rowAddress,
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
        list.reverse()
        return list
    }

    private fun markThreadRead(address: String, threadId: Long?): Boolean {
        if ((address.isBlank() && (threadId == null || threadId <= 0L)) || !isDefaultSmsApp()) {
            return false
        }
        return try {
            val values = ContentValues().apply {
                put(Telephony.Sms.READ, 1)
                put(Telephony.Sms.SEEN, 1)
            }
            if (threadId != null && threadId > 0L) {
                contentResolver.update(
                    Telephony.Sms.Inbox.CONTENT_URI,
                    values,
                    "${Telephony.Sms.THREAD_ID} = ? AND ${Telephony.Sms.READ} = 0",
                    arrayOf(threadId.toString())
                )
            } else {
                val variants = addressVariants(address)
                if (variants.isEmpty()) return false
                contentResolver.update(
                    Telephony.Sms.Inbox.CONTENT_URI,
                    values,
                    "${buildInClause(Telephony.Sms.ADDRESS, variants.size)} AND ${Telephony.Sms.READ} = 0",
                    variants.toTypedArray()
                )
            }
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun markThreadsRead(addresses: List<String>, threadIds: List<Long>): Int {
        if (!isDefaultSmsApp()) return 0
        var totalUpdated = 0
        val values = ContentValues().apply {
            put(Telephony.Sms.READ, 1)
            put(Telephony.Sms.SEEN, 1)
        }
        try {
            val validIds = threadIds.filter { it > 0L }.distinct()
            for (chunk in validIds.chunked(SQL_BIND_CHUNK_SIZE)) {
                totalUpdated += contentResolver.update(
                    Telephony.Sms.Inbox.CONTENT_URI,
                    values,
                    "${buildInClause(Telephony.Sms.THREAD_ID, chunk.size)} AND ${Telephony.Sms.READ} = 0",
                    chunk.map { it.toString() }.toTypedArray()
                )
            }
            val expandedAddresses = addresses.flatMap { addressVariants(it) }.distinct()
            for (chunk in expandedAddresses.chunked(SQL_BIND_CHUNK_SIZE)) {
                totalUpdated += contentResolver.update(
                    Telephony.Sms.Inbox.CONTENT_URI,
                    values,
                    "${buildInClause(Telephony.Sms.ADDRESS, chunk.size)} AND ${Telephony.Sms.READ} = 0",
                    chunk.toTypedArray()
                )
            }
        } catch (e: Exception) {
            Log.w(TAG, "Bulk markThreadsRead failed", e)
        }
        return totalUpdated
    }

    private fun deleteSmsThread(address: String, threadId: Long?): Boolean {
        if ((address.isBlank() && (threadId == null || threadId <= 0L)) || !isDefaultSmsApp()) {
            return false
        }
        return try {
            val deleted = if (threadId != null && threadId > 0L) {
                contentResolver.delete(
                    Telephony.Sms.CONTENT_URI,
                    "${Telephony.Sms.THREAD_ID} = ?",
                    arrayOf(threadId.toString())
                )
            } else {
                val variants = addressVariants(address)
                if (variants.isEmpty()) return false
                contentResolver.delete(
                    Telephony.Sms.CONTENT_URI,
                    buildInClause(Telephony.Sms.ADDRESS, variants.size),
                    variants.toTypedArray()
                )
            }
            deleted > 0
        } catch (_: Exception) {
            false
        }
    }

    private fun deleteSmsThreads(addresses: List<String>, threadIds: List<Long>): Int {
        if (!isDefaultSmsApp()) return 0
        var totalDeleted = 0
        try {
            val validIds = threadIds.filter { it > 0L }.distinct()
            for (chunk in validIds.chunked(SQL_BIND_CHUNK_SIZE)) {
                totalDeleted += contentResolver.delete(
                    Telephony.Sms.CONTENT_URI,
                    buildInClause(Telephony.Sms.THREAD_ID, chunk.size),
                    chunk.map { it.toString() }.toTypedArray()
                )
            }
            val expandedAddresses = addresses.flatMap { addressVariants(it) }.distinct()
            for (chunk in expandedAddresses.chunked(SQL_BIND_CHUNK_SIZE)) {
                totalDeleted += contentResolver.delete(
                    Telephony.Sms.CONTENT_URI,
                    buildInClause(Telephony.Sms.ADDRESS, chunk.size),
                    chunk.toTypedArray()
                )
            }
        } catch (e: Exception) {
            Log.w(TAG, "Bulk deleteSmsThreads failed", e)
        }
        return totalDeleted
    }

    private fun deleteSmsMessage(messageId: String): Boolean {
        val id = messageId.trim()
        if (id.isEmpty() || id.toLongOrNull() == null || !isDefaultSmsApp()) return false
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

    private fun deleteSmsMessages(messageIds: List<String>): Int {
        if (!isDefaultSmsApp()) return 0
        val validIds = messageIds
            .map { it.trim() }
            .filter { it.isNotEmpty() && it.toLongOrNull() != null }
            .distinct()
        if (validIds.isEmpty()) return 0
        var totalDeleted = 0
        try {
            for (chunk in validIds.chunked(SQL_BIND_CHUNK_SIZE)) {
                totalDeleted += contentResolver.delete(
                    Telephony.Sms.CONTENT_URI,
                    buildInClause(Telephony.Sms._ID, chunk.size),
                    chunk.toTypedArray()
                )
            }
        } catch (e: Exception) {
            Log.w(TAG, "Bulk deleteSmsMessages failed", e)
        }
        return totalDeleted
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
        if (address.isEmpty() || body.isEmpty() || !isDefaultSmsApp()) {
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
                clipData = ClipData.newRawUri("Guardia Warning Card", contentUri)
                addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
            }

            val chooser = Intent.createChooser(shareIntent, "Share Guardia Warning Card").apply {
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
            val dialIntent = Intent(Intent.ACTION_DIAL, Uri.fromParts("tel", sanitized, null))
            startActivity(dialIntent)
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun handleOpenSystemDialer(result: MethodChannel.Result) {
        try {
            val dialIntent = Intent(Intent.ACTION_DIAL)
            startActivity(dialIntent)
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun handleOpenSmsComposer(call: MethodCall, result: MethodChannel.Result) {
        val rawNumber = call.argument<String>("phoneNumber").orEmpty()
        val sanitized = rawNumber.filter { it.isDigit() || it == '+' }
        if (sanitized.isEmpty()) {
            result.success(false)
            return
        }

        try {
            val smsIntent = Intent(Intent.ACTION_SENDTO, Uri.fromParts("smsto", sanitized, null))
            startActivity(smsIntent)
            result.success(true)
        } catch (_: Exception) {
            result.success(false)
        }
    }

    private fun handlePlayStoreIntent(intent: Intent): Boolean {
        return try {
            startActivity(intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    private fun handleOpenPlayStoreListing(result: MethodChannel.Result) {
        val marketUri = Uri.parse("market://details?id=$packageName")
        val playStoreIntent = Intent(Intent.ACTION_VIEW, marketUri).apply {
            setPackage("com.android.vending")
        }
        if (handlePlayStoreIntent(playStoreIntent)) {
            result.success(true)
            return
        }
        if (handlePlayStoreIntent(Intent(Intent.ACTION_VIEW, marketUri))) {
            result.success(true)
            return
        }
        val webUri = Uri.parse("https://play.google.com/store/apps/details?id=$packageName")
        result.success(handlePlayStoreIntent(Intent(Intent.ACTION_VIEW, webUri)))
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
