package ph.pixel6.hinto_muna

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Rect
import android.os.SystemClock
import android.util.Log
import com.google.android.gms.tasks.Tasks
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetector
import com.google.mlkit.vision.face.FaceDetectorOptions
import org.tensorflow.lite.Interpreter
import java.io.Closeable
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.nio.ByteOrder
import java.nio.MappedByteBuffer
import java.nio.channels.FileChannel
import java.util.concurrent.TimeUnit
import kotlin.math.abs
import kotlin.math.roundToInt

/**
 * On-device ScrollShield Stage-1 FP16 deepfake & synthetic video detector.
 *
 * Model contract (`assets/models/scrollshield_stage1_detector_fp16.tflite`):
 * - Input `clip_frames`: `[1, 4, 192, 192, 3]` float32 RGB normalized `[0.0f .. 1.0f]`
 * - Output `Identity`: `[1, 4]` float32 softmax probabilities:
 *   `[0] Real`, `[1] AI_Generated_Video`, `[2] Face_Deepfake`, `[3] NonVideo_UI_Scroll`
 *
 * Runs 100% locally via TFLite XNNPACK + bundled ML Kit Face Detection (zero network).
 */
class DeepfakeDetector(context: Context) : Closeable {
    companion object {
        private const val TAG = "DeepfakeDetector"
        const val MODEL_ASSET_PATH = "models/scrollshield_stage1_detector_fp16.tflite"

        private const val CLIP_LEN = 4
        private const val IMG_SIZE = 192
        private const val CHANNELS = 3
        private const val FRAME_FLOATS = IMG_SIZE * IMG_SIZE * CHANNELS
        private const val CLIP_FLOATS = CLIP_LEN * FRAME_FLOATS
        private const val NUM_CLASSES = 4

        private const val TOP_CHROME_FRACTION = 0.10f
        private const val BOTTOM_CHROME_FRACTION = 0.12f
        private const val FACE_CROP_SCALE = 1.55f

        private const val EMA_ALPHA = 0.62f
        private const val SCENE_CUT_MAD_THRESHOLD = 0.28f
        private const val SCENE_CUT_STRIDE = 97 * CHANNELS

        private const val UI_SCROLL_SKIP_THRESHOLD = 0.62f
        private const val SINGLE_IMAGE_UI_SCROLL_SKIP_THRESHOLD = 0.85f
        private const val DEEPFAKE_ALERT_THRESHOLD = 0.58f
        private const val CAUTION_THRESHOLD = 0.36f
        private const val FACE_DETECT_TIMEOUT_MS = 2500L

        fun isModelAssetAvailable(context: Context): Boolean {
            return try {
                context.assets.openFd(MODEL_ASSET_PATH).use { it.declaredLength > 0L }
            } catch (_: Exception) {
                try {
                    context.assets.open(MODEL_ASSET_PATH).use { true }
                } catch (_: Exception) {
                    false
                }
            }
        }
    }

    private data class NormalizedBox(
        val left: Double,
        val top: Double,
        val right: Double,
        val bottom: Double,
    ) {
        fun toMap(): Map<String, Double> = mapOf(
            "left" to left,
            "top" to top,
            "right" to right,
            "bottom" to bottom
        )
    }

    private data class FrameExtraction(
        val faceDetected: Boolean,
        val faceBox: NormalizedBox?,
        val cropBox: NormalizedBox,
        val imageWidth: Int,
        val imageHeight: Int,
    )

    private val lock = Any()
    @Volatile
    private var closed = false

    private val interpreter: Interpreter
    private val faceDetector: FaceDetector

    // Pre-allocated buffers to minimize GC pressure during real-time video calls
    private val pixelScratch = IntArray(IMG_SIZE * IMG_SIZE)
    private val frameScratch = FloatArray(FRAME_FLOATS)

    // Rolling temporal state (exclusively used by analyzeVideoFrame)
    private val clipFloats = FloatArray(CLIP_FLOATS)
    private val clipByteBuffer: ByteBuffer =
        ByteBuffer.allocateDirect(CLIP_FLOATS * 4).order(ByteOrder.nativeOrder())
    private val clipFloatView = clipByteBuffer.asFloatBuffer()
    private val emaProbs = floatArrayOf(1f, 0f, 0f, 0f)
    private var framesInBuffer = 0
    private var framesAnalyzed = 0

    // Separate scratch buffer for stateless single-image evaluation
    private val singleByteBuffer: ByteBuffer =
        ByteBuffer.allocateDirect(CLIP_FLOATS * 4).order(ByteOrder.nativeOrder())
    private val singleFloatView = singleByteBuffer.asFloatBuffer()

