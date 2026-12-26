package ph.pixel6.hinto_muna

import android.animation.ValueAnimator
import android.content.Context
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.view.View
import android.view.animation.PathInterpolator
import kotlin.math.min

/**
 * Full-screen, 100% touch-transparent overlay view that draws a smooth realtime
 * moving bounding-box square around the caller's face during Video Call Guard.
 *
 * Strictly hides itself for ~2 VSyncs before each MediaProjection frame grab
 * (coordinated by [CallGuardService]) so ML Kit, ScrollShield TFLite, and saved
 * snapshots always inspect a 100% clean frame with zero baked-in brackets.
 */
class FaceTrackerOverlayView(context: Context) : View(context) {
    companion object {
        private const val COLOR_DEEPFAKE = 0xFFEF4444.toInt()
        private const val COLOR_CAUTION = 0xFFF59E0B.toInt()
        private const val COLOR_NATURAL = 0xFF22C55E.toInt()
        private const val COLOR_HALO = 0xB3000000.toInt()
        private const val COLOR_BADGE_BG = 0xD90E1311.toInt()
        private const val MOVE_ANIM_MS = 210L
        private const val FADE_OUT_MS = 180L
    }

    private val density = resources.displayMetrics.density
    private val moveInterpolator = PathInterpolator(0.2f, 0.8f, 0.2f, 1.0f)

    private val currentNormRect = RectF()
    private val startNormRect = RectF()
    private val targetNormRect = RectF()
    private val drawRect = RectF()
    private val badgeRect = RectF()
    private val bracketPath = Path()

    private var moveAnimator: ValueAnimator? = null
    private var fadeAnimator: ValueAnimator? = null

    private var hasActiveRect = false
    private var boxAlpha = 0f
    private var missedFaceFrames = 0
    private var accentColor = COLOR_NATURAL
    private var badgeText = ""
    private var sourceImageWidth = 0
    private var sourceImageHeight = 0

    @Volatile
    var hasVisibleBox: Boolean = false
        private set

