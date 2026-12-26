package ph.pixel6.hinto_muna

import android.annotation.SuppressLint
import android.app.KeyguardManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.BroadcastReceiver
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.ServiceInfo
import android.graphics.Color
import android.graphics.PixelFormat
import android.graphics.drawable.Drawable
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.SystemClock
import android.provider.Settings
import android.util.Log
import android.util.TypedValue
import android.view.Gravity
import android.view.KeyEvent
import android.view.MotionEvent
import android.view.View
import android.view.ViewConfiguration
import android.view.WindowInsets
import android.view.WindowManager
import android.view.inputmethod.EditorInfo
import android.view.inputmethod.InputMethodManager
import android.widget.EditText
import android.widget.FrameLayout
import android.widget.ImageView
import android.widget.LinearLayout
import android.widget.TextView
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import io.flutter.plugin.common.MethodChannel
import java.lang.ref.WeakReference

/**
 * Guardia Floating Deepfake Bubble — a user-initiated
 * `SYSTEM_ALERT_WINDOW` overlay that floats a small draggable Guardia
 * shield bubble over other apps (e.g. while on a video call).
 *
 * Play-policy safety notes:
 * - Requires the "Appear on top" / draw-over-other-apps permission, granted
 *   only after an explicit in-app disclosure in Settings.
 * - The bubble NEVER intercepts touches meant for other apps (its window is
 *   WRAP_CONTENT around itself; expanded menus and read-only result cards use
 *   FLAG_NOT_FOCUSABLE + FLAG_NOT_TOUCH_MODAL + FLAG_WATCH_OUTSIDE_TOUCH),
 *   shows no ads, and reads no content from other apps.
 * - "Start detection" launches Android's per-session MediaProjection consent
 *   dialog — nothing is captured or uploaded from this overlay.
 * - OFF by default; state (enabled/hidden/position) persists in
 *   [PREFS_NAME] SharedPreferences.
 */
class GuardiaBubbleService : Service() {

    companion object {
        private const val TAG = "GuardiaBubble"
        private const val CHANNEL_ID = "guardia_bubble"
        private const val NOTIFICATION_ID = 7410
        private const val PREFS_NAME = "guardia_bubble"
        const val KEY_ENABLED = "bubble_enabled"
        const val KEY_HIDDEN = "bubble_hidden"
        private const val KEY_POS_X = "bubble_pos_x"
        private const val KEY_POS_Y = "bubble_pos_y"

        const val ACTION_SET_HIDDEN = "ph.pixel6.hinto_muna.BUBBLE_SET_HIDDEN"
        const val ACTION_STOP = "ph.pixel6.hinto_muna.BUBBLE_STOP"
        const val EXTRA_HIDDEN = "hidden"

        /** Intent extra MainActivity reads to route bubble actions into Flutter. */
        const val EXTRA_BUBBLE_ACTION = "guardia_bubble_action"
        const val ACTION_OPEN_APP = "open_app"
        const val ACTION_START_DETECTION = "start_detection"
        const val ACTION_SHOW_ALERT_RESULT = "show_alert_result"

        private const val BRIDGE_CHANNEL = "ph.pixel6.hinto_muna/bridge"
        private const val BUBBLE_SCAN_METHOD = "bubbleScanText"
        private const val SCAN_REQUEST_TIMEOUT_MS = 8000L
        private const val MAX_SCAN_TEXT_CHARS = 8_000

        private const val BUBBLE_SIZE_DP = 50f
        private const val EDGE_MARGIN_DP = 8f
        private const val TOOLBAR_GAP_DP = 8f

        private const val COLOR_BRAND = 0xFFD91E2A.toInt()
        private const val COLOR_NEUTRAL = 0xFF3A3F4A.toInt()
        private const val COLOR_LOW_RISK = 0xFF1E9E5A.toInt()
        private const val COLOR_CAUTION = 0xFFF59E0B.toInt()
        private const val COLOR_ALERT = 0xFFEF4444.toInt()
        private const val COLOR_TOOLBAR_BG = 0xF2121316.toInt()
        private const val COLOR_TOOLBAR_TEXT = 0xFFF8FAFC.toInt()

        @Volatile
        var isServiceRunning: Boolean = false

        @Volatile
        private var runningInstance: WeakReference<GuardiaBubbleService>? = null

        /**
         * Temporarily hides/restores the floating bubble during CallGuardService's
         * 2-VSync clean capture gate so inference crops and saved snapshots never
         * include the overlay bubble.
         */
        fun setTempHiddenForCapture(hidden: Boolean) {
            val svc = runningInstance?.get() ?: return
            val apply = {
                val bubble = svc.bubbleView
                if (bubble != null) {
                    bubble.visibility = if (hidden) View.INVISIBLE else View.VISIBLE
                }
            }
            if (Looper.myLooper() == Looper.getMainLooper()) {
                apply()
            } else {
                svc.mainHandler.post(apply)
            }
        }

        fun prefs(context: Context) =
            context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)

        fun isEnabled(context: Context): Boolean =
            prefs(context).getBoolean(KEY_ENABLED, false)

        fun isHidden(context: Context): Boolean =
            prefs(context).getBoolean(KEY_HIDDEN, false)

        // ── Deepfake daily-quota mirror (Dart ProEntitlement owns the rules;
        //    these helpers read/write the SAME FlutterSharedPreferences keys
        //    so bubble-started scans consume quota identically) ──────────

        private const val FLUTTER_PREFS = "FlutterSharedPreferences"
        private const val PREF_PRO_UNLOCKED =
            "flutter.guardia_lifetime_unlocked_v1"
        private const val PREF_DEEPFAKE_DAY =
            "flutter.guardia_deepfake_day_v1"
        private const val PREF_DEEPFAKE_COUNT =
            "flutter.guardia_deepfake_count_v1"
        private const val DEEPFAKE_DAILY_CAP_FREE = 10

        private fun flutterPrefs(context: Context) =
            context.getSharedPreferences(FLUTTER_PREFS, Context.MODE_PRIVATE)

        private fun todayKey(): String =
            java.text.SimpleDateFormat("yyyy-MM-dd", java.util.Locale.US)
                .format(java.util.Date())

        // Mirrors ProEntitlement.isPro for the native side. NOTE:
        // GUARDIA_PRO_OWNER is a Dart --dart-define and invisible here, so
        // owner builds may see the free-quota path from the bubble — a rare
        // dev-only edge case.
        private fun isProNative(context: Context): Boolean =
            flutterPrefs(context).getBoolean(PREF_PRO_UNLOCKED, false) ||
                BuildConfig.DISTRIBUTION_CHANNEL == "direct"

        // True when a bubble-initiated scan may start without routing to
        // the in-app paywall (Lifetime / Direct / free quota remaining).
        private fun deepfakeUsesToday(context: Context): Int {
            val prefs = flutterPrefs(context)
            val day = prefs.getString(PREF_DEEPFAKE_DAY, "") ?: ""
            if (day != todayKey()) return 0
            return (prefs.all[PREF_DEEPFAKE_COUNT] as? Number)?.toInt() ?: 0
        }

        fun canStartDeepfakeScan(context: Context): Boolean {
            if (isProNative(context)) return true
            return deepfakeUsesToday(context) < DEEPFAKE_DAILY_CAP_FREE
        }

