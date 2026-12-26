package ph.pixel6.hinto_muna

import android.app.ActivityManager
import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.StatFs
import android.util.Log
import com.google.ai.edge.litertlm.Backend
import com.google.ai.edge.litertlm.Content
import com.google.ai.edge.litertlm.Contents
import com.google.ai.edge.litertlm.Conversation
import com.google.ai.edge.litertlm.ConversationConfig
import com.google.ai.edge.litertlm.Engine
import com.google.ai.edge.litertlm.EngineConfig
import com.google.ai.edge.litertlm.ExperimentalApi
import com.google.ai.edge.litertlm.ExperimentalFlags
import com.google.ai.edge.litertlm.Message
import com.google.ai.edge.litertlm.MessageCallback
import com.google.ai.edge.litertlm.SamplerConfig
import java.io.File
import java.util.concurrent.CancellationException
import java.util.concurrent.CountDownLatch
import java.util.concurrent.Executors
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean

/**
 * On-device LiteRT-LM engine (`com.google.ai.edge.litertlm`) powering Guardia's
 * downloadable Local AI chat & vision brains (Gemma 3/4, Qwen 2.5 `.litertlm`).
 *
 * Runs strictly off the UI thread on a single dedicated executor, supports
 * automatic GPU/NPU -> CPU fallback and context-size recovery, streams partial
 * chunks back to Flutter via [onEvent], and handles cooperative Stop cancellation.
 */