    init {
        val modelBuffer = loadModelBuffer(context.applicationContext)
        val options = Interpreter.Options().apply {
            setNumThreads(2)
            setUseXNNPACK(true)
        }
        interpreter = Interpreter(modelBuffer, options)

        val faceOptions = FaceDetectorOptions.Builder()
            .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
            .setLandmarkMode(FaceDetectorOptions.LANDMARK_MODE_NONE)
            .setClassificationMode(FaceDetectorOptions.CLASSIFICATION_MODE_NONE)
            .setMinFaceSize(0.08f)
            .build()
        faceDetector = try {
            FaceDetection.getClient(faceOptions)
        } catch (t: Throwable) {
            runCatching { interpreter.close() }
            throw t
        }
    }

    private fun loadModelBuffer(context: Context): MappedByteBuffer {
        context.assets.openFd(MODEL_ASSET_PATH).use { afd ->
            FileInputStream(afd.fileDescriptor).use { fis ->
                return fis.channel.map(
                    FileChannel.MapMode.READ_ONLY,
                    afd.startOffset,
                    afd.declaredLength
                )
            }
        }
    }

    /**
     * Resets rolling temporal ring buffer and EMA state (e.g. on scene cut or restart).
     */
    fun resetLiveState() {
        synchronized(lock) {
            framesInBuffer = 0
            emaProbs[0] = 1f
            emaProbs[1] = 0f
            emaProbs[2] = 0f
            emaProbs[3] = 0f
        }
    }

    /**
     * Evaluates a live screen-captured video call frame using the 4-frame rolling
     * temporal ring buffer, scene-cut reset, and EMA smoothing (`alpha = 0.62`).
     * Caller remains responsible for recycling [bitmap].
     */
    fun analyzeVideoFrame(
        bitmap: Bitmap,
        captureScope: String = "Full screen"
    ): Map<String, Any?> {
        synchronized(lock) {
            check(!closed) { "DeepfakeDetector has been closed." }
            val startMs = SystemClock.elapsedRealtime()

            val extraction = extractNormalizedFrame(
                source = bitmap,
                outFloats = frameScratch,
                stripChrome = true,
                retryFullFrameOnNoFace = false
            )

            // Detect scene cuts against the most recent frame in the rolling buffer
            var sceneCutDetected = false
            if (framesInBuffer > 0) {
                val prevOffset = (CLIP_LEN - 1) * FRAME_FLOATS
                var diffSum = 0.0
                var count = 0
                var i = 0
                while (i < FRAME_FLOATS) {
                    diffSum += abs(frameScratch[i] - clipFloats[prevOffset + i])
                    count++
                    i += SCENE_CUT_STRIDE
                }
                val mad = diffSum / maxOf(1, count)
                if (mad > SCENE_CUT_MAD_THRESHOLD) {
                    sceneCutDetected = true
                    framesInBuffer = 0
                    emaProbs[0] = 1f
                    emaProbs[1] = 0f
                    emaProbs[2] = 0f
                    emaProbs[3] = 0f
                }
            }

            // Refill all 4 slots on first frame / scene cut, else shift left and append
            if (framesInBuffer == 0) {
                for (t in 0 until CLIP_LEN) {
                    System.arraycopy(frameScratch, 0, clipFloats, t * FRAME_FLOATS, FRAME_FLOATS)
                }
                framesInBuffer = 1
            } else {
                System.arraycopy(
                    clipFloats,
                    FRAME_FLOATS,
                    clipFloats,
                    0,
                    (CLIP_LEN - 1) * FRAME_FLOATS
                )
                System.arraycopy(
                    frameScratch,
                    0,
                    clipFloats,
                    (CLIP_LEN - 1) * FRAME_FLOATS,
                    FRAME_FLOATS
                )
                framesInBuffer = minOf(CLIP_LEN, framesInBuffer + 1)
            }

            clipFloatView.clear()
            clipFloatView.put(clipFloats)
            clipByteBuffer.rewind()

            val raw = runInferenceLocked(clipByteBuffer)

            // Apply EMA smoothing (alpha = 0.62) matching ScrollShieldEngine.ts
            var sumEma = 0f
            for (c in 0 until NUM_CLASSES) {
                emaProbs[c] = EMA_ALPHA * raw[c] + (1f - EMA_ALPHA) * emaProbs[c]
                sumEma += emaProbs[c]
            }
            val probs = FloatArray(NUM_CLASSES)
            if (sumEma > 1e-6f) {
                for (c in 0 until NUM_CLASSES) {
                    probs[c] = (emaProbs[c] / sumEma).coerceIn(0f, 1f)
                }
            } else {
                probs[0] = 1f
            }

            framesAnalyzed++
            val latencyMs = (SystemClock.elapsedRealtime() - startMs).toInt().coerceAtLeast(0)

            return buildResultMap(
                isRunning = true,
                isSingleImage = false,
                probs = probs,
                extraction = extraction,
                captureScope = captureScope,
                latencyMs = latencyMs,
                framesCount = framesAnalyzed,
                sceneCut = sceneCutDetected
            )
        }
    }

