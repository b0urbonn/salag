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
import android.content.res.Configuration
import android.graphics.Bitmap
import android.graphics.PixelFormat
import android.graphics.Point
import android.graphics.RectF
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
import android.view.Choreographer
import android.view.Gravity
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowManager
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import java.io.File
import java.lang.ref.WeakReference
import kotlin.math.abs
import kotlin.math.hypot
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/**
 * Foreground MediaProjection service for Guardia Video Call Guard.
 *
 * Captures downscaled frames every ~800ms on a dedicated HandlerThread, runs
 * on-device ScrollShield Stage-1 FP16 deepfake detection, renders a smooth
 * realtime moving face-tracking square overlay + draggable HUD pill when
 * overlay permission is granted (hidden cleanly for 2 VSyncs prior to capture
 * so inference & saved snapshots are 100% clean), and saves exact unique
 * per-detection frame snapshots so every captured deepfake frame stays matched
 * to its own region box and verdict.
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

        private const val CAPTURE_INTERVAL_MS = 800L
        private const val CAPTURE_MAX_LONG_EDGE = 720
        private const val LIVE_PREVIEW_JPEG_QUALITY = 82
        private const val CLEAN_GATE_FAILSAFE_MS = 120L
        private const val NEW_EPISODE_JUMP_COOLDOWN_MS = 3000L
        private const val MAX_PENDING_DETECTION_EVENTS = 25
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

        /**
         * Updated by [MainActivity.onResume] / [MainActivity.onPause] so
         * full-screen capture skips scanning Guardia's own CallGuardScreen
         * viewfinder (preventing recursive self-capture hall-of-mirrors).
         */
        @Volatile
        var isAppForegroundFullScreen: Boolean = false

        /**
         * When the Guardia floating bubble is visible it replaces the
         * "Looking for face…" HUD pill (status % + stop live inside the
         * bubble itself), so the pill is suppressed to avoid duplicate
         * floating UI. Set by GuardiaBubbleService on show/hide/destroy.
         */
        @Volatile
        var hudSuppressed: Boolean = false

        @Volatile
        private var runningInstance: WeakReference<CallGuardService>? = null

        fun syncHudSuppression() {
            runningInstance?.get()?.syncHudSuppressionInternal()
        }

        private val pendingDetectionsLock = Any()
        private val pendingDetectionEvents = ArrayDeque<Map<String, Any?>>(MAX_PENDING_DETECTION_EVENTS)

        fun isRunning(): Boolean = active

        fun latestUpdate(): Map<String, Any?>? = lastLiveUpdate

        fun enqueuePendingDetectionEvent(event: Map<String, Any?>) {
            synchronized(pendingDetectionsLock) {
                while (pendingDetectionEvents.size >= MAX_PENDING_DETECTION_EVENTS) {
                    pendingDetectionEvents.removeFirst()
                }
                pendingDetectionEvents.addLast(event)
            }
        }

        fun drainPendingDetectionEvents(): List<Map<String, Any?>> {
            synchronized(pendingDetectionsLock) {
                if (pendingDetectionEvents.isEmpty()) return emptyList()
                val copy = pendingDetectionEvents.toList()
                pendingDetectionEvents.clear()
                return copy
            }
        }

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

    private enum class CaptureGateState {
        IDLE,
        HIDING_OVERLAY,
        AWAITING_CLEAN_FRAME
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
    private var sessionFramesAnalyzed = 0

    // Per-frame & per-detection exact snapshot tracking (accessed strictly on workerHandler)
    private var frameSequence = 0
    private var detectionSeq = 0
    private var activeDetectionId: String? = null
    private var activeDetectionStartMs = 0L
    private var activeDetectionPeakPct = -1
    private var activeDetectionPeakVerdict: String = ""
    private var activeDetectionSnapshotPath: String? = null
    private var consecutiveNonSuspiciousFrames = 0
    private var lastFaceBoxRect: RectF? = null
    private var lastCropBoxRect: RectF? = null

    private var lastLivePreviewPath: String? = null
    private var prevLivePreviewPath: String? = null
    private val pinnedSnapshotPaths = LinkedHashSet<String>()
    @Volatile
    private var sessionHasPersistedDetections = false
    @Volatile
    private var bestNaturalUpdatePath: String? = null

    // 2-VSync clean-capture gate state (accessed on workerHandler)
    private var gateState: CaptureGateState = CaptureGateState.IDLE
    private val cleanGateFailsafe = Runnable {
        if (gateState != CaptureGateState.IDLE) {
            gateState = CaptureGateState.IDLE
            restoreOverlayVisibilityOnMain()
        }
    }

    private var densityDpi = 0
    private var lastFrameAtMs = 0L
    private var lastNotificationText = ""

    // Floating HUD pill + realtime face-box overlay views (accessed strictly on main thread)
    private var windowManager: WindowManager? = null
    private var hudRoot: LinearLayout? = null
    private var hudBackground: GradientDrawable? = null
    private var hudDotDrawable: GradientDrawable? = null
    private var hudLabel: TextView? = null
    private var hudLayoutParams: WindowManager.LayoutParams? = null
    private var faceTrackerView: FaceTrackerOverlayView? = null

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        runningInstance = WeakReference(this)
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent?.action == ACTION_STOP) {
            stopForegroundCompat()
            stopSelf()
            return START_NOT_STICKY
        }

        createNotificationChannel()

        if (projection != null) {
            mainHandler.post { ensureOverlaysAttachedIfAllowed() }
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
            startAsForeground("Looking for face...")
            val mpManager = getSystemService(Context.MEDIA_PROJECTION_SERVICE) as MediaProjectionManager
            val mediaProjection = mpManager.getMediaProjection(resultCode, resultData)
            if (mediaProjection == null) {
                stopForegroundCompat()
                stopSelf(startId)
                return START_NOT_STICKY
            }

            projection = mediaProjection
            stopping = false
            densityDpi = resources.configuration.densityDpi

            val (rawW, rawH) = resolveScreenSize()
            val (scaledW, scaledH) = scaleToMaxLongEdge(rawW, rawH, CAPTURE_MAX_LONG_EDGE)
            fullScreenCaptureWidth = scaledW
            fullScreenCaptureHeight = scaledH
            isSingleAppCapture = false
            resetSessionTrackers(System.currentTimeMillis())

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
                                if (distinctWindow) {
                                    mainHandler.post { faceTrackerView?.clearBoxImmediate() }
                                }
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
                previewImagePath = null,
                hasPersistedDetections = false
            )
            lastLiveUpdate = initialUpdate
            MainActivity.emitCallGuardEvent(initialUpdate)

            mainHandler.post { ensureOverlaysAttachedIfAllowed() }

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

    override fun onConfigurationChanged(newConfig: Configuration) {
        super.onConfigurationChanged(newConfig)
        if (stopping || projection == null) return
        densityDpi = newConfig.densityDpi
        val (rawW, rawH) = resolveScreenSize()
        mainHandler.post {
            faceTrackerView?.clearBoxImmediate()
            val root = hudRoot
            val params = hudLayoutParams
            val wm = windowManager
            if (root != null && params != null && wm != null) {
                val maxX = (rawW - root.width.coerceAtLeast(dp(140))).coerceAtLeast(0)
                val maxY = (rawH - root.height.coerceAtLeast(dp(40))).coerceAtLeast(0)
                params.x = params.x.coerceIn(0, maxX)
                params.y = params.y.coerceIn(0, maxY)
                runCatching { wm.updateViewLayout(root, params) }
            }
        }
        if (isSingleAppCapture) return
        val (scaledW, scaledH) = scaleToMaxLongEdge(rawW, rawH, CAPTURE_MAX_LONG_EDGE)
        workerHandler.post {
            if (!stopping && !isSingleAppCapture) {
                fullScreenCaptureWidth = scaledW
                fullScreenCaptureHeight = scaledH
                configureCapture(scaledW, scaledH)
            }
        }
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
        if (runningInstance?.get() === this) {
            runningInstance = null
        }

        removeOverlays()
        GuardiaBubbleService.setTempHiddenForCapture(false)
        mainHandler.removeCallbacksAndMessages(null)

        workerHandler.removeCallbacksAndMessages(null)
        workerHandler.post {
            releaseCaptureResources(stopProjection = true)
            cleanupEphemeralLivePreviews()
            runCatching { det?.close() }
            workerThread.quitSafely()
        }

        val finalPreview = if (sessionHasPersistedDetections) null else bestNaturalUpdatePath
        MainActivity.emitCallGuardEvent(
            buildIdleOrInitialMap(
                isRunning = false,
                verdict = "idle",
                sessionEnded = sessionStarted,
                previewImagePath = finalPreview,
                framesAnalyzed = sessionFramesAnalyzed,
                hasPersistedDetections = sessionHasPersistedDetections
            )
        )
        super.onDestroy()
    }

    private fun resetSessionTrackers(newSessionId: Long) {
        sessionId = newSessionId
        sessionFramesAnalyzed = 0
        frameSequence = 0
        detectionSeq = 0
        activeDetectionId = null
        activeDetectionStartMs = 0L
        activeDetectionPeakPct = -1
        activeDetectionPeakVerdict = ""
        activeDetectionSnapshotPath = null
        consecutiveNonSuspiciousFrames = 0
        lastFaceBoxRect = null
        lastCropBoxRect = null
        lastLivePreviewPath = null
        prevLivePreviewPath = null
        pinnedSnapshotPaths.clear()
        sessionHasPersistedDetections = false
        bestNaturalUpdatePath = null
        gateState = CaptureGateState.IDLE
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
        if (stopping) {
            drainAndCloseImage(reader)
            return
        }

        // Prevent recursive self-capture when user opens Guardia full-screen to inspect alerts
        if (isAppForegroundFullScreen && !isSingleAppCapture) {
            drainAndCloseImage(reader)
            if (gateState != CaptureGateState.IDLE) {
                workerHandler.removeCallbacks(cleanGateFailsafe)
                gateState = CaptureGateState.IDLE
                restoreOverlayVisibilityOnMain()
            }
            if (faceTrackerView?.hasVisibleBox == true) {
                mainHandler.post { faceTrackerView?.clearBoxImmediate() }
            }
            return
        }

        // If we are waiting for SurfaceFlinger's clean post-hide frame, grab it immediately!
        if (gateState == CaptureGateState.AWAITING_CLEAN_FRAME) {
            val cleanImg = acquireLatestSafe(reader) ?: return
            workerHandler.removeCallbacks(cleanGateFailsafe)
            gateState = CaptureGateState.IDLE
            var frameBitmap: Bitmap? = null
            try {
                frameBitmap = imageToBitmap(cleanImg)
            } finally {
                runCatching { cleanImg.close() }
                restoreOverlayVisibilityOnMain()
            }
            if (frameBitmap != null) {
                runInferenceOnCleanBitmap(frameBitmap)
            }
            return
        }

        if (gateState == CaptureGateState.HIDING_OVERLAY) {
            // Drain stale frame while waiting for the 2-VSync hide commit
            drainAndCloseImage(reader)
            return
        }

        val now = SystemClock.elapsedRealtime()
        if (now - lastFrameAtMs < CAPTURE_INTERVAL_MS) {
            drainAndCloseImage(reader)
            return
        }

        // If the realtime face box overlay is currently drawn on screen, hide it cleanly for
        // 2 VSyncs (~20-33ms) so the captured frame & saved JPEG are 100% free of our own brackets!
        val boxCurrentlyVisible = !isSingleAppCapture && (faceTrackerView?.hasVisibleBox == true)
        if (boxCurrentlyVisible) {
            drainAndCloseImage(reader)
            startCleanCaptureGate()
            return
        }

        val image = acquireLatestSafe(reader) ?: return
        var frameBitmap: Bitmap? = null
        try {
            frameBitmap = imageToBitmap(image)
        } finally {
            runCatching { image.close() }
        }
        if (frameBitmap != null) {
            runInferenceOnCleanBitmap(frameBitmap)
        }
    }

    private fun startCleanCaptureGate() {
        gateState = CaptureGateState.HIDING_OVERLAY
        workerHandler.removeCallbacks(cleanGateFailsafe)
        workerHandler.postDelayed(cleanGateFailsafe, CLEAN_GATE_FAILSAFE_MS)

        val cropSnapshot = lastCropBoxRect?.let { RectF(it) }
        mainHandler.post {
            if (stopping) return@post
            faceTrackerView?.visibility = View.INVISIBLE
            if (hudOverlapsCropBoxOnMain(cropSnapshot)) {
                hudRoot?.visibility = View.INVISIBLE
            }
            GuardiaBubbleService.setTempHiddenForCapture(true)
            // Wait 2 VSyncs so SurfaceFlinger composites the clean frame into VirtualDisplay
            Choreographer.getInstance().postFrameCallback {
                if (stopping) return@postFrameCallback
                Choreographer.getInstance().postFrameCallback {
                    if (stopping) return@postFrameCallback
                    workerHandler.post {
                        if (stopping || gateState != CaptureGateState.HIDING_OVERLAY) return@post
                        val reader = imageReader
                        val cleanImg = if (reader != null) acquireLatestSafe(reader) else null
                        if (cleanImg != null) {
                            workerHandler.removeCallbacks(cleanGateFailsafe)
                            gateState = CaptureGateState.IDLE
                            var bmp: Bitmap? = null
                            try {
                                bmp = imageToBitmap(cleanImg)
                            } finally {
                                runCatching { cleanImg.close() }
                                restoreOverlayVisibilityOnMain()
                            }
                            if (bmp != null) {
                                runInferenceOnCleanBitmap(bmp)
                            }
                        } else {
                            // SurfaceFlinger is 1 VSync behind; next onFrameAvailable grabs it immediately
                            gateState = CaptureGateState.AWAITING_CLEAN_FRAME
                        }
                    }
                }
            }
        }
    }

    private fun restoreOverlayVisibilityOnMain() {
        mainHandler.post {
            faceTrackerView?.visibility = View.VISIBLE
            hudRoot?.visibility = View.VISIBLE
            GuardiaBubbleService.setTempHiddenForCapture(false)
        }
    }

    private fun syncHudSuppressionInternal() {
        mainHandler.post {
            if (stopping || !active) return@post
            if (hudSuppressed) {
                detachHudOnlyOnMain()
            } else {
                ensureHudAttachedIfAllowed()
                lastLiveUpdate?.let { update ->
                    val verdict = update["verdict"] as? String ?: "no_face"
                    val syntheticPct = (update["syntheticPercent"] as? Number)?.toInt() ?: 0
                    val realPct = (update["realPercent"] as? Number)?.toInt() ?: 0
                    updateHudAppearance(verdict, formatStatusLabel(verdict, syntheticPct, realPct))
                }
            }
        }
    }

    private fun detachHudOnlyOnMain() {
        val hud = hudRoot ?: return
        hudRoot = null
        hudBackground = null
        hudDotDrawable = null
        hudLabel = null
        hudLayoutParams = null
        runCatching { windowManager?.removeViewImmediate(hud) }
    }

    private fun hudOverlapsCropBoxOnMain(crop: RectF?): Boolean {
        if (crop == null) return false
        val params = hudLayoutParams ?: return false
        val root = hudRoot ?: return false
        val (screenW, screenH) = resolveScreenSize()
        if (screenW <= 0 || screenH <= 0) return false
        val hudW = root.width.takeIf { it > 0 } ?: dp(170)
        val hudH = root.height.takeIf { it > 0 } ?: dp(40)
        val hudRect = RectF(
            params.x.toFloat() / screenW.toFloat(),
            params.y.toFloat() / screenH.toFloat(),
            (params.x + hudW).toFloat() / screenW.toFloat(),
            (params.y + hudH).toFloat() / screenH.toFloat()
        )
        return RectF.intersects(hudRect, crop)
    }

    private fun runInferenceOnCleanBitmap(frameBitmap: Bitmap) {
        try {
            if (stopping) return
            val activeDetector = detector ?: return
            lastFrameAtMs = SystemClock.elapsedRealtime()
            frameSequence++

            val scope = currentCaptureScope()
            val rawUpdate = activeDetector.analyzeVideoFrame(frameBitmap, captureScope = scope)
            if (stopping) return

            val faceDetected = rawUpdate["faceDetected"] == true
            val verdict = rawUpdate["verdict"] as? String ?: "no_face"
            val syntheticPct = (rawUpdate["syntheticPercent"] as? Number)?.toInt() ?: 0
            val realPct = (rawUpdate["realPercent"] as? Number)?.toInt() ?: 0
            val framesAnalyzed = (rawUpdate["framesAnalyzed"] as? Number)?.toInt() ?: 0
            val sceneCut = rawUpdate["sceneCut"] == true
            val imageWidth = (rawUpdate["imageWidth"] as? Number)?.toInt() ?: captureWidth
            val imageHeight = (rawUpdate["imageHeight"] as? Number)?.toInt() ?: captureHeight
            sessionFramesAnalyzed = framesAnalyzed

            val faceRect = parseNormRect(rawUpdate["faceBox"])
            val cropRect = parseNormRect(rawUpdate["cropBox"])
            lastCropBoxRect = cropRect

            val nowWallMs = System.currentTimeMillis()
            val isSuspicious = faceDetected && (verdict == "deepfake_alert" || verdict == "caution")

            var previewPathForEvent: String? = null
            var detectionIdForEvent: String? = null
            var detectionSnapshotForEvent: String? = null
            var replacedSnapshotForEvent: String? = null
            var isDetectionEvent = false

            if (isSuspicious) {
                consecutiveNonSuspiciousFrames = 0
                val jumpedFar = faceRect != null && lastFaceBoxRect != null &&
                    computeIoU(faceRect, lastFaceBoxRect!!) <= 0.01f &&
                    computeCenterDistance(faceRect, lastFaceBoxRect!!) > 0.35f &&
                    (nowWallMs - activeDetectionStartMs) >= NEW_EPISODE_JUMP_COOLDOWN_MS

                val startNewEpisode = activeDetectionId == null || sceneCut || jumpedFar
                if (startNewEpisode) {
                    detectionSeq++
                    activeDetectionId = "cg_det_${sessionId}_${detectionSeq}"
                    activeDetectionStartMs = nowWallMs
                    activeDetectionPeakPct = -1
                    activeDetectionPeakVerdict = ""
                    activeDetectionSnapshotPath = null
                }

                val escalatedToAlert = verdict == "deepfake_alert" && activeDetectionPeakVerdict != "deepfake_alert"
                val shouldSaveExactDetectionFrame =
                    activeDetectionSnapshotPath == null ||
                        syntheticPct > activeDetectionPeakPct ||
                        escalatedToAlert

                if (shouldSaveExactDetectionFrame) {
                    val fileName = "cg_det_${sessionId}_${detectionSeq}_f${frameSequence}_${nowWallMs}.jpg"
                    val savedPath = MainActivity.saveCallGuardPreviewJpeg(
                        context = applicationContext,
                        bitmap = frameBitmap,
                        fileName = fileName,
                        maxLongEdge = CAPTURE_MAX_LONG_EDGE,
                        quality = LIVE_PREVIEW_JPEG_QUALITY
                    )
                    if (savedPath != null) {
                        val previousPath = activeDetectionSnapshotPath
                        if (previousPath != null && previousPath != savedPath) {
                            pinnedSnapshotPaths.remove(previousPath)
                            deleteFileQuietly(previousPath)
                            replacedSnapshotForEvent = previousPath
                        }
                        pinnedSnapshotPaths.add(savedPath)
                        activeDetectionSnapshotPath = savedPath
                        activeDetectionPeakPct = syntheticPct
                        activeDetectionPeakVerdict = verdict
                        sessionHasPersistedDetections = true

                        previewPathForEvent = savedPath
                        detectionIdForEvent = activeDetectionId
                        detectionSnapshotForEvent = savedPath
                        isDetectionEvent = true
                    }
                } else {
                    // Same episode, lower/equal score: keep pinned detection snapshot untouched,
                    // save a fresh ephemeral preview so the live viewfinder stays synchronized with
                    // the current frame & faceBox!
                    previewPathForEvent = saveEphemeralLiveFrame(frameBitmap)
                    detectionIdForEvent = activeDetectionId
                }
            } else {
                consecutiveNonSuspiciousFrames++
                if (consecutiveNonSuspiciousFrames >= 2 || sceneCut) {
                    activeDetectionId = null
                    activeDetectionPeakPct = -1
                    activeDetectionPeakVerdict = ""
                    activeDetectionSnapshotPath = null
                }

                if (faceDetected) {
                    // Natural face: save a fresh unique ephemeral frame (exact match for live viewfinder
                    // and fallback summary if the session never has suspicious detections)
                    val ephemeral = saveEphemeralLiveFrame(frameBitmap)
                    previewPathForEvent = ephemeral
                    if (!sessionHasPersistedDetections && ephemeral != null) {
                        val oldNat = bestNaturalUpdatePath
                        if (oldNat != null && oldNat != ephemeral) {
                            pinnedSnapshotPaths.remove(oldNat)
                            if (oldNat != lastLivePreviewPath && oldNat != prevLivePreviewPath) {
                                deleteFileQuietly(oldNat)
                            }
                        }
                        bestNaturalUpdatePath = ephemeral
                        pinnedSnapshotPaths.add(ephemeral)
                    }
                } else {
                    // No face: NEVER attach a stale face's screenshot!
                    previewPathForEvent = null
                }
            }

            if (faceDetected && faceRect != null) {
                lastFaceBoxRect = faceRect
            } else if (!faceDetected) {
                lastFaceBoxRect = null
            }

            val update = rawUpdate.toMutableMap().apply {
                put("captureScope", scope)
                put("previewImagePath", previewPathForEvent)
                put("detectionId", detectionIdForEvent)
                put("detectionSnapshotPath", detectionSnapshotForEvent)
                put("replacedSnapshotPath", replacedSnapshotForEvent)
                put("isDetectionEvent", isDetectionEvent)
                put("hasPersistedDetections", sessionHasPersistedDetections)
                put("sessionEnded", false)
            }

            val emitted = synchronized(lifecycleLock) {
                if (stopping) {
                    false
                } else {
                    lastLiveUpdate = update
                    if (isDetectionEvent && !MainActivity.hasCallGuardEventListener()) {
                        enqueuePendingDetectionEvent(update)
                    }
                    MainActivity.emitCallGuardEvent(update)
                    true
                }
            }
            if (!emitted) return

            val labelText = formatStatusLabel(verdict, syntheticPct, realPct)

            mainHandler.post {
                if (!stopping) {
                    ensureOverlaysAttachedIfAllowed()
                    updateHudAppearance(verdict, labelText)
                    if (!isSingleAppCapture && !isAppForegroundFullScreen) {
                        faceTrackerView?.updateTarget(
                            faceDetected = faceDetected,
                            left = faceRect?.left ?: 0f,
                            top = faceRect?.top ?: 0f,
                            right = faceRect?.right ?: 0f,
                            bottom = faceRect?.bottom ?: 0f,
                            verdict = verdict,
                            imageWidth = imageWidth,
                            imageHeight = imageHeight
                        )
                    } else {
                        faceTrackerView?.clearBoxImmediate()
                    }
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
            runCatching { frameBitmap.recycle() }
        }
    }

    private fun saveEphemeralLiveFrame(bitmap: Bitmap): String? {
        val path = MainActivity.saveCallGuardPreviewJpeg(
            context = applicationContext,
            bitmap = bitmap,
            fileName = "cg_live_${sessionId}_f${frameSequence}.jpg",
            maxLongEdge = CAPTURE_MAX_LONG_EDGE,
            quality = LIVE_PREVIEW_JPEG_QUALITY
        ) ?: return null

        // 2-frame sliding window grace period so Flutter never decodes a just-deleted file
        val expired = prevLivePreviewPath
        prevLivePreviewPath = lastLivePreviewPath
        lastLivePreviewPath = path
        if (expired != null && expired != path && expired !in pinnedSnapshotPaths) {
            deleteFileQuietly(expired)
        }
        return path
    }

    private fun cleanupEphemeralLivePreviews() {
        try {
            val previewDir = File(applicationContext.filesDir, "call_guard_previews")
            if (!previewDir.isDirectory) return
            val keepSet = HashSet<String>(pinnedSnapshotPaths)
            if (sessionHasPersistedDetections) {
                bestNaturalUpdatePath?.let { keepSet.remove(it) }
            } else {
                bestNaturalUpdatePath?.let { keepSet.add(it) }
            }
            val prefix = "cg_live_${sessionId}_"
            previewDir.listFiles()?.forEach { file ->
                if (file.isFile && file.name.startsWith(prefix) && file.absolutePath !in keepSet) {
                    runCatching { file.delete() }
                }
            }
        } catch (_: Exception) {
            // Best-effort cleanup
        }
    }

    private fun deleteFileQuietly(path: String) {
        runCatching { File(path).delete() }
    }

    private fun parseNormRect(raw: Any?): RectF? {
        val map = raw as? Map<*, *> ?: return null
        val l = (map["left"] as? Number)?.toFloat() ?: return null
        val t = (map["top"] as? Number)?.toFloat() ?: return null
        val r = (map["right"] as? Number)?.toFloat() ?: return null
        val b = (map["bottom"] as? Number)?.toFloat() ?: return null
        if (r <= l || b <= t) return null
        return RectF(l, t, r, b)
    }

    private fun computeIoU(a: RectF, b: RectF): Float {
        val interL = max(a.left, b.left)
        val interT = max(a.top, b.top)
        val interR = min(a.right, b.right)
        val interB = min(a.bottom, b.bottom)
        val interW = (interR - interL).coerceAtLeast(0f)
        val interH = (interB - interT).coerceAtLeast(0f)
        val interArea = interW * interH
        if (interArea <= 0f) return 0f
        val areaA = (a.width() * a.height()).coerceAtLeast(0f)
        val areaB = (b.width() * b.height()).coerceAtLeast(0f)
        val union = areaA + areaB - interArea
        return if (union > 0f) interArea / union else 0f
    }

    private fun computeCenterDistance(a: RectF, b: RectF): Float {
        return hypot((a.centerX() - b.centerX()).toDouble(), (a.centerY() - b.centerY()).toDouble()).toFloat()
    }

    private fun acquireLatestSafe(reader: ImageReader): Image? {
        return try {
            reader.acquireLatestImage()
        } catch (_: Exception) {
            null
        }
    }

    private fun drainAndCloseImage(reader: ImageReader) {
        val img = acquireLatestSafe(reader) ?: return
        runCatching { img.close() }
    }

    private fun imageToBitmap(image: Image): Bitmap? {
        val plane = image.planes.firstOrNull() ?: return null
        val pixelStride = plane.pixelStride
        val rowStride = plane.rowStride
        val width = image.width
        val height = image.height
        if (pixelStride <= 0 || width <= 0 || height <= 0) return null

        val rowBytes = width * pixelStride
        var padded: Bitmap? = null
        return try {
            val buffer = plane.buffer
            buffer.rewind()
            val paddedWidth = (rowStride / pixelStride).coerceAtLeast(width)
            val canDirectCopy = rowStride % pixelStride == 0 &&
                buffer.remaining() >= paddedWidth * height * 4
            if (canDirectCopy) {
                padded = Bitmap.createBitmap(paddedWidth, height, Bitmap.Config.ARGB_8888)
                padded.copyPixelsFromBuffer(buffer)
                if (paddedWidth == width) {
                    val direct = padded
                    padded = null
                    direct
                } else {
                    Bitmap.createBitmap(padded, 0, 0, width, height)
                }
            } else {
                // Fallback for GPUs omitting trailing row-stride padding on the final row
                val tight = ByteArray(width * height * 4)
                val rowTemp = ByteArray(rowBytes)
                val maxPos = buffer.limit()
                for (row in 0 until height) {
                    val rowOffset = row * rowStride
                    if (rowOffset + rowBytes > maxPos) break
                    buffer.position(rowOffset)
                    buffer.get(rowTemp, 0, rowBytes)
                    if (pixelStride == 4) {
                        System.arraycopy(rowTemp, 0, tight, row * width * 4, width * 4)
                    } else {
                        val dstBase = row * width * 4
                        for (x in 0 until width) {
                            val src = x * pixelStride
                            val dst = dstBase + x * 4
                            tight[dst] = rowTemp[src]
                            tight[dst + 1] = rowTemp[src + 1]
                            tight[dst + 2] = rowTemp[src + 2]
                            tight[dst + 3] = rowTemp[src + 3]
                        }
                    }
                }
                Bitmap.createBitmap(width, height, Bitmap.Config.ARGB_8888).apply {
                    copyPixelsFromBuffer(java.nio.ByteBuffer.wrap(tight))
                }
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

    // ── Realtime Face-Box Overlay & Draggable Floating HUD Pill ──────────────

    private fun canDrawOverlaysCompat(): Boolean {
        return if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.M) {
            Settings.canDrawOverlays(this)
        } else {
            true
        }
    }

    private fun ensureOverlaysAttachedIfAllowed() {
        if (stopping || !canDrawOverlaysCompat()) return
        ensureFaceTrackerOverlayAttached()
        ensureHudAttachedIfAllowed()
    }

    private fun ensureFaceTrackerOverlayAttached() {
        if (stopping || faceTrackerView != null || !canDrawOverlaysCompat()) return
        try {
            val wm = windowManager ?: (getSystemService(Context.WINDOW_SERVICE) as WindowManager).also {
                windowManager = it
            }
            val tracker = FaceTrackerOverlayView(this)
            val windowType = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
            } else {
                @Suppress("DEPRECATION")
                WindowManager.LayoutParams.TYPE_PHONE
            }

            // NEVER set FLAG_SECURE on full-screen overlay — SurfaceFlinger would render black in MediaProjection.
            val params = WindowManager.LayoutParams(
                WindowManager.LayoutParams.MATCH_PARENT,
                WindowManager.LayoutParams.MATCH_PARENT,
                windowType,
                WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCHABLE or
                    WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                    WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN or
                    WindowManager.LayoutParams.FLAG_LAYOUT_NO_LIMITS,
                PixelFormat.TRANSLUCENT
            ).apply {
                gravity = Gravity.TOP or Gravity.START
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                    layoutInDisplayCutoutMode =
                        WindowManager.LayoutParams.LAYOUT_IN_DISPLAY_CUTOUT_MODE_SHORT_EDGES
                }
                if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
                    fitInsetsTypes = 0
                }
            }

            wm.addView(tracker, params)
            faceTrackerView = tracker
        } catch (e: Exception) {
            Log.w(TAG, "Unable to attach realtime face tracker overlay", e)
            faceTrackerView = null
        }
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun ensureHudAttachedIfAllowed() {
        if (stopping || hudRoot != null || hudSuppressed || !canDrawOverlaysCompat()) return

        try {
            val wm = windowManager ?: (getSystemService(Context.WINDOW_SERVICE) as WindowManager).also {
                windowManager = it
            }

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

    private fun removeOverlays() {
        val hud = hudRoot
        val tracker = faceTrackerView
        hudRoot = null
        hudBackground = null
        hudDotDrawable = null
        hudLabel = null
        hudLayoutParams = null
        faceTrackerView = null
        val wm = windowManager
        windowManager = null

        if (hud == null && tracker == null) return
        val action = Runnable {
            tracker?.clearBoxImmediate()
            if (tracker != null) runCatching { wm?.removeViewImmediate(tracker) }
            if (hud != null) runCatching { wm?.removeViewImmediate(hud) }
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
        framesAnalyzed: Int = 0,
        hasPersistedDetections: Boolean = false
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
            "detectionId" to null,
            "detectionSnapshotPath" to null,
            "replacedSnapshotPath" to null,
            "isDetectionEvent" to false,
            "sceneCut" to false,
            "hasPersistedDetections" to hasPersistedDetections,
            "sessionEnded" to sessionEnded
        )
    }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).roundToInt()

    private fun dpF(value: Float): Float =
        value * resources.displayMetrics.density
}