        // Counts one bubble-started scan against the free daily quota.
        // Called only after MediaProjection consent is granted — denied
        // consent never consumes quota (same as the in-app flow).
        fun recordDeepfakeScanUse(context: Context) {
            if (isProNative(context)) return
            val prefs = flutterPrefs(context)
            prefs.edit()
                .putString(PREF_DEEPFAKE_DAY, todayKey())
                .putLong(PREF_DEEPFAKE_COUNT, (deepfakeUsesToday(context) + 1).toLong())
                .apply()
        }
    }

    private data class ScreenBounds(
        val left: Int,
        val top: Int,
        val right: Int,
        val bottom: Int,
    ) {
        val width: Int get() = (right - left).coerceAtLeast(1)
        val height: Int get() = (bottom - top).coerceAtLeast(1)
    }

    private val mainHandler = Handler(Looper.getMainLooper())
    private var windowManager: WindowManager? = null
    private var cachedAppIcon: Drawable? = null
    private var bubbleView: FrameLayout? = null
    private var bubbleDot: View? = null
    private var bubbleCircle: GradientDrawable? = null
    private var bubbleIcon: ImageView? = null
    private var bubblePct: TextView? = null
    private var toolbarView: LinearLayout? = null
    private var popupView: View? = null
    private var scanInputCard: View? = null
    private var scanInput: EditText? = null
    private var expanded = false
    private var popupOpen = false

    @Volatile
    private var destroyed = false
    private var activeScanToken = 0L
    private var outsideDismissedAtMs = 0L

    private var bubbleParams: WindowManager.LayoutParams? = null
    private var toolbarParams: WindowManager.LayoutParams? = null
    private var popupParams: WindowManager.LayoutParams? = null

    private var downRawX = 0f
    private var downRawY = 0f
    private var downX = 0
    private var downY = 0
    private var dragged = false

    private fun overlayWindowType(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            WindowManager.LayoutParams.TYPE_APPLICATION_OVERLAY
        } else {
            @Suppress("DEPRECATION")
            WindowManager.LayoutParams.TYPE_PHONE
        }

    private fun resolveScreenBounds(): ScreenBounds {
        val wm = windowManager ?: (getSystemService(Context.WINDOW_SERVICE) as? WindowManager)
        if (wm != null && Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            val metrics = wm.currentWindowMetrics
            val bounds = metrics.bounds
            val insets = metrics.windowInsets.getInsetsIgnoringVisibility(
                WindowInsets.Type.systemBars() or WindowInsets.Type.displayCutout(),
            )
            val left = insets.left.coerceAtLeast(0)
            val top = insets.top.coerceAtLeast(0)
            val right = (bounds.width() - insets.right).coerceAtLeast(left + 1)
            val bottom = (bounds.height() - insets.bottom).coerceAtLeast(top + 1)
            return ScreenBounds(left, top, right, bottom)
        }
        val metrics = resources.displayMetrics
        return ScreenBounds(
            left = 0,
            top = 0,
            right = metrics.widthPixels.coerceAtLeast(1),
            bottom = metrics.heightPixels.coerceAtLeast(1),
        )
    }

    private fun responsivePopupWidthPx(): Int {
        val bounds = resolveScreenBounds()
        val margin = dpToPx(EDGE_MARGIN_DP)
        val maxAvail = (bounds.width - 2 * margin).coerceAtLeast(dpToPx(220f))
        return minOf(dpToPx(340f), maxAvail)
    }

    private fun startVerdictPoll() {
        mainHandler.removeCallbacks(verdictPoll)
        if (!destroyed && bubbleView != null) {
            mainHandler.post(verdictPoll)
        }
    }

    private fun stopVerdictPoll() {
        mainHandler.removeCallbacks(verdictPoll)
    }

    private val verdictPoll = object : Runnable {
        override fun run() {
            if (destroyed || bubbleView == null) return
            if (!Settings.canDrawOverlays(this@GuardiaBubbleService)) {
                shutdown()
                return
            }
            // Each refresh is isolated: a failure in one must not kill the
            // poll loop (which would freeze tint/%/clamp forever).
            runCatching { refreshVerdictTint() }
            runCatching { refreshScanHud() }
            runCatching { clampBubbleToScreen() }
            if (!destroyed && bubbleView != null) {
                mainHandler.postDelayed(this, 1000L)
            }
        }
    }

    private val keyguardReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (destroyed) return
            when (intent?.action) {
                Intent.ACTION_USER_PRESENT -> {
                    // Unlocking counts as a screen change: a user-hidden
                    // bubble comes back automatically.
                    prefs(this@GuardiaBubbleService)
                        .edit().putBoolean(KEY_HIDDEN, false).apply()
                    if (isEnabled(this@GuardiaBubbleService) &&
                        !isKeyguardLocked()
                    ) {
                        showBubbleViews()
                        updateNotification()
                    }
                }
                Intent.ACTION_SCREEN_OFF -> hideBubbleViews()
                Intent.ACTION_CONFIGURATION_CHANGED -> {
                    // Rotation / fold / multi-window / resize: collapse any
                    // expanded overlay immediately and re-clamp only if the
                    // bubble is currently visible (never un-hide a hidden bubble).
                    collapseToolbar(immediate = true)
                    if (bubbleView != null) {
                        mainHandler.post {
                            if (!destroyed && bubbleView != null) {
                                clampBubbleToScreen()
                            }
                        }
                    }
                }
            }
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onCreate() {
        super.onCreate()
        destroyed = false
        runningInstance = WeakReference(this)
        windowManager = getSystemService(Context.WINDOW_SERVICE) as? WindowManager
        cachedAppIcon = runCatching {
            packageManager.getApplicationIcon(packageName)
        }.getOrNull()
        createNotificationChannel()
        val filter = IntentFilter().apply {
            addAction(Intent.ACTION_USER_PRESENT)
            addAction(Intent.ACTION_SCREEN_OFF)
            addAction(Intent.ACTION_CONFIGURATION_CHANGED)
        }
        ContextCompat.registerReceiver(
            this,
            keyguardReceiver,
            filter,
            ContextCompat.RECEIVER_NOT_EXPORTED,
        )
    }

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (intent == null) {
            if (!isEnabled(this) || !Settings.canDrawOverlays(this)) {
                stopSelf()
                return START_NOT_STICKY
            }
            if (!tryStartAsForeground()) return START_NOT_STICKY
            isServiceRunning = true
            if (!isHidden(this) && !isKeyguardLocked()) {
                showBubbleViews()
            }
            return START_NOT_STICKY
        }

        when (intent.action) {
            ACTION_STOP -> {
                shutdown()
                return START_NOT_STICKY
            }
            ACTION_SET_HIDDEN -> {
                if (!isEnabled(this) || !Settings.canDrawOverlays(this)) {
                    if (!Settings.canDrawOverlays(this)) {
                        prefs(this).edit()
                            .putBoolean(KEY_ENABLED, false)
                            .putBoolean(KEY_HIDDEN, false)
                            .apply()
                    }
                    stopSelf()
                    return START_NOT_STICKY
                }
                if (!isServiceRunning) {
                    if (!tryStartAsForeground()) return START_NOT_STICKY
                    isServiceRunning = true
                }
                val hidden = intent.getBooleanExtra(EXTRA_HIDDEN, false)
                prefs(this).edit().putBoolean(KEY_HIDDEN, hidden).apply()
                if (hidden) {
                    collapseToolbar(immediate = true)
                    hideBubbleViews()
                } else if (!isKeyguardLocked()) {
                    showBubbleViews()
                }
                updateNotification()
                return START_NOT_STICKY
            }
        }

        // Default start flow (started via startForegroundService).
        if (!isEnabled(this) || !Settings.canDrawOverlays(this)) {
            prefs(this).edit()
                .putBoolean(KEY_ENABLED, false)
                .putBoolean(KEY_HIDDEN, false)
                .apply()
            if (!isServiceRunning) {
                runCatching { startAsForeground() }
            }
            shutdown()
            return START_NOT_STICKY
        }

        if (!tryStartAsForeground()) return START_NOT_STICKY
        isServiceRunning = true
        if (!isHidden(this) && !isKeyguardLocked()) {
            showBubbleViews()
        }
        return START_NOT_STICKY
    }

    override fun onDestroy() {
        destroyed = true
        activeScanToken++
        if (runningInstance?.get() === this) {
            runningInstance = null
        }
        mainHandler.removeCallbacksAndMessages(null)
        runCatching { unregisterReceiver(keyguardReceiver) }
        removeBubbleViews()
        windowManager = null
        isServiceRunning = false
        super.onDestroy()
    }

    // ── Overlay bubble ────────────────────────────────────────────────────────

    private fun showBubbleViews() {
        if (destroyed || bubbleView != null) return
        if (!Settings.canDrawOverlays(this)) return
        val wm = windowManager ?: return
        val bounds = resolveScreenBounds()
        val bubbleSizePx = dpToPx(BUBBLE_SIZE_DP)

        val bubble = FrameLayout(this).apply {
            layoutParams = FrameLayout.LayoutParams(bubbleSizePx, bubbleSizePx)
            clipChildren = true
            clipToPadding = true
        }
        val circle = GradientDrawable().apply {
            shape = GradientDrawable.OVAL
            setColor(COLOR_BRAND)
            setStroke(dpToPx(2f), Color.WHITE)
        }
        bubble.background = circle

        val icon = ImageView(this).apply {
            // The real launcher icon (adaptive-aware) instead of a glyph.
            val appIcon = cachedAppIcon?.constantState?.newDrawable(resources)?.mutate()
                ?: cachedAppIcon
            if (appIcon != null) {
                setImageDrawable(appIcon)
            } else {
                setImageResource(R.drawable.ic_bubble_guard)
            }
            scaleType = ImageView.ScaleType.FIT_CENTER
            // Adaptive icons carry their own inner padding, so a larger
            // inset keeps the logo from overflowing the circle.
            val pad = dpToPx(7f)
            setPadding(pad, pad, pad, pad)
            // Explicit fixed size: never let the launcher icon's intrinsic
            // size inflate the overlay window.
            layoutParams = FrameLayout.LayoutParams(bubbleSizePx, bubbleSizePx)
        }
        bubble.addView(icon)

        // While a Call Guard scan runs the launcher icon is swapped for the
        // live synthetic-% readout (e.g. "72%").
        val pct = TextView(this).apply {
            // WRAP_CONTENT + FrameLayout gravity CENTER: the overlay window
            // measures wrap-content, so MATCH_PARENT children don't center
            // reliably — this pins the readout dead-center in the circle.
            layoutParams = FrameLayout.LayoutParams(
                FrameLayout.LayoutParams.WRAP_CONTENT,
                FrameLayout.LayoutParams.WRAP_CONTENT,
                Gravity.CENTER,
            )
            gravity = Gravity.CENTER
            setTextColor(Color.WHITE)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 15f)
            typeface = android.graphics.Typeface.DEFAULT_BOLD
            maxLines = 1
            isSingleLine = true
            includeFontPadding = false
            visibility = View.GONE
        }
        bubble.addView(pct)

        val dotSize = dpToPx(7f)
        val dot = View(this).apply {
            layoutParams = FrameLayout.LayoutParams(dotSize, dotSize).apply {
                gravity = Gravity.TOP or Gravity.END
                topMargin = dpToPx(2f)
                marginEnd = dpToPx(2f)
            }
            background = GradientDrawable().apply {
                shape = GradientDrawable.OVAL
                setColor(COLOR_NEUTRAL)
                setStroke(dpToPx(2f), Color.WHITE)
            }
        }
        bubble.addView(dot)

        val savedX = prefs(this).getInt(KEY_POS_X, -1)
        val savedY = prefs(this).getInt(KEY_POS_Y, -1)
        val edgeMargin = dpToPx(EDGE_MARGIN_DP)
        val defaultX = (bounds.right - bubbleSizePx - edgeMargin).coerceAtLeast(bounds.left)
        val defaultY = bounds.top + (bounds.height * 0.62f).toInt()
        val x = (if (savedX >= 0) savedX else defaultX).coerceIn(
            bounds.left,
            (bounds.right - bubbleSizePx).coerceAtLeast(bounds.left),
        )
        val y = (if (savedY >= 0) savedY else defaultY).coerceIn(
            bounds.top,
            (bounds.bottom - bubbleSizePx).coerceAtLeast(bounds.top),
        )

        val lp = WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayWindowType(),
            WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
                WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
                WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            this.x = x
            this.y = y
        }

        attachBubbleGestures(bubble)
        try {
            wm.addView(bubble, lp)
        } catch (e: Exception) {
            Log.w(TAG, "Failed to attach floating bubble overlay", e)
            shutdown()
            return
        }

        bubbleCircle = circle
        bubbleIcon = icon
        bubblePct = pct
        bubbleDot = dot
        bubbleView = bubble
        bubbleParams = lp

        CallGuardService.hudSuppressed = true
        CallGuardService.syncHudSuppression()
        refreshVerdictTint()
        refreshScanHud()
        startVerdictPoll()
    }

    private fun removeBubbleViews() {
        activeScanToken++
        stopVerdictPoll()
        collapseToolbar(immediate = true)
        val wm = windowManager
        bubbleView?.let { v ->
            v.animate().cancel()
            if (wm != null && v.parent != null) {
                runCatching { wm.removeViewImmediate(v) }
            }
        }
        bubbleView = null
        bubbleDot = null
        bubbleCircle = null
        bubbleIcon = null
        bubblePct = null
        toolbarView = null
        popupView = null
        scanInputCard = null
        scanInput = null
        bubbleParams = null
        toolbarParams = null
        popupParams = null
        CallGuardService.hudSuppressed = false
        CallGuardService.syncHudSuppression()
    }

    private fun hideBubbleViews() {
        removeBubbleViews()
    }

    private fun isKeyguardLocked(): Boolean {
        val km = getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
        return km?.isKeyguardLocked == true
    }

    private fun clampBubbleToScreen() {
        val params = bubbleParams ?: return
        val view = bubbleView ?: return
        val wm = windowManager ?: return
        val bounds = resolveScreenBounds()
        val bubbleSize = dpToPx(BUBBLE_SIZE_DP)
        val viewW = if (view.width > 0) view.width else bubbleSize
        val viewH = if (view.height > 0) view.height else bubbleSize
        val clampedX = params.x.coerceIn(
            bounds.left,
            (bounds.right - viewW).coerceAtLeast(bounds.left),
        )
        val clampedY = params.y.coerceIn(
            bounds.top,
            (bounds.bottom - viewH).coerceAtLeast(bounds.top),
        )
        if (clampedX != params.x || clampedY != params.y) {
            params.x = clampedX
            params.y = clampedY
            prefs(this).edit()
                .putInt(KEY_POS_X, clampedX)
                .putInt(KEY_POS_Y, clampedY)
                .apply()
            runCatching { wm.updateViewLayout(view, params) }
        }
    }

    private inner class ToolbarRootLayout(context: Context) : LinearLayout(context) {
        @SuppressLint("ClickableViewAccessibility")
        override fun onTouchEvent(event: MotionEvent): Boolean {
            if (event.actionMasked == MotionEvent.ACTION_OUTSIDE) {
                outsideDismissedAtMs = SystemClock.elapsedRealtime()
                collapseToolbar()
                return true
            }
            return super.onTouchEvent(event)
        }
    }

    private inner class PopupRootLayout(context: Context) : LinearLayout(context) {
        override fun dispatchKeyEvent(event: KeyEvent): Boolean {
            if (event.keyCode == KeyEvent.KEYCODE_BACK) {
                if (event.action == KeyEvent.ACTION_UP && !event.isCanceled) {
                    dismissPopup()
                }
                return true
            }
            return super.dispatchKeyEvent(event)
        }

        @SuppressLint("ClickableViewAccessibility")
        override fun onTouchEvent(event: MotionEvent): Boolean {
            if (event.actionMasked == MotionEvent.ACTION_OUTSIDE) {
                outsideDismissedAtMs = SystemClock.elapsedRealtime()
                dismissPopup()
                return true
            }
            return super.onTouchEvent(event)
        }
    }

    private var toolbarIsLeft = false
    private var toolbarWasRunning: Boolean? = null
    private var toolbarWasAlert: Boolean? = null
    private var sessionHadDetection = false

    // Vertical icons+labels menu: each row is a small icon badge with plain
    // (background-less) text beside it. The container itself is transparent
    // so only the icons and labels float over the other app. When the bubble
    // hugs the LEFT edge the layout mirrors: icon at the left end, label to
    // its right — keeping the icon nearest the bubble on either side.
    @SuppressLint("ClickableViewAccessibility")
    private fun buildToolbar(
        mirrorLeft: Boolean,
        scanRunning: Boolean,
        hasAlertResult: Boolean,
    ): LinearLayout {
        val toolbar = ToolbarRootLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
        }

        fun menuItem(iconRes: Int, label: String, onClick: () -> Unit) {
            val row = LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                minimumHeight = dpToPx(38f)
                isClickable = true
                isFocusable = true
                contentDescription = label
            }
            val badge = FrameLayout(this@GuardiaBubbleService).apply {
                layoutParams = LinearLayout.LayoutParams(
                    dpToPx(34f),
                    dpToPx(34f),
                )
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(0xE6131316.toInt())
                    setStroke(dpToPx(1f), 0x33FFFFFF)
                }
                val icon = ImageView(this@GuardiaBubbleService).apply {
                    setImageResource(iconRes)
                    scaleType = ImageView.ScaleType.FIT_CENTER
                    val pad = dpToPx(8f)
                    setPadding(pad, pad, pad, pad)
                }
                addView(icon)
            }
            val labelView = TextView(this@GuardiaBubbleService).apply {
                layoutParams = LinearLayout.LayoutParams(
                    dpToPx(112f),
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                )
                text = label
                setTextColor(COLOR_TOOLBAR_TEXT)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12.5f)
                typeface = android.graphics.Typeface.DEFAULT_BOLD
                // Legibility over any app background without a card.
                setShadowLayer(3f, 0f, 1f, 0x99000000.toInt())
            }
            if (mirrorLeft) {
                labelView.gravity = Gravity.START
                labelView.setPadding(dpToPx(10f), 0, 0, 0)
                row.addView(badge)
                row.addView(labelView)
            } else {
                labelView.gravity = Gravity.END
                labelView.setPadding(0, 0, dpToPx(10f), 0)
                row.addView(labelView)
                row.addView(badge)
            }
            row.setOnTouchListener { v, event ->
                when (event.actionMasked) {
                    MotionEvent.ACTION_DOWN -> v.alpha = 0.6f
                    MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> v.alpha = 1f
                }
                false
            }
            row.setOnClickListener { onClick() }
            toolbar.addView(row)
        }

        // Top-most item opens the floating scan-check popup (paste text ->
        // ScamAnalyzer via the standard share-intake pipeline).
        menuItem(R.drawable.ic_bubble_scan, "Scan check") {
            expandScanPopup()
        }

        // Bottom-most item is the primary action (closest to the bubble).
        menuItem(R.drawable.ic_bubble_eye, "Hide this button") {
            collapseToolbar(immediate = true)
            prefs(this@GuardiaBubbleService).edit()
                .putBoolean(KEY_HIDDEN, true)
                .apply()
            hideBubbleViews()
            updateNotification()
        }
        menuItem(R.drawable.ic_bubble_apps, "Open app") {
            collapseToolbar()
            launchAppAction(ACTION_OPEN_APP)
        }
        if (hasAlertResult) {
            menuItem(R.drawable.ic_bubble_alert, "Show alert result") {
                collapseToolbar()
                // One-shot: the item disappears from the menu once used.
                // It re-arms automatically on the next detection event.
                sessionHadDetection = false
                launchAppAction(ACTION_SHOW_ALERT_RESULT)
            }
        }
        if (scanRunning) {
            menuItem(R.drawable.ic_bubble_close, "Stop detection") {
                stopDetection()
            }
        } else {
            menuItem(R.drawable.ic_bubble_play, "Start detection") {
                collapseToolbar()
                startDetection()
            }
        }
        return toolbar
    }

    @SuppressLint("ClickableViewAccessibility")
    private fun attachBubbleGestures(bubble: View) {
        val touchSlop = ViewConfiguration.get(this).scaledTouchSlop
        var downConsumedOpen = false
        bubble.setOnTouchListener { v, event ->
            val params = bubbleParams ?: return@setOnTouchListener false
            val wm = windowManager ?: return@setOnTouchListener false
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> {
                    downRawX = event.rawX
                    downRawY = event.rawY
                    downX = params.x
                    downY = params.y
                    dragged = false
                    downConsumedOpen = expanded || popupOpen ||
                        (SystemClock.elapsedRealtime() - outsideDismissedAtMs) < 100L
                    true
                }
                MotionEvent.ACTION_MOVE -> {
                    val dx = (event.rawX - downRawX).toInt()
                    val dy = (event.rawY - downRawY).toInt()
                    if (!dragged && (kotlin.math.abs(dx) > touchSlop ||
                            kotlin.math.abs(dy) > touchSlop)
                    ) {
                        dragged = true
                        collapseToolbar()
                    }
                    if (dragged) {
                        val bounds = resolveScreenBounds()
                        val rootView = bubbleView ?: v
                        val bubbleSize = dpToPx(BUBBLE_SIZE_DP)
                        val viewW = if (rootView.width > 0) rootView.width else bubbleSize
                        val viewH = if (rootView.height > 0) rootView.height else bubbleSize
                        params.x = (downX + dx).coerceIn(
                            bounds.left,
                            (bounds.right - viewW).coerceAtLeast(bounds.left),
                        )
                        params.y = (downY + dy).coerceIn(
                            bounds.top,
                            (bounds.bottom - viewH).coerceAtLeast(bounds.top),
                        )
                        runCatching { wm.updateViewLayout(rootView, params) }
                    }
                    true
                }
                MotionEvent.ACTION_UP -> {
                    if (!dragged) {
                        v.performClick()
                        // Tap: popup first, then normal toolbar toggle.
                        if (popupOpen) {
                            dismissPopup()
                        } else if (expanded) {
                            collapseToolbar()
                        } else if (!downConsumedOpen) {
                            expandToolbar()
                        }
                    } else {
                        snapToNearestEdge(params)
                        prefs(this@GuardiaBubbleService).edit()
                            .putInt(KEY_POS_X, params.x)
                            .putInt(KEY_POS_Y, params.y)
                            .apply()
                    }
                    true
                }
                MotionEvent.ACTION_CANCEL -> {
                    if (dragged) {
                        snapToNearestEdge(params)
                        prefs(this@GuardiaBubbleService).edit()
                            .putInt(KEY_POS_X, params.x)
                            .putInt(KEY_POS_Y, params.y)
                            .apply()
                    }
                    dragged = false
                    true
                }
                else -> false
            }
        }
    }

    private fun snapToNearestEdge(params: WindowManager.LayoutParams) {
        val view = bubbleView ?: return
        val bounds = resolveScreenBounds()
        val bubbleSize = dpToPx(BUBBLE_SIZE_DP)
        val viewW = if (view.width > 0) view.width else bubbleSize
        val viewH = if (view.height > 0) view.height else bubbleSize
        val centerX = params.x + viewW / 2
        val margin = dpToPx(EDGE_MARGIN_DP)
        val minX = (bounds.left + margin)
            .coerceAtMost((bounds.right - viewW).coerceAtLeast(bounds.left))
        val maxX = (bounds.right - viewW - margin).coerceAtLeast(minX)
        params.x = if (centerX < bounds.left + bounds.width / 2) minX else maxX
        params.y = params.y.coerceIn(
            bounds.top,
            (bounds.bottom - viewH).coerceAtLeast(bounds.top),
        )
        val wm = windowManager ?: return
        runCatching { wm.updateViewLayout(view, params) }
    }

    // Positions the toolbar card above the bubble (or below when there is
    // no room above), horizontally centered on the bubble and clamped to
    // the screen edges.
    private fun positionToolbar() {
        val toolbar = toolbarView ?: return
        val params = bubbleParams ?: return
        val wm = windowManager ?: return
        val bounds = resolveScreenBounds()
        val gap = dpToPx(TOOLBAR_GAP_DP)
        val margin = dpToPx(EDGE_MARGIN_DP)
        val bubbleSize = dpToPx(BUBBLE_SIZE_DP)

        val wSpec = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
        val hSpec = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
        toolbar.measure(wSpec, hSpec)
        val tw = toolbar.measuredWidth.coerceAtLeast(dpToPx(140f))
        val th = toolbar.measuredHeight.coerceAtLeast(dpToPx(110f))
        // Grow/shrink from the bottom edge so the card "unfurls" upward
        // out of the bubble.
        toolbar.pivotX = tw / 2f
        toolbar.pivotY = th.toFloat()

        val bubbleCenterX = params.x + bubbleSize / 2
        val tx = (bubbleCenterX - tw / 2).coerceIn(
            bounds.left + margin,
            (bounds.right - tw - margin).coerceAtLeast(bounds.left + margin),
        )
        var ty = params.y - th - gap
        if (ty < bounds.top + margin) {
            ty = params.y + bubbleSize + gap
        }
        val clampedY = ty.coerceIn(
            bounds.top + margin,
            (bounds.bottom - th - margin).coerceAtLeast(bounds.top + margin),
        )

        val flags = WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE or
            WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
            WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH or
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
        val lp = toolbarParams ?: WindowManager.LayoutParams(
            WindowManager.LayoutParams.WRAP_CONTENT,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayWindowType(),
            flags,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
        }
        lp.flags = flags
        lp.x = tx
        lp.y = clampedY
        toolbarParams = lp
        if (toolbar.parent == null) {
            runCatching { wm.addView(toolbar, lp) }
        } else {
            runCatching { wm.updateViewLayout(toolbar, lp) }
        }
    }

    // True when the bubble's center sits on the left half of the screen.
    private fun bubbleIsLeft(): Boolean {
        val params = bubbleParams ?: return false
        val bounds = resolveScreenBounds()
        return params.x + dpToPx(BUBBLE_SIZE_DP) / 2 < bounds.left + bounds.width / 2
    }

    private fun expandToolbar() {
        val root = bubbleView ?: return
        val wm = windowManager ?: return
        // (Re)build the menu when the bubble crossed to the other edge so
        // the icon stays nearest the bubble.
        val isLeft = bubbleIsLeft()
        val scanRunning = CallGuardService.isRunning()
        if (toolbarView == null || toolbarIsLeft != isLeft ||
            toolbarWasRunning != scanRunning ||
            toolbarWasAlert != sessionHadDetection
        ) {
            toolbarView?.let { old ->
                old.animate().cancel()
                if (old.parent != null) {
                    runCatching { wm.removeViewImmediate(old) }
                }
            }
            toolbarView = buildToolbar(isLeft, scanRunning, sessionHadDetection)
            toolbarIsLeft = isLeft
            toolbarWasRunning = scanRunning
            toolbarWasAlert = sessionHadDetection
        }
        val toolbar = toolbarView ?: return
        expanded = true
        // Re-clamp first so the card anchors to the bubble's final position.
        clampBubbleToScreen()
        positionToolbar()
        // Cancel any in-flight collapse animation before replaying expand.
        toolbar.animate().cancel()
        // Expand animation: card unfurls upward from the bubble while the
        // bubble does a quick press-in pop.
        toolbar.apply {
            alpha = 0f
            scaleX = 0.7f
            scaleY = 0.7f
            translationY = dpToPx(10f).toFloat()
            animate()
                .alpha(1f)
                .scaleX(1f)
                .scaleY(1f)
                .translationY(0f)
                .setDuration(190)
                .setInterpolator(android.view.animation.DecelerateInterpolator())
                .start()
        }
        root.animate()
            .scaleX(0.88f)
            .scaleY(0.88f)
            .setDuration(90)
            .withEndAction {
                root.animate()
                    .scaleX(1f)
                    .scaleY(1f)
                    .setDuration(110)
                    .setInterpolator(android.view.animation.OvershootInterpolator(1.6f))
                    .start()
            }
            .start()
    }

    // Floating scan-check popup: paste field on the left, action buttons
    // (Paste / Scan / Close) stacked on the right edge. Separate focusable
    // overlay window while editing so the soft keyboard can appear; outside
    // taps (ACTION_OUTSIDE) or KEYCODE_BACK dismiss it cleanly.
    private fun buildScanPopup(): View {
        val card = PopupRootLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.CENTER_VERTICAL
            background = GradientDrawable().apply {
                cornerRadius = dpToPx(18f).toFloat()
                setColor(COLOR_TOOLBAR_BG)
                setStroke(dpToPx(1f), 0x33FFFFFF)
            }
            elevation = dpToPx(10f).toFloat()
            val pad = dpToPx(12f)
            setPadding(pad, pad, pad, pad)
        }

        val input = EditText(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                0,
                dpToPx(170f),
                1f,
            )
            hint = "Paste suspicious text…"
            setHintTextColor(0x99FFFFFF.toInt())
            setTextColor(COLOR_TOOLBAR_TEXT)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 13f)
            gravity = Gravity.TOP or Gravity.START
            background = GradientDrawable().apply {
                cornerRadius = dpToPx(12f).toFloat()
                setColor(0x66000000)
                setStroke(dpToPx(1f), 0x22FFFFFF)
            }
            val pad = dpToPx(10f)
            setPadding(pad, pad, pad, pad)
            imeOptions = EditorInfo.IME_ACTION_DONE
            setOnEditorActionListener { _, actionId, _ ->
                if (actionId == EditorInfo.IME_ACTION_DONE) {
                    submitScanCheck()
                    true
                } else {
                    false
                }
            }
        }
        scanInput = input
        card.addView(input)

        // Right-side action column: Paste fills the field from the
        // clipboard, Scan analyzes, Close dismisses.
        val side = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.WRAP_CONTENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { marginStart = dpToPx(14f) }
            addView(buildPopupAction(R.drawable.ic_bubble_paste, "Paste", COLOR_NEUTRAL) {
                pasteFromClipboard()
            })
            addView(buildPopupAction(R.drawable.ic_bubble_play, "Scan", COLOR_BRAND) {
                submitScanCheck()
            })
            addView(buildPopupAction(R.drawable.ic_bubble_close, "Close", COLOR_NEUTRAL) {
                dismissPopup()
            })
        }
        card.addView(side)
        return card
    }

    private fun pasteFromClipboard() {
        val cm = getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
            ?: return
        val clip = cm.primaryClip ?: return
        if (clip.itemCount == 0) return
        val item = clip.getItemAt(0)
        val rawText = item.text?.toString()
            ?: if (clip.description?.hasMimeType("text/*") == true) {
                runCatching { item.coerceToText(this)?.toString() }.getOrNull()
            } else {
                null
            }
            ?: return
        val text = rawText.take(MAX_SCAN_TEXT_CHARS)
        scanInput?.setText(text)
        scanInput?.setSelection(text.length)
    }

    // Badge + caption action used by both the scan-input card and the
    // result card. The badge is deliberately NOT clickable so touches
    // always reach the wrapping item's listener.
    @SuppressLint("ClickableViewAccessibility")
    private fun buildPopupAction(
        iconRes: Int,
        label: String,
        color: Int,
        onClick: () -> Unit,
    ): LinearLayout {
        val item = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            val badge = FrameLayout(this@GuardiaBubbleService).apply {
                layoutParams = LinearLayout.LayoutParams(
                    dpToPx(38f),
                    dpToPx(38f),
                ).apply { topMargin = dpToPx(8f) }
                background = GradientDrawable().apply {
                    shape = GradientDrawable.OVAL
                    setColor(color)
                }
                val icon = ImageView(this@GuardiaBubbleService).apply {
                    setImageResource(iconRes)
                    scaleType = ImageView.ScaleType.FIT_CENTER
                    val pad = dpToPx(9f)
                    setPadding(pad, pad, pad, pad)
                }
                addView(icon)
            }
            addView(badge)
            addView(TextView(this@GuardiaBubbleService).apply {
                text = label
                setTextColor(COLOR_TOOLBAR_TEXT)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 10.5f)
                typeface = android.graphics.Typeface.DEFAULT_BOLD
                setPadding(0, dpToPx(3f), 0, 0)
                setShadowLayer(3f, 0f, 1f, 0x99000000.toInt())
            })
        }
        item.setOnTouchListener { v, event ->
            when (event.actionMasked) {
                MotionEvent.ACTION_DOWN -> v.alpha = 0.6f
                MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> v.alpha = 1f
            }
            false
        }
        item.setOnClickListener { onClick() }
        return item
    }

    // Swaps the card shown in the popup window (input card <-> result
    // card) and updates window focusability + position.
    private fun showPopupCard(card: View, focusable: Boolean) {
        val wm = windowManager ?: return
        val current = popupView
        if (current != null && current !== card && current.parent != null) {
            current.animate().cancel()
            runCatching { wm.removeViewImmediate(current) }
        }
        popupView = card
        positionPopup(focusable)
    }

    private fun expandScanPopup() {
        collapseToolbar(immediate = true)
        popupOpen = true
        val card = scanInputCard ?: buildScanPopup().also { scanInputCard = it }
        card.animate().cancel()
        card.alpha = 0f
        card.scaleX = 0.92f
        card.scaleY = 0.92f
        showPopupCard(card, focusable = true)
        card.animate()
            .alpha(1f)
            .scaleX(1f)
            .scaleY(1f)
            .setDuration(160)
            .setInterpolator(android.view.animation.DecelerateInterpolator())
            .start()
        // Focus the field and raise the keyboard once laid out.
        scanInput?.post {
            if (destroyed || !popupOpen) return@post
            scanInput?.requestFocus()
            val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
            imm?.showSoftInput(scanInput, InputMethodManager.SHOW_IMPLICIT)
        }
    }

    private fun positionPopup(focusable: Boolean) {
        val popup = popupView ?: return
        val wm = windowManager ?: return
        val bounds = resolveScreenBounds()
        val margin = dpToPx(EDGE_MARGIN_DP)
        val popupW = responsivePopupWidthPx()

        val wSpec = View.MeasureSpec.makeMeasureSpec(popupW, View.MeasureSpec.EXACTLY)
        val hSpec = View.MeasureSpec.makeMeasureSpec(0, View.MeasureSpec.UNSPECIFIED)
        popup.measure(wSpec, hSpec)
        val ph = popup.measuredHeight.coerceAtLeast(dpToPx(160f))

        // Center the popup on screen (shortcut-display style) rather than
        // anchoring it to the bubble.
        val px = (bounds.left + (bounds.width - popupW) / 2).coerceIn(
            bounds.left + margin,
            (bounds.right - popupW - margin).coerceAtLeast(bounds.left + margin),
        )
        val py = (bounds.top + (bounds.height - ph) / 2).coerceIn(
            bounds.top + margin,
            (bounds.bottom - ph - margin).coerceAtLeast(bounds.top + margin),
        )

        val baseFlags = WindowManager.LayoutParams.FLAG_NOT_TOUCH_MODAL or
            WindowManager.LayoutParams.FLAG_WATCH_OUTSIDE_TOUCH or
            WindowManager.LayoutParams.FLAG_LAYOUT_IN_SCREEN
        val flags = if (focusable) {
            baseFlags
        } else {
            baseFlags or WindowManager.LayoutParams.FLAG_NOT_FOCUSABLE
        }

        val lp = popupParams ?: WindowManager.LayoutParams(
            popupW,
            WindowManager.LayoutParams.WRAP_CONTENT,
            overlayWindowType(),
            flags,
            PixelFormat.TRANSLUCENT,
        ).apply {
            gravity = Gravity.TOP or Gravity.START
            softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_NOTHING
        }
        lp.width = popupW
        lp.flags = flags
        lp.softInputMode = WindowManager.LayoutParams.SOFT_INPUT_ADJUST_NOTHING
        lp.x = px
        lp.y = py
        popupParams = lp
        if (popup.parent == null) {
            runCatching { wm.addView(popup, lp) }
        } else {
            runCatching { wm.updateViewLayout(popup, lp) }
        }
    }

    private fun dismissPopup() {
        activeScanToken++
        popupOpen = false
        hideSoftKeyboard()
        val popup = popupView
        if (popup != null) {
            popup.animate().cancel()
            if (popup.parent != null) {
                windowManager?.let { wm -> runCatching { wm.removeViewImmediate(popup) } }
            }
        }
        popupView = null
        popupParams = null
    }

    // Asks the still-running Flutter engine (Dart ScamAnalyzer — the single
    // source of truth) to analyze the pasted text and replies with a compact
    // verdict the overlay renders in its own result card. Falls back to
    // opening the app's share-intake when the engine is dead or slow.
    private fun requestBubbleScanAnalysis(rawText: String) {
        val text = rawText.take(MAX_SCAN_TEXT_CHARS)
        val token = ++activeScanToken
        val messenger = MainActivity.bridgeBinaryMessenger
        if (messenger == null) {
            fallbackOpenAppForScan(text)
            return
        }
        var answered = false
        val timeoutRunnable = Runnable {
            if (answered || destroyed || !popupOpen || token != activeScanToken) {
                return@Runnable
            }
            answered = true
            fallbackOpenAppForScan(text)
        }
        val triggerFallback = {
            if (!answered && !destroyed && popupOpen && token == activeScanToken) {
                answered = true
                mainHandler.removeCallbacks(timeoutRunnable)
                fallbackOpenAppForScan(text)
            }
        }
        try {
            MethodChannel(messenger, BRIDGE_CHANNEL).invokeMethod(
                BUBBLE_SCAN_METHOD,
                text,
                object : MethodChannel.Result {
                    override fun success(result: Any?) {
                        mainHandler.post {
                            if (answered || destroyed || !popupOpen || token != activeScanToken) {
                                return@post
                            }
                            mainHandler.removeCallbacks(timeoutRunnable)
                            val map = result as? Map<*, *>
                            if (map == null || map.containsKey("error")) {
                                answered = true
                                fallbackOpenAppForScan(text)
                                return@post
                            }
                            answered = true
                            hideSoftKeyboard()
                            showScanResultCard(map, text)
                        }
                    }

                    override fun error(
                        errorCode: String,
                        errorMessage: String?,
                        errorDetails: Any?,
                    ) {
                        mainHandler.post { triggerFallback() }
                    }

                    override fun notImplemented() {
                        mainHandler.post { triggerFallback() }
                    }
                },
            )
        } catch (e: Exception) {
            Log.w(TAG, "Bubble scan invokeMethod failed; falling back to app", e)
            triggerFallback()
            return
        }
        mainHandler.postDelayed(timeoutRunnable, SCAN_REQUEST_TIMEOUT_MS)
    }

    // Fallback when the Dart engine can't answer: route the text through
    // Guardia's own ACTION_SEND text/plain intake, which analyzes it and
    // opens the full result screen inside the app.
    private fun fallbackOpenAppForScan(rawText: String) {
        val text = rawText.take(MAX_SCAN_TEXT_CHARS)
        dismissPopup()
        val send = Intent(Intent.ACTION_SEND).apply {
            type = "text/plain"
            putExtra(Intent.EXTRA_TEXT, text)
            setClass(this@GuardiaBubbleService, MainActivity::class.java)
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
        }
        runCatching { startActivity(send) }
    }

    // Compact verdict card rendered inside the overlay: big score, risk
    // level color, top triggered-flag titles, and "Full details" which
    // opens the app to the complete ResultScreen. Uses FLAG_NOT_FOCUSABLE
    // because it is read-only (no text input).
    @SuppressLint("ClickableViewAccessibility")
    private fun showScanResultCard(data: Map<*, *>, originalText: String) {
        val score = (data["score"] as? Number)?.toInt() ?: 0
        val risk = data["risk"] as? String ?: "low"
        val flags = (data["flags"] as? List<*>)
            ?.mapNotNull { it as? String }
            ?.take(3)
            ?: emptyList()

        val (riskColor, riskLabel) = when (risk) {
            "high" -> COLOR_ALERT to "High risk"
            "medium" -> COLOR_CAUTION to "Suspicious"
            else -> COLOR_LOW_RISK to "Likely safe"
        }

        val card = PopupRootLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            background = GradientDrawable().apply {
                cornerRadius = dpToPx(18f).toFloat()
                setColor(COLOR_TOOLBAR_BG)
                setStroke(dpToPx(1f), 0x33FFFFFF)
            }
            elevation = dpToPx(10f).toFloat()
            val pad = dpToPx(14f)
            setPadding(pad, pad, pad, pad)
        }

        // Risk pill: tinted rounded chip with the verdict label.
        card.addView(TextView(this).apply {
            text = riskLabel.uppercase()
            setTextColor(riskColor)
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11f)
            typeface = android.graphics.Typeface.DEFAULT_BOLD
            letterSpacing = 0.08f
            background = GradientDrawable().apply {
                cornerRadius = dpToPx(10f).toFloat()
                // Risk-color RGB at ~18% alpha for the chip tint.
                setColor((riskColor and 0x00FFFFFF) or 0x2E000000)
            }
            val padH = dpToPx(10f)
            val padV = dpToPx(4f)
            setPadding(padH, padV, padH, padV)
        })

        // Score line: big number + muted denominator, centered.
        card.addView(LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            gravity = Gravity.BOTTOM
            addView(TextView(this@GuardiaBubbleService).apply {
                text = score.toString()
                setTextColor(COLOR_TOOLBAR_TEXT)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 26f)
                typeface = android.graphics.Typeface.DEFAULT_BOLD
            })
            addView(TextView(this@GuardiaBubbleService).apply {
                text = "/100"
                setTextColor(0x80FFFFFF.toInt())
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 12f)
                setPadding(dpToPx(3f), 0, 0, dpToPx(3f))
            })
        })

        // One-line plain-language detail under the score.
        val detailText = when (risk) {
            "high" -> "Scam patterns detected — do not respond or tap links."
            "medium" -> "Suspicious signs found — verify before sharing info."
            else -> "No obvious scam patterns detected."
        }
        card.addView(TextView(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dpToPx(5f) }
            text = detailText
            setTextColor(0xB3FFFFFF.toInt())
            setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
            gravity = Gravity.CENTER
            maxLines = 2
            setShadowLayer(3f, 0f, 1f, 0x99000000.toInt())
        })

        // Flag details: small dot + single-line text rows, left-aligned.
        for (flag in flags.take(2)) {
            card.addView(LinearLayout(this).apply {
                orientation = LinearLayout.HORIZONTAL
                gravity = Gravity.CENTER_VERTICAL
                layoutParams = LinearLayout.LayoutParams(
                    LinearLayout.LayoutParams.MATCH_PARENT,
                    LinearLayout.LayoutParams.WRAP_CONTENT,
                ).apply { topMargin = dpToPx(5f) }
                addView(View(this@GuardiaBubbleService).apply {
                    layoutParams = LinearLayout.LayoutParams(
                        dpToPx(5f),
                        dpToPx(5f),
                    )
                    background = GradientDrawable().apply {
                        shape = GradientDrawable.OVAL
                        setColor(riskColor)
                    }
                })
                addView(TextView(this@GuardiaBubbleService).apply {
                    layoutParams = LinearLayout.LayoutParams(
                        0,
                        LinearLayout.LayoutParams.WRAP_CONTENT,
                        1f,
                    )
                    text = flag
                    setTextColor(0xD9FFFFFF.toInt())
                    setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
                    maxLines = 1
                    ellipsize = android.text.TextUtils.TruncateAt.END
                    setPadding(dpToPx(7f), 0, 0, 0)
                })
            })
        }

        // Hairline divider above the actions.
        card.addView(View(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                dpToPx(1f),
            ).apply { topMargin = dpToPx(10f); bottomMargin = dpToPx(2f) }
            setBackgroundColor(0x22FFFFFF)
        })

        fun textAction(label: String, color: Int, onClick: () -> Unit): TextView {
            return TextView(this).apply {
                text = label
                setTextColor(color)
                setTextSize(TypedValue.COMPLEX_UNIT_SP, 11.5f)
                typeface = android.graphics.Typeface.DEFAULT_BOLD
                setShadowLayer(3f, 0f, 1f, 0x99000000.toInt())
                setPadding(dpToPx(8f), dpToPx(6f), dpToPx(8f), dpToPx(6f))
                isClickable = true
                setOnTouchListener { v, event ->
                    when (event.actionMasked) {
                        MotionEvent.ACTION_DOWN -> v.alpha = 0.6f
                        MotionEvent.ACTION_UP, MotionEvent.ACTION_CANCEL -> v.alpha = 1f
                    }
                    false
                }
                setOnClickListener { onClick() }
            }
        }

        val actions = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            // Footer links pinned to the card edges.
            gravity = Gravity.CENTER_VERTICAL
            layoutParams = LinearLayout.LayoutParams(
                LinearLayout.LayoutParams.MATCH_PARENT,
                LinearLayout.LayoutParams.WRAP_CONTENT,
            ).apply { topMargin = dpToPx(4f) }
        }
        actions.addView(textAction("Scan another", 0x99FFFFFF.toInt()) {
            // Back to the paste field for another scan.
            val inputCard = scanInputCard
                ?: buildScanPopup().also { scanInputCard = it }
            inputCard.animate().cancel()
            inputCard.alpha = 1f
            inputCard.scaleX = 1f
            inputCard.scaleY = 1f
            scanInput?.setText("")
            showPopupCard(inputCard, focusable = true)
            scanInput?.post {
                if (destroyed || !popupOpen) return@post
                scanInput?.requestFocus()
                val imm = getSystemService(Context.INPUT_METHOD_SERVICE)
                    as? InputMethodManager
                imm?.showSoftInput(scanInput, InputMethodManager.SHOW_IMPLICIT)
            }
        })
        // Push the detail/close actions to the far edge.
        actions.addView(View(this).apply {
            layoutParams = LinearLayout.LayoutParams(0, 1, 1f)
        })
        actions.addView(textAction("Full details", COLOR_BRAND) {
            dismissPopup()
            fallbackOpenAppForScan(originalText)
        })
        val closeBtn = textAction("Close", 0x99FFFFFF.toInt()) {
            dismissPopup()
        }
        actions.addView(closeBtn)
        (closeBtn.layoutParams as? LinearLayout.LayoutParams)?.marginStart =
            dpToPx(12f)
        card.addView(actions)
        showPopupCard(card, focusable = false)
        popupOpen = true
    }

    // Sends the pasted text through Guardia's live ScamAnalyzer (or ACTION_SEND
    // fallback when the Dart engine isn't alive).
    private fun submitScanCheck() {
        val text = scanInput?.text?.toString()?.trim().orEmpty().take(MAX_SCAN_TEXT_CHARS)
        if (text.isEmpty()) {
            scanInput?.requestFocus()
            return
        }
        scanInput?.setText("")
        requestBubbleScanAnalysis(text)
    }

    private fun hideSoftKeyboard() {
        val token = scanInput?.windowToken
            ?: popupView?.windowToken
            ?: toolbarView?.windowToken
            ?: return
        val imm = getSystemService(Context.INPUT_METHOD_SERVICE) as? InputMethodManager
        imm?.hideSoftInputFromWindow(token, 0)
        scanInput?.clearFocus()
    }

    private fun collapseToolbar(immediate: Boolean = false) {
        expanded = false
        dismissPopup()
        hideSoftKeyboard()
        val toolbar = toolbarView
        val wm = windowManager
        // Collapse animation: card shrinks back into the bubble, then the
        // window is removed. Immediate mode removes synchronously on teardown
        // or configuration changes to prevent WindowLeaked.
        if (toolbar != null) {
            toolbar.animate().cancel()
            if (immediate) {
                if (toolbar.parent != null && wm != null) {
                    runCatching { wm.removeViewImmediate(toolbar) }
                }
                toolbar.alpha = 1f
                toolbar.scaleX = 1f
                toolbar.scaleY = 1f
                toolbar.translationY = 0f
            } else if (toolbar.parent != null) {
                toolbar.animate()
                    .alpha(0f)
                    .scaleX(0.75f)
                    .scaleY(0.75f)
                    .translationY(dpToPx(8f).toFloat())
                    .setDuration(130)
                    .setInterpolator(android.view.animation.AccelerateInterpolator())
                    .withEndAction {
                        if (!expanded && !destroyed && toolbar.parent != null) {
                            windowManager?.let { mgr ->
                                runCatching { mgr.removeViewImmediate(toolbar) }
                            }
                        }
                        toolbar.alpha = 1f
                        toolbar.scaleX = 1f
                        toolbar.scaleY = 1f
                        toolbar.translationY = 0f
                    }
                    .start()
            }
        }
        toolbarParams = null
    }

    // ── Verdict tint (neutral / low-risk green / caution amber / alert red) ──

    private fun refreshVerdictTint() {
        val dot = bubbleDot ?: return
        val running = CallGuardService.isRunning()
        val update = if (running) CallGuardService.latestUpdate() else null
        val verdict = update?.get("verdict") as? String ?: "idle"
        val (circleColor, dotColor) = when {
            !running -> COLOR_BRAND to COLOR_NEUTRAL
            verdict == "natural" || verdict == "no_face" ->
                COLOR_LOW_RISK to COLOR_LOW_RISK
            verdict == "caution" -> COLOR_CAUTION to COLOR_CAUTION
            verdict == "deepfake_alert" -> COLOR_ALERT to COLOR_ALERT
            else -> COLOR_BRAND to COLOR_NEUTRAL
        }
        bubbleCircle?.setColor(circleColor)
        (dot.background as? GradientDrawable)?.setColor(dotColor)
    }

    // While Call Guard is scanning, the bubble swaps its launcher icon for
    // the live synthetic-% readout.
    private fun refreshScanHud() {
        val running = CallGuardService.isRunning()
        val update = if (running) CallGuardService.latestUpdate() else null
        val verdict = update?.get("verdict") as? String ?: "idle"
        val pct = ((update?.get("syntheticPercent") as? Number)?.toInt() ?: 0)
            .coerceIn(0, 100)
        // Sticky for the service lifetime: once any detection/alert fired,
        // the menu offers "Show alert result" even after the scan stops.
        if (update?.get("isDetectionEvent") == true ||
            update?.get("hasPersistedDetections") == true ||
            verdict == "deepfake_alert"
        ) {
            sessionHadDetection = true
        }
        bubblePct?.apply {
            if (running) {
                text = "$pct%"
                visibility = View.VISIBLE
            } else {
                visibility = View.GONE
            }
        }
        bubbleIcon?.visibility =
            if (running) View.INVISIBLE else View.VISIBLE
        if (BuildConfig.DEBUG) {
            Log.d(TAG, "scanHud running=$running pct=$pct verdict=$verdict")
        }
    }

    private fun stopDetection() {
        collapseToolbar()
        CallGuardService.stop(this)
    }

    // ── Actions ───────────────────────────────────────────────────────────────

    /// Bubble "Start detection": starts Call Guard WITHOUT opening the
    /// Guardia UI. MediaProjection consent is shown by the system over the
    /// user's current app via the transparent consent trampoline Activity.
    /// Only when the free daily quota is exhausted do we deep-link into the
    /// app so Dart can route to the paywall.
    private fun startDetection() {
        if (CallGuardService.isRunning()) return
        if (!canStartDeepfakeScan(this)) {
            launchAppAction(ACTION_START_DETECTION)
            return
        }
        try {
            startActivity(
                Intent(this, GuardiaProjectionConsentActivity::class.java)
                    .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
            )
        } catch (_: Exception) {
            launchAppAction(ACTION_START_DETECTION)
        }
    }

    private fun launchAppAction(action: String) {
        try {
            val intent = Intent(this, MainActivity::class.java).apply {
                addFlags(
                    Intent.FLAG_ACTIVITY_NEW_TASK or
                        Intent.FLAG_ACTIVITY_SINGLE_TOP or
                        Intent.FLAG_ACTIVITY_CLEAR_TOP,
                )
                putExtra(EXTRA_BUBBLE_ACTION, action)
            }
            startActivity(intent)
        } catch (_: Exception) {
            // Overlay launch failed (rare); bubble stays usable.
        }
    }

    // ── Foreground notification ───────────────────────────────────────────────

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Guardia Floating Bubble",
            NotificationManager.IMPORTANCE_LOW,
        ).apply {
            description =
                "Persistent controls for the Guardia Deepfake floating bubble."
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun tryStartAsForeground(): Boolean {
        return try {
            startAsForeground()
            true
        } catch (e: Exception) {
            // Covers ForegroundServiceStartNotAllowedException (API 31+) & SecurityException
            Log.w(TAG, "Unable to promote GuardiaBubbleService to foreground", e)
            prefs(this).edit()
                .putBoolean(KEY_ENABLED, false)
                .putBoolean(KEY_HIDDEN, false)
                .apply()
            isServiceRunning = false
            stopSelf()
            false
        }
    }

    private fun startAsForeground() {
        val notification = buildNotification()
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE,
            )
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun updateNotification() {
        try {
            val manager = getSystemService(NotificationManager::class.java) ?: return
            manager.notify(NOTIFICATION_ID, buildNotification())
        } catch (_: SecurityException) {
            // POST_NOTIFICATIONS denied; the bubble keeps working.
        }
    }

    private fun buildNotification(): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP,
            )
        }
        val openPendingIntent = PendingIntent.getActivity(
            this,
            0,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val hidden = isHidden(this)
        val toggleIntent = Intent(this, GuardiaBubbleService::class.java)
            .setAction(ACTION_SET_HIDDEN)
            .putExtra(EXTRA_HIDDEN, !hidden)
        val togglePendingIntent = PendingIntent.getService(
            this,
            1,
            toggleIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val stopIntent = Intent(this, GuardiaBubbleService::class.java)
            .setAction(ACTION_STOP)
        val stopPendingIntent = PendingIntent.getService(
            this,
            2,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE,
        )

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_splash_mark)
            .setContentTitle("Guardia Floating Bubble")
            .setContentText(
                if (hidden) {
                    "Bubble hidden · Restore it here or in Settings"
                } else {
                    "Drag to move · Tap for quick actions · On-device only"
                },
            )
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setContentIntent(openPendingIntent)
            .addAction(
                android.R.drawable.ic_menu_view,
                if (hidden) "Show bubble" else "Hide bubble",
                togglePendingIntent,
            )
            .addAction(
                android.R.drawable.ic_menu_close_clear_cancel,
                "Stop",
                stopPendingIntent,
            )
        return builder.build()
    }

    private fun shutdown() {
        prefs(this).edit()
            .putBoolean(KEY_ENABLED, false)
            .putBoolean(KEY_HIDDEN, false)
            .apply()
        removeBubbleViews()
        isServiceRunning = false
        runCatching { stopForeground(STOP_FOREGROUND_REMOVE) }
        stopSelf()
    }

    private fun dpToPx(dp: Float): Int =
        TypedValue.applyDimension(
            TypedValue.COMPLEX_UNIT_DIP,
            dp,
            resources.displayMetrics,
        ).toInt()
}