    /**
     * Stateless one-shot evaluation for a user-picked screenshot or photo.
     * Fills all 4 temporal slots with the single image without mutating the live rolling buffer.
     * Caller remains responsible for recycling [bitmap].
     */
    fun analyzeSingleBitmap(bitmap: Bitmap, isRunning: Boolean = false): Map<String, Any?> {
        synchronized(lock) {
            check(!closed) { "DeepfakeDetector has been closed." }
            val startMs = SystemClock.elapsedRealtime()

            val isTallScreenshot = bitmap.height > (bitmap.width * 1.35f)
            val singleFrame = FloatArray(FRAME_FLOATS)
            val extraction = extractNormalizedFrame(
                source = bitmap,
                outFloats = singleFrame,
                stripChrome = isTallScreenshot,
                retryFullFrameOnNoFace = true
            )

            singleFloatView.clear()
            for (t in 0 until CLIP_LEN) {
                singleFloatView.put(singleFrame)
            }
            singleByteBuffer.rewind()

            val probs = runInferenceLocked(singleByteBuffer)
            val latencyMs = (SystemClock.elapsedRealtime() - startMs).toInt().coerceAtLeast(0)

            return buildResultMap(
                isRunning = isRunning,
                isSingleImage = true,
                probs = probs,
                extraction = extraction,
                captureScope = "Photo / Screenshot",
                latencyMs = latencyMs,
                framesCount = 1
            )
        }
    }

    private fun runInferenceLocked(inputBuffer: ByteBuffer): FloatArray {
        val output = Array(1) { FloatArray(NUM_CLASSES) }
        interpreter.run(inputBuffer, output)
        val raw = output[0]
        var sum = 0f
        for (i in 0 until NUM_CLASSES) {
            val v = raw[i]
            val clean = if (v.isFinite() && v > 0f) v else 0f
            raw[i] = clean
            sum += clean
        }
        if (sum > 1e-6f) {
            for (i in 0 until NUM_CLASSES) {
                raw[i] = (raw[i] / sum).coerceIn(0f, 1f)
            }
        } else {
            raw[0] = 1f
            raw[1] = 0f
            raw[2] = 0f
            raw[3] = 0f
        }
        return raw
    }