    private val hairlinePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = dp(1.5f)
    }

    private val haloPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = dp(5.2f)
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
        color = COLOR_HALO
    }

    private val bracketPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = dp(3.0f)
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }

    private val badgeFillPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.FILL
        color = COLOR_BADGE_BG
    }

    private val badgeStrokePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.STROKE
        strokeWidth = dp(1.1f)
    }

    private val badgeDotPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        style = Paint.Style.FILL
    }

    private val badgeTextPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
        color = Color.WHITE
        textSize = dp(11.5f)
        typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
        letterSpacing = 0.03f
    }

    init {
        isClickable = false
        isFocusable = false
        setWillNotDraw(false)
    }

    fun updateTarget(
        faceDetected: Boolean,
        left: Float,
        top: Float,
        right: Float,
        bottom: Float,
        verdict: String,
        imageWidth: Int,
        imageHeight: Int
    ) {
        val validBox = faceDetected &&
            right > left + 0.02f &&
            bottom > top + 0.02f &&
            left >= 0f && top >= 0f && right <= 1f && bottom <= 1f

        if (!validBox || verdict == "no_face" || verdict == "idle") {
            missedFaceFrames++
            if (missedFaceFrames >= 2) {
                fadeOutBox()
            }
            return
        }

        // Guard against portrait <-> landscape orientation mismatch
        if (width > 0 && height > 0 && imageWidth > 0 && imageHeight > 0) {
            val viewLandscape = width > height
            val imageLandscape = imageWidth > imageHeight
            if (viewLandscape != imageLandscape) {
                clearBoxImmediate()
                return
            }
        }

        missedFaceFrames = 0
        sourceImageWidth = imageWidth
        sourceImageHeight = imageHeight
        accentColor = when (verdict) {
            "deepfake_alert" -> COLOR_DEEPFAKE
            "caution" -> COLOR_CAUTION
            else -> COLOR_NATURAL
        }
        // Percentage lives only on the floating HUD pill — the face badge
        // stays a clean verdict word so two % values never show at once.
        badgeText = when (verdict) {
            "deepfake_alert" -> "DEEPFAKE"
            "caution" -> "CHECK"
            else -> "NATURAL"
        }

        fadeAnimator?.cancel()
        fadeAnimator = null

        val clampedL = left.coerceIn(0.01f, 0.95f)
        val clampedT = top.coerceIn(0.01f, 0.95f)
        val clampedR = right.coerceIn(clampedL + 0.04f, 0.99f)
        val clampedB = bottom.coerceIn(clampedT + 0.04f, 0.99f)

        if (!hasActiveRect || boxAlpha < 0.05f) {
            currentNormRect.set(clampedL, clampedT, clampedR, clampedB)
            targetNormRect.set(currentNormRect)
            hasActiveRect = true
            boxAlpha = 1f
            hasVisibleBox = true
            invalidate()
            return
        }

        startNormRect.set(currentNormRect)
        targetNormRect.set(clampedL, clampedT, clampedR, clampedB)
        boxAlpha = 1f
        hasVisibleBox = true

        moveAnimator?.cancel()
        moveAnimator = ValueAnimator.ofFloat(0f, 1f).apply {
            duration = MOVE_ANIM_MS
            interpolator = moveInterpolator
            addUpdateListener { anim ->
                val t = anim.animatedValue as Float
                currentNormRect.set(
                    lerp(startNormRect.left, targetNormRect.left, t),
                    lerp(startNormRect.top, targetNormRect.top, t),
                    lerp(startNormRect.right, targetNormRect.right, t),
                    lerp(startNormRect.bottom, targetNormRect.bottom, t)
                )
                invalidate()
            }
            start()
        }
    }

    fun clearBoxImmediate() {
        moveAnimator?.cancel()
        moveAnimator = null
        fadeAnimator?.cancel()
        fadeAnimator = null
        hasActiveRect = false
        boxAlpha = 0f
        missedFaceFrames = 0
        hasVisibleBox = false
        invalidate()
    }

    private fun fadeOutBox() {
        if (!hasActiveRect || boxAlpha <= 0f) {
            hasVisibleBox = false
            return
        }
        if (fadeAnimator?.isRunning == true) return
        val startAlpha = boxAlpha
        fadeAnimator = ValueAnimator.ofFloat(startAlpha, 0f).apply {
            duration = FADE_OUT_MS
            addUpdateListener { anim ->
                boxAlpha = anim.animatedValue as Float
                if (boxAlpha <= 0.01f) {
                    hasActiveRect = false
                    hasVisibleBox = false
                }
                invalidate()
            }
            start()
        }
    }

    override fun onDraw(canvas: Canvas) {
        super.onDraw(canvas)
        if (!hasActiveRect || boxAlpha <= 0.01f || width <= 0 || height <= 0) return

        // Orientation guard at draw time
        if (sourceImageWidth > 0 && sourceImageHeight > 0) {
            if ((width > height) != (sourceImageWidth > sourceImageHeight)) return
        }

        val w = width.toFloat()
        val h = height.toFloat()
        drawRect.set(
            (currentNormRect.left * w).coerceIn(dp(6f), w - dp(36f)),
            (currentNormRect.top * h).coerceIn(dp(6f), h - dp(36f)),
            (currentNormRect.right * w).coerceIn(dp(36f), w - dp(6f)),
            (currentNormRect.bottom * h).coerceIn(dp(36f), h - dp(6f))
        )
        if (drawRect.width() < dp(24f) || drawRect.height() < dp(24f)) return

        val alphaInt = (boxAlpha * 255f).toInt().coerceIn(0, 255)
        val cornerRadius = dp(12f)
        val armLen = (min(drawRect.width(), drawRect.height()) * 0.24f)
            .coerceIn(dp(14f), dp(34f))

        // 1. Subtle translucent rounded square perimeter
        hairlinePaint.color = accentColor
        hairlinePaint.alpha = (alphaInt * 0.34f).toInt()
        canvas.drawRoundRect(drawRect, cornerRadius, cornerRadius, hairlinePaint)

        // 2. High-contrast corner L-brackets (dark halo + verdict accent)
        bracketPath.reset()
        val l = drawRect.left
        val t = drawRect.top
        val r = drawRect.right
        val b = drawRect.bottom

        bracketPath.moveTo(l, t + armLen)
        bracketPath.lineTo(l, t)
        bracketPath.lineTo(l + armLen, t)

        bracketPath.moveTo(r - armLen, t)
        bracketPath.lineTo(r, t)
        bracketPath.lineTo(r, t + armLen)

        bracketPath.moveTo(r, b - armLen)
        bracketPath.lineTo(r, b)
        bracketPath.lineTo(r - armLen, b)

        bracketPath.moveTo(l + armLen, b)
        bracketPath.lineTo(l, b)
        bracketPath.lineTo(l, b - armLen)

        haloPaint.alpha = (alphaInt * 0.70f).toInt()
        canvas.drawPath(bracketPath, haloPaint)

        bracketPaint.color = accentColor
        bracketPaint.alpha = alphaInt
        canvas.drawPath(bracketPath, bracketPaint)

        // 3. Compact frosted telemetry chip anchored cleanly above or below the square
        if (badgeText.isNotEmpty()) {
            val textW = badgeTextPaint.measureText(badgeText)
            val padH = dp(9f)
            val dotDia = dp(6.5f)
            val dotGap = dp(6f)
            val pillW = padH * 2f + dotDia + dotGap + textW
            val pillH = dp(24f)
            val gap = dp(7f)

            val pillLeft = drawRect.left.coerceIn(dp(8f), (w - pillW - dp(8f)).coerceAtLeast(dp(8f)))
            val fitsAbove = (drawRect.top - gap - pillH) >= dp(28f)
            val pillTop = if (fitsAbove) {
                drawRect.top - gap - pillH
            } else {
                (drawRect.bottom + gap).coerceAtMost(h - pillH - dp(12f))
            }

            badgeRect.set(pillLeft, pillTop, pillLeft + pillW, pillTop + pillH)
            val pillRadius = pillH * 0.5f

            badgeFillPaint.alpha = (alphaInt * 0.85f).toInt()
            canvas.drawRoundRect(badgeRect, pillRadius, pillRadius, badgeFillPaint)

            badgeStrokePaint.color = accentColor
            badgeStrokePaint.alpha = (alphaInt * 0.78f).toInt()
            canvas.drawRoundRect(badgeRect, pillRadius, pillRadius, badgeStrokePaint)

            badgeDotPaint.color = accentColor
            badgeDotPaint.alpha = alphaInt
            val dotCx = badgeRect.left + padH + dotDia * 0.5f
            val dotCy = badgeRect.centerY()
            canvas.drawCircle(dotCx, dotCy, dotDia * 0.5f, badgeDotPaint)

            badgeTextPaint.alpha = alphaInt
            val fm = badgeTextPaint.fontMetrics
            val textBaseline = badgeRect.centerY() - (fm.ascent + fm.descent) * 0.5f
            canvas.drawText(badgeText, dotCx + dotDia * 0.5f + dotGap, textBaseline, badgeTextPaint)
        }
    }

    override fun onDetachedFromWindow() {
        moveAnimator?.cancel()
        moveAnimator = null
        fadeAnimator?.cancel()
        fadeAnimator = null
        hasVisibleBox = false
        super.onDetachedFromWindow()
    }

    private fun lerp(a: Float, b: Float, t: Float): Float = a + (b - a) * t

    private fun dp(value: Float): Float = value * density
}
