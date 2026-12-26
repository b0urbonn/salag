package ph.pixel6.hinto_muna

import android.annotation.SuppressLint
import android.app.Activity
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.graphics.Point
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.hardware.display.DisplayManager
import android.hardware.display.VirtualDisplay
import android.media.Image
import android.media.ImageReader
import android.media.projection.MediaProjection
import android.media.projection.MediaProjectionManager
import android.os.Build
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.lang.ref.WeakReference
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * Foreground MediaProjection service for Guardia Video Call Guard.
 *
 * Captures downscaled frames every ~950ms on a dedicated HandlerThread, runs
 * on-device ScrollShield Stage-1 FP16 deepfake detection, streams telemetry to
 * Flutter via [MainActivity.emitCallGuardEvent], updates the ongoing status
 * notification, and renders a sleek draggable floating HUD pill when overlay
 * permission is granted.
 */
class CallGuardService : Service() {
    companion object {
        private const val TAG = "CallGuardService"
        private const val CHANNEL_ID = "hinto_muna_call_guard"
        private const val NOTIFICATION_ID = 7401
        private const val ACTION_START = "ph.pixel6.hinto_muna.ACTION_START_CALL_GUARD"
        private const val ACTION_STOP = "ph.pixel6.hinto_muna.ACTION_STOP_CALL_GUARD"
        private const val EXTRA_RESULT_CODE = "resultCode"
        private const val EXTRA_RESULT_DATA = "resultData"
        const val EXTRA_OPEN_CALL_GUARD = "hinto_muna_open_call_guard"

        private const val CAPTURE_INTERVAL_MS = 950L
        private const val CAPTURE_MAX_LONG_EDGE = 720
        private const val LIVE_PREVIEW_JPEG_QUALITY = 80
        private const val SINGLE_APP_DIMENSION_TOLERANCE_PX = 12
        private const val SINGLE_APP_RATIO_TOLERANCE = 0.03f

        private const val COLOR_PILL_BG = 0xE6111614.toInt()
        private const val COLOR_TEXT_PRIMARY = 0xFFF8FAFC.toInt()
        private const val COLOR_CLOSE_BG = 0x22FFFFFF
        private const val COLOR_CLOSE_TEXT = 0xFFE2E8F0.toInt()
        private const val COLOR_STROKE_NEUTRAL = 0x33FFFFFF
        private const val COLOR_STROKE_CAUTION = 0x88F59E0B.toInt()
        private const val COLOR_STROKE_ALERT = 0xAAEF4444.toInt()

        private const val COLOR_DOT_NATURAL = 0xFF22C55E.toInt()
        private const val COLOR_DOT_CAUTION = 0xFFF59E0B.toInt()
        private const val COLOR_DOT_ALERT = 0xFFEF4444.toInt()
        private const val COLOR_DOT_IDLE = 0xFF94A3B8.toInt()

        @Volatile
        private var active = false

        @Volatile
        private var lastLiveUpdate: Map<String, Any?>? = null

        @Volatile
        private var instance: WeakReference<CallGuardService>? = null

        fun isRunning(): Boolean = active

        fun latestUpdate(): Map<String, Any?>? = lastLiveUpdate

        fun start(context: Context, resultCode: Int, resultData: Intent) {
            val intent = Intent(context, CallGuardService::class.java)
                .setAction(ACTION_START)
                .putExtra(EXTRA_RESULT_CODE, resultCode)
                .putExtra(EXTRA_RESULT_DATA, resultData)
            ContextCompat.startForegroundService(context, intent)
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, CallGuardService::class.java))
        }
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private val workerThread = HandlerThread("HintoCallGuardWorker").apply { start() }
    private val workerHandler = Handler(workerThread.looper)
    private val lifecycleLock = Any()

    @Volatile
    private var stopping = false

    private var projection: MediaProjection? = null
    private var projectionCallback: MediaProjection.Callback? = null
    private var virtualDisplay: VirtualDisplay? = null
    private var imageReader: ImageReader? = null
    private var detector: DeepfakeDetector? = null

    @Volatile
    private var captureWidth = 0
    @Volatile
    private var captureHeight = 0
    @Volatile
    private var fullScreenCaptureWidth = 0
    @Volatile
    private var fullScreenCaptureHeight = 0
    @Volatile
    private var isSingleAppCapture = false
    @Volatile
    private var sessionStarted = false
    @Volatile
    private var sessionId = 0L
    @Volatile
    private var sessionPreviewPath: String? = null
    @Volatile
    private var peakSyntheticPercent = -1
    @Volatile
    private var sessionFramesAnalyzed = 0

    private var densityDpi = 0
    private var lastFrameAtMs = 0L
    private var lastNotificationText = ""

    // Floating HUD pill views (accessed strictly on main thread)
    private var windowManager: WindowManager? = null
    private var hudRoot: LinearLayout? = null
    private var hudBackground: GradientDrawable? = null
    private var hudDotDrawable: GradientDrawable? = null
    private var hudLabel: TextView? = null
    private var hudLayoutParams: WindowManager.LayoutParams? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        createNotificationChannel()
        startAsForeground("Looking for face...")

        if (projection != null) {
            mainHandler.post { ensureHudAttachedIfAllowed() }
            return START_NOT_STICKY
        }

        @Suppress("DEPRECATION")
        val resultData = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            intent?.getParcelableExtra(EXTRA_RESULT_DATA, Intent::class.java)
        } else {
            intent?.getParcelableExtra(EXTRA_RESULT_DATA)
        }
        val resultCode = intent?.getIntExtra(EXTRA_RESULT_CODE, Activity.RESULT_CANCELED)
            ?: Activity.RESULT_CANCELED

        if (resultCode != Activity.RESULT_OK || resultData == null) {
            stopForegroundCompat()
            stopSelf(startId)
            return START_NOT_STICKY
        }

        try {
            val mpManager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val mediaProjection = mpManager.getMediaProjection(resultCode, resultData)
            if (mediaProjection == null) {
                stopForegroundCompat()
                stopSelf(startId)
                return START_NOT_STICKY
            }

            projection = mediaProjection
            instance = WeakReference(this)
            stopping = false
            densityDpi = resources.configuration.densityDpi

            val (rawW, rawH) = resolveScreenSize()
            val (scaledW, scaledH) = scaleToMaxLongEdge(rawW, rawH, CAPTURE_MAX_LONG_EDGE)
            fullScreenCaptureWidth = scaledW
            fullScreenCaptureHeight = scaledH
            isSingleAppCapture = false
            sessionId = System.currentTimeMillis()
            sessionPreviewPath = null
            peakSyntheticPercent = -1
            sessionFramesAnalyzed = 0

            // Android 14+ requires registerCallback() BEFORE createVirtualDisplay()
            val callback = object : MediaProjection.Callback() {
                override fun onStop() {
                    workerHandler.post {
                        if (!stopping) {
                            releaseCaptureResources(stopProjection = false)
                            mainHandler.post {
                                stopForegroundCompat()
                                stopSelf()
                            }
                        }
                    }
                }

                override fun onCapturedContentResize(width: Int, height: Int) {
                    if (width > 0 && height > 0) {
                        val (screenW, screenH) = resolveScreenSize()
                        val (fsW, fsH) = scaleToMaxLongEdge(screenW, screenH, CAPTURE_MAX_LONG_EDGE)
                        val (nextW, nextH) = scaleToMaxLongEdge(width, height, CAPTURE_MAX_LONG_EDGE)
                        val matchesPortrait =
                            abs(nextW - fsW) <= SINGLE_APP_DIMENSION_TOLERANCE_PX &&
                                abs(nextH - fsH) <= SINGLE_APP_DIMENSION_TOLERANCE_PX
                        val matchesRotated =
                            abs(nextW - fsH) <= SINGLE_APP_DIMENSION_TOLERANCE_PX &&
                                abs(nextH - fsW) <= SINGLE_APP_DIMENSION_TOLERANCE_PX
                        val nextRatio = nextW.toFloat() / nextH.toFloat().coerceAtLeast(1f)
                        val fsRatio = fsW.toFloat() / fsH.toFloat().coerceAtLeast(1f)
                        val swappedRatio = fsH.toFloat() / fsW.toFloat().coerceAtLeast(1f)
                        val distinctRatio =
                            abs(nextRatio - fsRatio) > SINGLE_APP_RATIO_TOLERANCE &&
                                abs(nextRatio - swappedRatio) > SINGLE_APP_RATIO_TOLERANCE
                        val distinctWindow = (!matchesPortrait && !matchesRotated) || distinctRatio
                        workerHandler.post {
                            if (!stopping) {
                                fullScreenCaptureWidth = fsW
                                fullScreenCaptureHeight = fsH
                                isSingleAppCapture = distinctWindow
                                configureCapture(nextW, nextH)
                            }
                        }
                    }
                }
            }
            projectionCallback = callback
            mediaProjection.registerCallback(callback, workerHandler)

            active = true
            sessionStarted = true
            val initialUpdate = buildIdleOrInitialMap(
                isRunning = true,
                verdict = "no_face",
                sessionEnded = false,
                previewImagePath = null
            )
            lastLiveUpdate = initialUpdate
            MainActivity.emitCallGuardEvent(initialUpdate)

            mainHandler.post { ensureHudAttachedIfAllowed() }

            workerHandler.post {
                if (stopping) return@post
                try {
                    val created = DeepfakeDetector(applicationContext)
                    val attached = synchronized(lifecycleLock) {
                        if (stopping) {
                            false
                        } else {
                            detector = created
                            true
                        }
                    }
                    if (!attached) {
                        runCatching { created.close() }
                        return@post
                    }
                    configureCapture(scaledW, scaledH)
                } catch (e: Exception) {
                    Log.e(TAG, "Failed to initialize DeepfakeDetector or VirtualDisplay", e)
                    mainHandler.post {
                        stopForegroundCompat()
                        stopSelf()
                    }
                }
            }
        } catch (e: Exception) {
            Log.e(TAG, "Could not start Video Call Guard MediaProjection", e)
            active = false
            stopForegroundCompat()
            stopSelf(startId)
        }

        return START_NOT_STICKY
    }

    override fun onDestroy() {
        val det: DeepfakeDetector?
        synchronized(lifecycleLock) {
            stopping = true
            det = detector
            detector = null
        }
        active = false
        lastLiveUpdate = null
        if (instance?.get() === this) instance = null

        removeHudOverlay()

        workerHandler.removeCallbacksAndMessages(null)
        releaseCaptureResources(stopProjection = true)

        runCatching { det?.close() }

        workerThread.quitSafely()

        MainActivity.emitCallGuardEvent(
            buildIdleOrInitialMap(
                isRunning = false,
                verdict = "idle",
                sessionEnded = sessionStarted,
                previewImagePath = sessionPreviewPath,
                framesAnalyzed = sessionFramesAnalyzed
            )
        )
        super.onDestroy()
    }

    private fun resolveScreenSize(): Pair<Int, Int> {
        val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val bounds = wm.maximumWindowMetrics.bounds
            bounds.width().coerceAtLeast(1) to bounds.height().coerceAtLeast(1)
        } else {
            val pt = Point()
            @Suppress("DEPRECATION")
            wm.defaultDisplay.getRealSize(pt)
            pt.x.coerceAtLeast(1) to pt.y.coerceAtLeast(1)
        }
    }

    private fun scaleToMaxLongEdge(width: Int, height: Int, maxLongEdge: Int): Pair<Int, Int> {
        val w = width.coerceAtLeast(2)
        val h = height.coerceAtLeast(2)
        val longEdge = maxOf(w, h)
        if (longEdge <= maxLongEdge) return w to h
        val scale = maxLongEdge.toFloat() / longEdge.toFloat()
        val sw = (w * scale).roundToInt().coerceAtLeast(2)
        val sh = (h * scale).roundToInt().coerceAtLeast(2)
        return sw to sh
    }

    private fun configureCapture(width: Int, height: Int) {
        val activeProjection = synchronized(lifecycleLock) {
            if (stopping) return
            projection ?: return
        }
        if (width == captureWidth && height == captureHeight && imageReader != null) return

        captureWidth = width
        captureHeight = height

        val nextReader = ImageReader.newInstance(width, height, PixelFormat.RGBA_8888, 2)
        nextReader.setOnImageAvailableListener({ reader -> onFrameAvailable(reader) }, workerHandler)

        val oldReader = imageReader
        imageReader = nextReader

        if (virtualDisplay == null) {
            virtualDisplay = activeProjection.createVirtualDisplay(
                "HintoMunaCallGuard",
                width,
                height,
                densityDpi,
                DisplayManager.VIRTUAL_DISPLAY_FLAG_AUTO_MIRROR,
                nextReader.surface,
                null,
                workerHandler
            )
        } else {
            virtualDisplay?.resize(width, height, densityDpi)
            virtualDisplay?.setSurface(nextReader.surface)
        }

        oldReader?.setOnImageAvailableListener(null, null)
        runCatching { oldReader?.close() }
    }

    private fun onFrameAvailable(reader: ImageReader) {
        val image = try {
            reader.acquireLatestImage()
        } catch (_: Exception) {
            null
        } ?: return

        var frameBitmap: Bitmap? = null
        try {
            if (stopping) return
            val now = SystemClock.elapsedRealtime()
            if (now - lastFrameAtMs < CAPTURE_INTERVAL_MS) return

            val activeDetector = detector ?: return
            frameBitmap = imageToBitmap(image) ?: return
            lastFrameAtMs = now

            val scope = currentCaptureScope()
            val rawUpdate = activeDetector.analyzeVideoFrame(frameBitmap, captureScope = scope)
            if (stopping) return

            val faceDetected = rawUpdate["faceDetected"] == true
            val syntheticPct = (rawUpdate["syntheticPercent"] as? Number)?.toInt() ?: 0
            val framesAnalyzed = (rawUpdate["framesAnalyzed"] as? Number)?.toInt() ?: 0
            sessionFramesAnalyzed = framesAnalyzed

            if (faceDetected && (sessionPreviewPath == null || syntheticPct > peakSyntheticPercent)) {
                val savedPath = MainActivity.saveCallGuardPreviewJpeg(
                    context = applicationContext,
                    bitmap = frameBitmap,
                    fileName = "cg_live_${sessionId}.jpg",
                    maxLongEdge = CAPTURE_MAX_LONG_EDGE,
                    quality = LIVE_PREVIEW_JPEG_QUALITY
                )
                if (savedPath != null) {
                    sessionPreviewPath = savedPath
                    peakSyntheticPercent = syntheticPct
                }
            }

            val update = rawUpdate.toMutableMap().apply {
                put("captureScope", scope)
                put("previewImagePath", sessionPreviewPath)
                put("sessionEnded", false)
            }

            val emitted = synchronized(lifecycleLock) {
                if (stopping) {
                    false
                } else {
                    lastLiveUpdate = update
                    MainActivity.emitCallGuardEvent(update)
                    true
                }
            }
            if (!emitted) return

            val verdict = update["verdict"] as? String ?: "no_face"
            val realPct = (update["realPercent"] as? Number)?.toInt() ?: 0
            val labelText = formatStatusLabel(verdict, syntheticPct, realPct)

            mainHandler.post {
                if (!stopping) {
                    ensureHudAttachedIfAllowed()
                    updateHudAppearance(verdict, labelText)
                    if (labelText != lastNotificationText) {
                        updateNotification(labelText)
                    }
                }
            }
        } catch (e: Exception) {
            if (!stopping) {
                Log.w(TAG, "Frame inference cycle skipped", e)
            }
        } finally {
            runCatching { frameBitmap?.recycle() }
            runCatching { image.close() }
        }
    }

    private fun imageToBitmap(image: Image): Bitmap? {
        val plane = image.planes.firstOrNull() ?: return null
        val pixelStride = plane.pixelStride
        val rowStride = plane.rowStride
        if (pixelStride <= 0 || image.width <= 0 || image.height <= 0) return null

        val paddedWidth = (rowStride / pixelStride).coerceAtLeast(image.width)
        var padded: Bitmap? = null
        return try {
            val buffer = plane.buffer
            buffer.rewind()
            padded = Bitmap.createBitmap(paddedWidth, image.height, Bitmap.Config.ARGB_8888)
            padded.copyPixelsFromBuffer(buffer)
            if (paddedWidth == image.width) {
                val direct = padded
                padded = null
                direct
            } else {
                Bitmap.createBitmap(padded, 0, 0, image.width, image.height)
            }
        } catch (e: Exception) {
            Log.w(TAG, "Failed to copy ImageReader buffer to Bitmap", e)
            null
        } finally {
            padded?.recycle()
        }
    }

    private fun formatStatusLabel(verdict: String, syntheticPct: Int, realPct: Int): String {
        return when (verdict) {
            "natural" -> "Natural · ${realPct}%"
            "caution" -> "Check caller · ${syntheticPct}%"
            "deepfake_alert" -> "Deepfake signs · ${syntheticPct}%"
            else -> "Looking for face..."
        }
    }

    private fun releaseCaptureResources(stopProjection: Boolean) {
        val reader = imageReader
        imageReader = null
        runCatching {
            reader?.setOnImageAvailableListener(null, null)
            reader?.close()
        }

        val display = virtualDisplay
        virtualDisplay = null
        runCatching { display?.release() }

        val currentProjection = projection
        projection = null
        val callback = projectionCallback
        projectionCallback = null
        if (callback != null) {
            runCatching { currentProjection?.unregisterCallback(callback) }
        }
        if (stopProjection) {
            runCatching { currentProjection?.stop() }
        }
    }

    // ── Draggable Floating HUD Pill ──────────────────────────────────────────

    private fun canDrawOverlaysCompat(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(this)
        } else {
            true
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun ensureHudAttachedIfAllowed() {
        if (stopping || hudRoot != null || !canDrawOverlaysCompat()) return

        try {
            val wm = getSystemService(Context.WINDOW_SERVICE) as WindowManager
            windowManager = wm

            val pillBg = GradientDrawable().apply {
                shape = GradientDrawable.RECTANGLE
                cornerRadius = dpF(999f)
                setColor(COLOR_PILL_BG)
                setStroke(dp(1), COLOR_STROKE_NEUTRAL)
            }
            hudBackground = pillBg

            val root = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                background = pillBg
                elevation = dpF(10f)
                setPadding(dp(12), dp(7), dp(8), dp(7))
            }

            val dotDrawable = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(COLOR_DOT_IDLE)
            }
            hudDotDrawable = dotDrawable

            val dotView = View(this).apply {
                background = dotDrawable
                layoutParams = LinearLayout.LayoutParams(dp(10), dp(10)).apply {
                    marginEnd = dp(8)
                }
            }

            val labelView = TextView(this).apply {
                text = "Looking for face..."
                setTextColor(COLOR_TEXT_PRIMARY)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                typeface = Typeface.DEFAULT_BOLD
                maxLines = 1
                isSingleLine = true
                letterSpacing = 0.01f
            }
            hudLabel = labelView

            val closeBg = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(COLOR_CLOSE_BG)
            }
            val closeBtn = TextView(this).apply {
                text = "×"
                setTextColor(COLOR_CLOSE_TEXT)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
                typeface = Typeface.DEFAULT_BOLD
                gravity = Gravity.CENTER
                background = closeBg
                contentDescription = "Stop Guardia Call Guard"
                layoutParams = LinearLayout.LayoutParams(dp(26), dp(26)).apply {
                    marginStart = dp(8)
                }
                setOnClickListener {
                    stopSelf()
                }
            }

            root.addView(dotView)
            root.addView(labelView)
            root.addView(closeBtn)

            val windowType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE
            }

            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.WRAP_CONTENT,
                WindowManager.LayoutParams.WRAP_CONTENT,
                windowType,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
                PixelFormat.TRANSLUCENT
            ).apply {
                gravity = Gravity.TOP or Gravity.START
                x = dp(16)
                y = dp(84)
            }
            hudLayoutParams = params

            val touchSlop = ViewConfiguration.get(this).scaledTouchSlop
            var downRawX = 0f
            var downRawY = 0f
            var startX = 0
            var startY = 0
            var dragged = false

            root.setOnTouchListener { view, event ->
                when (event.actionMasked) {
                    MotionEvent.ACTION_DOWN -> {
                        downRawX = event.rawX
                        downRawY = event.rawY
                        startX = params.x
                        startY = params.y
                        dragged = false
                        true
                    }
                    MotionEvent.ACTION_MOVE -> {
                        val dx = event.rawX - downRawX
                        val dy = event.rawY - downRawY
                        if (!dragged && (abs(dx) > touchSlop || abs(dy) > touchSlop)) {
                            dragged = true
                        }
                        if (dragged) {
                            val (screenW, screenH) = resolveScreenSize()
                            val maxX = (screenW - view.width).coerceAtLeast(0)
                            val maxY = (screenH - view.height).coerceAtLeast(0)
                            params.x = (startX + dx).roundToInt().coerceIn(0, maxX)
                            params.y = (startY + dy).roundToInt().coerceIn(0, maxY)
                            runCatching { wm.updateViewLayout(root, params) }
                        }
                        true
                    }
                    MotionEvent.ACTION_UP -> {
                        if (!dragged) {
                            view.performClick()
                            openHintoMunaApp()
                        }
                        true
                    }
                    MotionEvent.ACTION_CANCEL -> true
                    else -> false
                }
            }

            wm.addView(root, params)
            hudRoot = root
        } catch (e: Exception) {
            Log.w(TAG, "Unable to attach floating Call Guard HUD pill", e)
            hudRoot = null
            hudBackground = null
            hudDotDrawable = null
            hudLabel = null
            hudLayoutParams = null
        }
    }

    private fun updateHudAppearance(verdict: String, labelText: String) {
        val label = hudLabel ?: return
        val dot = hudDotDrawable ?: return
        val bg = hudBackground ?: return

        label.text = labelText
        val (dotColor, strokeColor) = when (verdict) {
            "natural" -> COLOR_DOT_NATURAL to COLOR_STROKE_NEUTRAL
            "caution" -> COLOR_DOT_CAUTION to COLOR_STROKE_CAUTION
            "deepfake_alert" -> COLOR_DOT_ALERT to COLOR_STROKE_ALERT
            else -> COLOR_DOT_IDLE to COLOR_STROKE_NEUTRAL
        }
        dot.setColor(dotColor)
        bg.setStroke(dp(1), strokeColor)
    }

    private fun removeHudOverlay() {
        val view = hudRoot ?: return
        hudRoot = null
        hudBackground = null
        hudDotDrawable = null
        hudLabel = null
        hudLayoutParams = null
        val wm = windowManager
        windowManager = null
        val action = Runnable {
            runCatching { wm?.removeViewImmediate(view) }
        }
        if (Looper.myLooper() == Looper.getMainLooper()) {
            action.run()
        } else {
            mainHandler.post(action)
        }
    }

    private fun openHintoMunaApp() {
        try {
            val openIntent = Intent(this, MainActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP
                )
                putExtra(EXTRA_OPEN_CALL_GUARD, true)
            }
            startActivity(openIntent)
        } catch (e: Exception) {
            Log.w(TAG, "Could not launch Guardia from floating pill", e)
        }
    }

    // ── Ongoing Foreground Notification ──────────────────────────────────────

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java)
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Guardia Call Guard",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Shows live on-device deepfake protection status during video calls."
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun startAsForeground(statusText: String) {
        lastNotificationText = statusText
        val notification = buildNotification(statusText)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_MEDIA_PROJECTION
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun stopForegroundCompat() {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.N) {
            stopForeground(STOP_FOREGROUND_REMOVE)
        } else {
            @Suppress("DEPRECATION")
            stopForeground(true)
        }
    }

    private fun buildNotification(statusText: String): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            )
            putExtra(EXTRA_OPEN_CALL_GUARD, true)
        }
        val openPendingIntent = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val stopIntent = Intent(this, CallGuardService::class.java).setAction(ACTION_STOP)
        val stopPendingIntent = PendingIntent.getService(
            this,
            1,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        return NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_splash_mark)
            .setContentTitle("Guardia Call Guard active")
            .setContentText(statusText)
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setContentIntent(openPendingIntent)
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "Stop", stopPendingIntent)
            .build()
    }

    private fun updateNotification(statusText: String) {
        lastNotificationText = statusText
        try {
            val manager = getSystemService(NotificationManager::class.java)
            manager.notify(NOTIFICATION_ID, buildNotification(statusText))
        } catch (_: SecurityException) {
            // POST_NOTIFICATIONS not granted; foreground service itself still runs safely.
        }
    }

    private fun currentCaptureScope(): String {
        val w = if (captureWidth > 0) captureWidth else fullScreenCaptureWidth
        val h = if (captureHeight > 0) captureHeight else fullScreenCaptureHeight
        val dims = if (w > 0 && h > 0) " (${w}×${h})" else ""
        return if (isSingleAppCapture) "Single app$dims" else "Full screen$dims"
    }

    private fun buildIdleOrInitialMap(
        isRunning: Boolean,
        verdict: String,
        sessionEnded: Boolean = false,
        previewImagePath: String? = null,
        framesAnalyzed: Int = 0
    ): Map<String, Any?> {
        val w = if (captureWidth > 0) captureWidth else fullScreenCaptureWidth
        val h = if (captureHeight > 0) captureHeight else fullScreenCaptureHeight
        return mapOf(
            "isRunning" to isRunning,
            "verdict" to verdict,
            "syntheticPercent" to 0,
            "faceDeepfakePercent" to 0,
            "aiVideoPercent" to 0,
            "realPercent" to 0,
            "faceDetected" to false,
            "latencyMs" to 0,
            "framesAnalyzed" to framesAnalyzed,
            "timestamp" to System.currentTimeMillis(),
            "faceBox" to null,
            "cropBox" to null,
            "imageWidth" to w,
            "imageHeight" to h,
            "regionLabel" to if (isRunning) "Scanning screen · No face yet" else "",
            "captureScope" to currentCaptureScope(),
            "previewImagePath" to previewImagePath,
            "sessionEnded" to sessionEnded
        )
    }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).roundToInt()

    private fun dpF(value: Float): Float =
        value * resources.displayMetrics.density
}