    /**
     * Strips top/bottom UI chrome, runs ML Kit fast face detection, crops a centered
     * 1.55x square around the largest detected face (or centered square viewport fallback),
     * scales to 192x192, and fills [outFloats] with normalized `[0.0f .. 1.0f]` RGB.
     *
     * Returns [FrameExtraction] with normalized `faceBox` and `cropBox` in the original
     * uncropped [source] coordinate system (`0.0..1.0`).
     */
    private fun extractNormalizedFrame(
        source: Bitmap,
        outFloats: FloatArray,
        stripChrome: Boolean,
        retryFullFrameOnNoFace: Boolean
    ): FrameExtraction {
        val srcW = source.width
        val srcH = source.height
        if (srcW <= 0 || srcH <= 0) {
            outFloats.fill(0f)
            return FrameExtraction(
                faceDetected = false,
                faceBox = null,
                cropBox = NormalizedBox(0.0, 0.0, 1.0, 1.0),
                imageWidth = srcW.coerceAtLeast(0),
                imageHeight = srcH.coerceAtLeast(0)
            )
        }

        var topOffset = 0
        val chromeCropped: Bitmap = if (stripChrome && srcH >= 20) {
            val topCrop = (srcH * TOP_CHROME_FRACTION).roundToInt().coerceIn(0, srcH - 2)
            val bottomCrop = (srcH * BOTTOM_CHROME_FRACTION).roundToInt().coerceIn(0, srcH - topCrop - 1)
            val usableH = (srcH - topCrop - bottomCrop).coerceAtLeast(1)
            topOffset = topCrop
            Bitmap.createBitmap(source, 0, topCrop, srcW, usableH)
        } else {
            source
        }

        var cropSource: Bitmap = chromeCropped
        var activeTopOffset = topOffset
        var largestFace: Rect? = detectLargestFace(chromeCropped)
        if (largestFace == null && retryFullFrameOnNoFace && chromeCropped !== source) {
            val fullFace = detectLargestFace(source)
            if (fullFace != null) {
                largestFace = fullFace
                cropSource = source
                activeTopOffset = 0
            }
        }

        val faceDetected = largestFace != null
        var faceBox: NormalizedBox? = null
        var cropBox = NormalizedBox(0.0, 0.0, 1.0, 1.0)
        var squareCrop: Bitmap? = null
        var scaled192: Bitmap? = null
        try {
            val w = cropSource.width
            val h = cropSource.height
            val (cropLeft, cropTop, side) = if (largestFace != null) {
                val faceLeftPx = largestFace.left.coerceIn(0, w - 1)
                val faceTopPx = largestFace.top.coerceIn(0, h - 1)
                val faceRightPx = largestFace.right.coerceIn(faceLeftPx + 1, w)
                val faceBottomPx = largestFace.bottom.coerceIn(faceTopPx + 1, h)
                faceBox = NormalizedBox(
                    left = (faceLeftPx.toDouble() / srcW.toDouble()).coerceIn(0.0, 1.0),
                    top = ((faceTopPx + activeTopOffset).toDouble() / srcH.toDouble()).coerceIn(0.0, 1.0),
                    right = (faceRightPx.toDouble() / srcW.toDouble()).coerceIn(0.0, 1.0),
                    bottom = ((faceBottomPx + activeTopOffset).toDouble() / srcH.toDouble()).coerceIn(0.0, 1.0)
                )
                computeFaceSquareCrop(w, h, largestFace)
            } else {
                val s = minOf(w, h).coerceAtLeast(1)
                Triple(((w - s) / 2).coerceIn(0, w - s), ((h - s) / 2).coerceIn(0, h - s), s)
            }

            cropBox = NormalizedBox(
                left = (cropLeft.toDouble() / srcW.toDouble()).coerceIn(0.0, 1.0),
                top = ((cropTop + activeTopOffset).toDouble() / srcH.toDouble()).coerceIn(0.0, 1.0),
                right = ((cropLeft + side).toDouble() / srcW.toDouble()).coerceIn(0.0, 1.0),
                bottom = ((cropTop + side + activeTopOffset).toDouble() / srcH.toDouble()).coerceIn(0.0, 1.0)
            )

            squareCrop = if (cropLeft == 0 && cropTop == 0 && side == w && side == h) {
                cropSource
            } else {
                Bitmap.createBitmap(cropSource, cropLeft, cropTop, side, side)
            }

            scaled192 = if (squareCrop.width == IMG_SIZE && squareCrop.height == IMG_SIZE) {
                squareCrop
            } else {
                Bitmap.createScaledBitmap(squareCrop, IMG_SIZE, IMG_SIZE, true)
            }

            scaled192.getPixels(pixelScratch, 0, IMG_SIZE, 0, 0, IMG_SIZE, IMG_SIZE)
            val inv255 = 1.0f / 255.0f
            var outIdx = 0
            for (px in pixelScratch) {
                outFloats[outIdx++] = ((px ushr 16) and 0xFF) * inv255
                outFloats[outIdx++] = ((px ushr 8) and 0xFF) * inv255
                outFloats[outIdx++] = (px and 0xFF) * inv255
            }
        } finally {
            if (scaled192 != null && scaled192 !== squareCrop && scaled192 !== cropSource && scaled192 !== source) {
                scaled192.recycle()
            }
            if (squareCrop != null && squareCrop !== cropSource && squareCrop !== source) {
                squareCrop.recycle()
            }
            if (chromeCropped !== source) {
                chromeCropped.recycle()
            }
        }

        return FrameExtraction(
            faceDetected = faceDetected,
            faceBox = faceBox,
            cropBox = cropBox,
            imageWidth = srcW,
            imageHeight = srcH
        )
    }

    private fun detectLargestFace(bitmap: Bitmap): Rect? {
        return try {
            val faces = Tasks.await(
                faceDetector.process(InputImage.fromBitmap(bitmap, 0)),
                FACE_DETECT_TIMEOUT_MS,
                TimeUnit.MILLISECONDS
            )
            faces
                .map { it.boundingBox }
                .filter { it.width() > 0 && it.height() > 0 }
                .maxByOrNull { it.width().toLong() * it.height().toLong() }
        } catch (e: Exception) {
            Log.w(TAG, "ML Kit face detection failed", e)
            null
        }
    }