class GuardiaLlmEngine(
    private val appContext: Context,
    private val onEvent: (Map<String, Any?>) -> Unit
) {
    companion object {
        private const val TAG = "GuardiaLlmEngine"
    }

    private val executor = Executors.newSingleThreadExecutor()
    private val busy = AtomicBoolean(false)

    @Volatile
    private var engine: Engine? = null
    @Volatile
    private var activeConversation: Conversation? = null
    private var visionEnabled = false
    private var audioEnabled = false
    private var loadedSignature: String? = null

    fun isModelLoaded(): Boolean = try {
        engine?.isInitialized() == true
    } catch (_: Throwable) {
        false
    }

    fun getDeviceInfo(): Map<String, Any> {
        val am = appContext.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        val memInfo = ActivityManager.MemoryInfo()
        am?.getMemoryInfo(memInfo)

        val soc = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Build.SOC_MANUFACTURER ?: ""
        } else {
            ""
        }
        val supportsNpu = Build.VERSION.SDK_INT >= Build.VERSION_CODES.S &&
            (soc.contains("Qualcomm", true) ||
                soc.contains("QTI", true) ||
                soc.contains("MediaTek", true))

        val availableDiskBytes = try {
            StatFs(appContext.filesDir.absolutePath).availableBytes
        } catch (_: Throwable) {
            0L
        }

        return mapOf(
            "totalMemoryBytes" to memInfo.totalMem,
            "availableMemoryBytes" to memInfo.availMem,
            "availableDiskBytes" to availableDiskBytes,
            "cpuCores" to Runtime.getRuntime().availableProcessors(),
            "isLowRamDevice" to (am?.isLowRamDevice ?: false),
            "brand" to Build.MANUFACTURER,
            "model" to Build.MODEL,
            "androidVersion" to Build.VERSION.RELEASE,
            "sdkInt" to Build.VERSION.SDK_INT,
            "supportsNpu" to supportsNpu
        )
    }

    fun loadModel(
        config: Map<String, Any?>,
        onComplete: (Boolean, String?) -> Unit
    ) {
        executor.execute {
            try {
                val rawPath = (config["modelPath"] as? String)?.trim().orEmpty()
                if (rawPath.isEmpty()) {
                    onComplete(false, "Model path is required.")
                    return@execute
                }
                val modelPath = cleanPath(rawPath)
                val file = File(modelPath)
                if (!file.exists()) {
                    onComplete(false, "Model file not found on device.")
                    return@execute
                }

                val maxTokens = (config["maxTokens"] as? Number)?.toInt() ?: 0
                val newVision = (config["enableVision"] as? Boolean) ?: false
                val newAudio = (config["enableAudio"] as? Boolean) ?: false
                val backend = ((config["backend"] as? String) ?: "auto").lowercase()
                val speculative = (config["enableSpeculativeDecoding"] as? Boolean) ?: false

                val signature = "$modelPath|$maxTokens|$newVision|$newAudio|$backend|$speculative"
                if (engine?.isInitialized() == true && loadedSignature == signature) {
                    busy.set(false)
                    onComplete(true, null)
                    return@execute
                }

                visionEnabled = newVision
                audioEnabled = newAudio
                val t0 = System.currentTimeMillis()
                closeEngineQuietly()

                @OptIn(ExperimentalApi::class)
                run { ExperimentalFlags.enableSpeculativeDecoding = speculative }

                val nativeLibDir = appContext.applicationInfo?.nativeLibraryDir ?: ""

                fun backendFor(name: String): Backend = when (name) {
                    "gpu" -> Backend.GPU()
                    "npu" -> Backend.NPU(nativeLibraryDir = nativeLibDir)
                    "cpu" -> Backend.CPU()
                    else -> Backend.CPU()
                }

                fun buildEngine(b: Backend, maxTok: Int): Engine {
                    val cfg = EngineConfig(
                        modelPath = modelPath,
                        backend = b,
                        visionBackend = if (visionEnabled) b else null,
                        audioBackend = if (audioEnabled) b else null,
                        maxNumTokens = if (maxTok > 0) maxTok else null,
                        maxNumImages = if (visionEnabled) 6 else null,
                        cacheDir = appContext.cacheDir.absolutePath
                    )
                    val e = Engine(cfg)
                    e.initialize()
                    return e
                }

                fun build(b: Backend): Engine {
                    return try {
                        buildEngine(b, maxTokens)
                    } catch (sizeErr: Throwable) {
                        if (maxTokens > 0) {
                            Log.w(
                                TAG,
                                "load failed at maxTokens=$maxTokens, retrying with model default: ${sizeErr.message}"
                            )
                            buildEngine(b, 0)
                        } else {
                            throw sizeErr
                        }
                    }
                }

                val requested = backendFor(backend)
                engine = try {
                    build(requested)
                } catch (accelErr: Throwable) {
                    if (backend == "gpu" || backend == "npu") {
                        Log.w(
                            TAG,
                            "$backend load failed, falling back to CPU: ${accelErr.message}"
                        )
                        build(Backend.CPU())
                    } else {
                        throw accelErr
                    }
                }

                loadedSignature = signature
                Log.i(
                    TAG,
                    "Loaded model in ${System.currentTimeMillis() - t0}ms (requested=$backend, vision=$visionEnabled)"
                )
                busy.set(false)
                onComplete(true, null)
            } catch (e: Throwable) {
                Log.e(TAG, "Failed to load on-device model", e)
                onComplete(false, e.message ?: "Failed to load on-device model.")
            }
        }
    }

    fun unloadModel(onComplete: () -> Unit) {
        executor.execute {
            closeEngineQuietly()
            busy.set(false)
            onComplete()
        }
    }

    fun cancelGeneration() {
        try {
            activeConversation?.cancelProcess()
        } catch (_: Throwable) {
            // Best-effort cancellation
        }
    }

    fun generateResponse(
        args: Map<String, Any?>,
        onComplete: (String?, String?) -> Unit
    ) {
        if (!busy.compareAndSet(false, true)) {
            onComplete(null, "Guardia is already replying. Wait or tap Stop.")
            return
        }

        val requestId = args["requestId"] as? String ?: ""
        val prompt = args["prompt"] as? String ?: ""
        val systemInstruction = (args["systemInstruction"] as? String)?.takeIf { it.isNotBlank() }
        @Suppress("UNCHECKED_CAST")
        val history = (args["history"] as? List<Map<String, Any?>>) ?: emptyList()
        val imagePath = (args["imagePath"] as? String)?.takeIf { it.isNotBlank() }
        val temperature = ((args["temperature"] as? Number)?.toDouble() ?: 0.4).coerceAtLeast(0.0)
        val topK = ((args["topK"] as? Number)?.toInt() ?: 40).coerceAtLeast(1)
        val topP = ((args["topP"] as? Number)?.toDouble() ?: 0.95).coerceIn(0.0, 1.0)

        try {
            executor.execute {
                var conversation: Conversation? = null
                val full = StringBuffer()
                val latch = CountDownLatch(1)
                val settled = AtomicBoolean(false)

                val finishSuccess = { text: String ->
                    if (settled.compareAndSet(false, true)) {
                        onEvent(
                            mapOf(
                                "type" to "partial",
                                "requestId" to requestId,
                                "text" to "",
                                "done" to true
                            )
                        )
                        onComplete(text, null)
                    }
                }
                val finishError = { msg: String ->
                    if (settled.compareAndSet(false, true)) {
                        onEvent(
                            mapOf(
                                "type" to "error",
                                "requestId" to requestId,
                                "error" to msg
                            )
                        )
                        onComplete(null, msg)
                    }
                }

                try {
                    val eng = engine
                    if (eng == null || !eng.isInitialized()) {
                        if (settled.compareAndSet(false, true)) {
                            onComplete(null, "No on-device brain loaded.")
                        }
                        return@execute
                    }

                    val parts = mutableListOf<Content>()
                    if (visionEnabled && imagePath != null) {
                        parts.add(Content.ImageFile(cleanPath(imagePath)))
                    }
                    if (prompt.isNotEmpty()) {
                        parts.add(Content.Text(prompt))
                    }
                    if (parts.isEmpty()) {
                        finishError("Cannot generate a response from an empty message.")
                        return@execute
                    }

                    // Enforce strict alternating user/model turns so Gemma/Qwen chat
                    // templates never corrupt or loop after an errored/cancelled turn.
                    val normalizedTurns = ArrayList<Pair<String, String>>()
                    for (turn in history) {
                        val rawRole = (turn["role"] as? String)?.lowercase().orEmpty()
                        val text = (turn["text"] as? String)?.trim().orEmpty()
                        if (text.isEmpty()) continue
                        val role = when (rawRole) {
                            "user" -> "user"
                            "model", "assistant", "bot" -> "model"
                            else -> continue
                        }
                        if (normalizedTurns.isEmpty() && role == "model") continue
                        if (normalizedTurns.isNotEmpty() && normalizedTurns.last().first == role) {
                            val prev = normalizedTurns.removeAt(normalizedTurns.lastIndex)
                            normalizedTurns.add(role to "${prev.second}\n$text")
                        } else {
                            normalizedTurns.add(role to text)
                        }
                    }
                    if (normalizedTurns.isNotEmpty() && normalizedTurns.last().first == "user") {
                        normalizedTurns.removeAt(normalizedTurns.lastIndex)
                    }

                    val initialMessages = normalizedTurns.map { (role, text) ->
                        if (role == "user") Message.user(text) else Message.model(text)
                    }

                    val convConfig = ConversationConfig(
                        systemInstruction = systemInstruction?.let { Contents.of(it) },
                        initialMessages = initialMessages,
                        samplerConfig = SamplerConfig(
                            topK = topK,
                            topP = topP,
                            temperature = temperature
                        )
                    )
                    conversation = eng.createConversation(convConfig)
                    activeConversation = conversation

                    val message = Message.user(Contents.of(parts))

                    conversation.sendMessageAsync(message, object : MessageCallback {
                        override fun onMessage(msg: Message) {
                            if (settled.get()) return
                            val chunk = msg.toString()
                            if (chunk.isNotEmpty()) {
                                full.append(chunk)
                                onEvent(
                                    mapOf(
                                        "type" to "partial",
                                        "requestId" to requestId,
                                        "text" to chunk,
                                        "done" to false
                                    )
                                )
                            }
                        }

                        override fun onDone() {
                            finishSuccess(full.toString())
                            latch.countDown()
                        }

                        override fun onError(throwable: Throwable) {
                            if (throwable is CancellationException) {
                                finishSuccess(full.toString())
                            } else {
                                finishError(throwable.message ?: "On-device generation failed.")
                            }
                            latch.countDown()
                        }
                    })

                    if (!latch.await(180, TimeUnit.SECONDS)) {
                        runCatching { conversation.cancelProcess() }
                        finishError("On-device response timed out.")
                    }
                } catch (e: Throwable) {
                    finishError(e.message ?: "On-device generation failed.")
                } finally {
                    activeConversation = null
                    runCatching { conversation?.close() }
                    busy.set(false)
                }
            }
        } catch (e: Throwable) {
            busy.set(false)
            onComplete(null, e.message ?: "On-device engine is unavailable.")
        }
    }

    fun destroy() {
        runCatching { cancelGeneration() }
        executor.execute {
            closeEngineQuietly()
            busy.set(false)
        }
        executor.shutdown()
    }

    private fun closeEngineQuietly() {
        runCatching { activeConversation?.close() }
        activeConversation = null
        try {
            if (engine?.isInitialized() == true) engine?.close()
        } catch (_: Throwable) {
            // ignore
        } finally {
            engine = null
            loadedSignature = null
        }
    }

    private fun cleanPath(path: String): String =
        if (path.startsWith("file://")) (Uri.parse(path).path ?: path) else path
}