    private fun computeFaceSquareCrop(imgW: Int, imgH: Int, box: Rect): Triple<Int, Int, Int> {
        val left = box.left.coerceIn(0, imgW - 1)
        val top = box.top.coerceIn(0, imgH - 1)
        val right = box.right.coerceIn(left + 1, imgW)
        val bottom = box.bottom.coerceIn(top + 1, imgH)

        val faceW = right - left
        val faceH = bottom - top
        val cx = (left + right) * 0.5f
        val cy = (top + bottom) * 0.5f

        val maxSide = minOf(imgW, imgH).coerceAtLeast(1)
        val side = (maxOf(faceW, faceH) * FACE_CROP_SCALE)
            .roundToInt()
            .coerceIn(1, maxSide)

        val cropLeft = (cx - side * 0.5f).roundToInt().coerceIn(0, imgW - side)
        val cropTop = (cy - side * 0.5f).roundToInt().coerceIn(0, imgH - side)
        return Triple(cropLeft, cropTop, side)
    }

    private fun buildRegionLabel(
        faceDetected: Boolean,
        faceBox: NormalizedBox?,
        isSingleImage: Boolean,
        isRunning: Boolean
    ): String {
        if (!faceDetected || faceBox == null) {
            return if (isSingleImage || !isRunning) {
                "No face found in image"
            } else {
                "Scanning screen · No face yet"
            }
        }

        val cx = ((faceBox.left + faceBox.right) * 0.5).coerceIn(0.0, 1.0)
        val cy = ((faceBox.top + faceBox.bottom) * 0.5).coerceIn(0.0, 1.0)
        val faceAreaFraction = ((faceBox.right - faceBox.left) * (faceBox.bottom - faceBox.top))
            .coerceIn(0.0, 1.0)
        val coveragePct = (faceAreaFraction * 100.0).roundToInt().coerceIn(1, 100)

        val vertical = when {
            cy < 0.38 -> "Upper"
            cy > 0.62 -> "Lower"
            else -> "Middle"
        }
        val horizontal = when {
            cx < 0.36 -> "left"
            cx > 0.64 -> "right"
            else -> "center"
        }
        val location = if (vertical == "Middle" && horizontal == "center") {
            "Center"
        } else {
            "$vertical-$horizontal"
        }
        return "$location · ${coveragePct}% of frame"
    }

    private fun buildResultMap(
        isRunning: Boolean,
        isSingleImage: Boolean,
        probs: FloatArray,
        extraction: FrameExtraction,
        captureScope: String,
        latencyMs: Int,
        framesCount: Int,
        sceneCut: Boolean = false
    ): Map<String, Any?> {
        val realProb = probs[0]
        val aiVideoProb = probs[1]
        val faceDeepfakeProb = probs[2]
        val uiScrollProb = probs[3]
        val syntheticScore = (aiVideoProb + faceDeepfakeProb).coerceIn(0f, 1f)
        val uiScrollSkipThreshold = if (isSingleImage) {
            SINGLE_IMAGE_UI_SCROLL_SKIP_THRESHOLD
        } else {
            UI_SCROLL_SKIP_THRESHOLD
        }

        val verdict = when {
            !extraction.faceDetected || uiScrollProb >= uiScrollSkipThreshold -> "no_face"
            syntheticScore >= DEEPFAKE_ALERT_THRESHOLD -> "deepfake_alert"
            syntheticScore >= CAUTION_THRESHOLD -> "caution"
            else -> "natural"
        }

        val regionLabel = buildRegionLabel(
            faceDetected = extraction.faceDetected,
            faceBox = extraction.faceBox,
            isSingleImage = isSingleImage,
            isRunning = isRunning
        )

        return mapOf(
            "isRunning" to isRunning,
            "verdict" to verdict,
            "syntheticPercent" to (syntheticScore * 100f).roundToInt().coerceIn(0, 100),
            "faceDeepfakePercent" to (faceDeepfakeProb * 100f).roundToInt().coerceIn(0, 100),
            "aiVideoPercent" to (aiVideoProb * 100f).roundToInt().coerceIn(0, 100),
            "realPercent" to (realProb * 100f).roundToInt().coerceIn(0, 100),
            "faceDetected" to extraction.faceDetected,
            "latencyMs" to latencyMs,
            "framesAnalyzed" to framesCount,
            "timestamp" to System.currentTimeMillis(),
            "faceBox" to extraction.faceBox?.toMap(),
            "cropBox" to extraction.cropBox.toMap(),
            "imageWidth" to extraction.imageWidth,
            "imageHeight" to extraction.imageHeight,
            "regionLabel" to regionLabel,
            "captureScope" to captureScope,
            "sceneCut" to sceneCut,
            "sessionEnded" to false
        )
    }

    override fun close() {
        synchronized(lock) {
            if (closed) return
            closed = true
            runCatching { interpreter.close() }
            runCatching { faceDetector.close() }
        }
    }
}
