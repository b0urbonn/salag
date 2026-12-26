package ph.pixel6.hinto_muna

import android.app.ActivityManager
import android.content.ComponentCallbacks2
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
 * Designed as a process-level singleton via [getInstance] so Activity recreation
 * or backgrounding never drops loaded model weights or the active KV-cache
 * [Conversation]. Runs strictly off the UI thread on a single dedicated executor,
 * supports automatic GPU/NPU -> CPU fallback and context-size recovery, streams
 * partial chunks back to Flutter via [setEventEmitter], and handles cooperative
 * Stop cancellation.
 */
class GuardiaLlmEngine(
    context: Context,
    onEvent: ((Map<String, Any?>) -> Unit)? = null
) {
    companion object {
        private const val TAG = "GuardiaLlmEngine"
        private const val MAX_REUSED_CONVERSATION_TURNS = 8

        @Volatile
        private var instance: GuardiaLlmEngine? = null

        fun getInstance(context: Context): GuardiaLlmEngine {
            return instance ?: synchronized(this) {
                instance ?: GuardiaLlmEngine(context.applicationContext).also {
                    instance = it
                }
            }
        }
    }

    private val appContext: Context = context.applicationContext
    private val executor = Executors.newSingleThreadExecutor()
    private val busy = AtomicBoolean(false)
    private val generationCancelled = AtomicBoolean(false)

    @Volatile
    private var eventEmitter: ((Map<String, Any?>) -> Unit)? = onEvent

    @Volatile
    private var engine: Engine? = null
    @Volatile
    private var activeConversation: Conversation? = null
    @Volatile
    private var activeConversationSignature: String? = null
    @Volatile
    private var activeConversationSystemPrompt: String? = null
    @Volatile
    private var activeConversationSamplerKey: String? = null
    @Volatile
    private var activeConversationTurnCount: Int = 0
    @Volatile
    private var activeConversationLastHistoryCount: Int = -1
    @Volatile
    private var activeConversationHistoryHash: Int = 0
    @Volatile
    private var activeConversationHasImage: Boolean = false

    private data class LoadedModelState(
        val modelPath: String,
        val signature: String
    )

    private var visionEnabled = false
    private var audioEnabled = false
    @Volatile
    private var loadedState: LoadedModelState? = null

    fun setEventEmitter(emitter: ((Map<String, Any?>) -> Unit)?) {
        eventEmitter = emitter
    }

    private fun emitEvent(payload: Map<String, Any?>) {
        runCatching { eventEmitter?.invoke(payload) }
    }

    fun isGenerating(): Boolean = busy.get()

    fun isModelLoaded(): Boolean = loadedState != null

    fun getLoadedModelPath(): String? = loadedState?.modelPath

    fun getDeviceInfo(): Map<String, Any> {
        val am = appContext.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
        val memInfo = ActivityManager.MemoryInfo()
        am?.getMemoryInfo(memInfo)

        val soc = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            Build.SOC_MANUFACTURER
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
                if (engine?.isInitialized() == true && loadedState?.signature == signature) {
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
                    try {
                        e.initialize()
                        return e
                    } catch (t: Throwable) {
                        runCatching { e.close() }
                        throw t
                    }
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

                var resolvedBackendName = when (backend) {
                    "gpu" -> "gpu"
                    "npu" -> "npu"
                    else -> "cpu"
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
                        resolvedBackendName = "cpu"
                        build(Backend.CPU())
                    } else {
                        throw accelErr
                    }
                }

                loadedState = LoadedModelState(
                    modelPath = modelPath,
                    signature = signature
                )
                Log.i(
                    TAG,
                    "Loaded model in ${System.currentTimeMillis() - t0}ms (requested=$backend, actual=$resolvedBackendName, vision=$visionEnabled)"
                )
                onComplete(true, null)
            } catch (e: Throwable) {
                Log.e(TAG, "Failed to load on-device model", e)
                onComplete(false, e.message ?: "Failed to load on-device model.")
            }
        }
    }

    fun unloadModel(onComplete: () -> Unit) {
        runCatching { cancelGeneration() }
        executor.execute {
            closeEngineQuietly()
            onComplete()
        }
    }

    fun resetConversation() {
        if (executor.isShutdown) return
        runCatching {
            executor.execute {
                closeConversationQuietly()
            }
        }
    }

    @Suppress("DEPRECATION")
    fun onLowMemoryTrim(level: Int = ComponentCallbacks2.TRIM_MEMORY_COMPLETE) {
        val isCritical = level == ComponentCallbacks2.TRIM_MEMORY_RUNNING_CRITICAL ||
            level == ComponentCallbacks2.TRIM_MEMORY_COMPLETE
        if (!isCritical) return
        if (isGenerating()) {
            Log.i(TAG, "Deferring low-memory trim (level=$level) while generation is active.")
            return
        }
        if (executor.isShutdown) return
        runCatching {
            executor.execute {
                if (isGenerating()) return@execute
                if (isModelLoaded()) {
                    Log.w(TAG, "Unloading on-device LLM due to low-memory trim (level=$level).")
                    closeEngineQuietly()
                }
            }
        }
    }

    fun cancelGeneration() {
        if (!busy.get()) return
        generationCancelled.set(true)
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
        generationCancelled.set(false)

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
                var shouldKeepConversationOnExit = true
                var reusedConversation = false
                val full = StringBuffer()
                val latch = CountDownLatch(1)
                val settled = AtomicBoolean(false)
                val succeeded = AtomicBoolean(false)

                val finishSuccess = { text: String ->
                    if (settled.compareAndSet(false, true)) {
                        emitEvent(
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
                        emitEvent(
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
                    if (generationCancelled.get()) {
                        finishSuccess("")
                        return@execute
                    }
                    val eng = engine
                    if (eng == null || !eng.isInitialized()) {
                        if (settled.compareAndSet(false, true)) {
                            onComplete(null, "No on-device brain loaded.")
                        }
                        return@execute
                    }

                    val hasImage = visionEnabled && imagePath != null
                    val parts = mutableListOf<Content>()
                    if (hasImage) {
                        val safeImagePath = resolveAppOwnedImagePath(imagePath)
                        if (safeImagePath == null) {
                            finishError("Attached image could not be accessed.")
                            return@execute
                        }
                        parts.add(Content.ImageFile(safeImagePath))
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

                    val historyCount = normalizedTurns.size
                    val historyHash = computeHistoryHash(normalizedTurns)
                    val samplerKey = "$temperature|$topK|$topP"
                    val currentLoadedSig = loadedState?.signature
                    val cachedConv = activeConversation

                    val canReuse = cachedConv != null &&
                        currentLoadedSig != null &&
                        activeConversationSignature == currentLoadedSig &&
                        activeConversationSystemPrompt == systemInstruction &&
                        activeConversationSamplerKey == samplerKey &&
                        !hasImage &&
                        !activeConversationHasImage &&
                        historyCount == activeConversationLastHistoryCount &&
                        historyHash == activeConversationHistoryHash &&
                        activeConversationTurnCount < MAX_REUSED_CONVERSATION_TURNS

                    shouldKeepConversationOnExit = false
                    val conversation: Conversation = if (canReuse) {
                        reusedConversation = true
                        Log.i(
                            TAG,
                            "Reusing KV-cached conversation (turn=${activeConversationTurnCount + 1}, history=$historyCount)"
                        )
                        cachedConv
                    } else {
                        closeConversationQuietly()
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
                        eng.createConversation(convConfig).also { created ->
                            activeConversation = created
                            activeConversationSignature = currentLoadedSig
                            activeConversationSystemPrompt = systemInstruction
                            activeConversationSamplerKey = samplerKey
                            activeConversationHasImage = hasImage
                            activeConversationTurnCount = 0
                            activeConversationLastHistoryCount = -1
                            activeConversationHistoryHash = 0
                        }
                    }

                    if (generationCancelled.get()) {
                        finishSuccess("")
                        return@execute
                    }

                    val message = Message.user(Contents.of(parts))

                    conversation.sendMessageAsync(message, object : MessageCallback {
                        override fun onMessage(msg: Message) {
                            if (settled.get()) return
                            val chunk = msg.toString()
                            if (chunk.isNotEmpty()) {
                                full.append(chunk)
                                emitEvent(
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
                            if (!generationCancelled.get()) {
                                succeeded.set(true)
                            }
                            finishSuccess(full.toString())
                            latch.countDown()
                        }

                        override fun onError(throwable: Throwable) {
                            if (throwable is CancellationException) {
                                generationCancelled.set(true)
                                finishSuccess(full.toString())
                            } else {
                                finishError(throwable.message ?: "On-device generation failed.")
                            }
                            latch.countDown()
                        }
                    })

                    if (!latch.await(180, TimeUnit.SECONDS)) {
                        generationCancelled.set(true)
                        runCatching { conversation.cancelProcess() }
                        // Wait briefly for native callback unwind before closing conversation
                        runCatching { latch.await(5, TimeUnit.SECONDS) }
                        finishError("On-device response timed out.")
                    } else if (succeeded.get() &&
                        !generationCancelled.get() &&
                        !hasImage &&
                        full.isNotBlank()
                    ) {
                        shouldKeepConversationOnExit = true
                        activeConversation = conversation
                        activeConversationSignature = currentLoadedSig
                        activeConversationSystemPrompt = systemInstruction
                        activeConversationSamplerKey = samplerKey
                        activeConversationHasImage = false
                        activeConversationTurnCount = if (reusedConversation) {
                            activeConversationTurnCount + 1
                        } else {
                            1
                        }
                        val nextHistory = ArrayList<Pair<String, String>>(normalizedTurns.size + 2).apply {
                            addAll(normalizedTurns)
                            add("user" to prompt.trim())
                            add("model" to full.toString().trim())
                        }
                        activeConversationLastHistoryCount = nextHistory.size
                        activeConversationHistoryHash = computeHistoryHash(nextHistory)
                    }
                } catch (e: Throwable) {
                    finishError(e.message ?: "On-device generation failed.")
                } finally {
                    if (!shouldKeepConversationOnExit) {
                        closeConversationQuietly()
                    }
                    busy.set(false)
                }
            }
        } catch (e: Throwable) {
            busy.set(false)
            onComplete(null, e.message ?: "On-device engine is unavailable.")
        }
    }

    private fun computeHistoryHash(turns: List<Pair<String, String>>): Int {
        var h = 17
        for ((role, text) in turns) {
            h = 31 * h + role.hashCode()
            h = 31 * h + text.hashCode()
        }
        return h
    }

    private fun resolveAppOwnedImagePath(rawPath: String): String? {
        return try {
            val file = File(cleanPath(rawPath)).canonicalFile
            if (!file.isFile) return null
            val filesRoot = appContext.filesDir.canonicalPath
            val cacheRoot = appContext.cacheDir.canonicalPath
            val path = file.path
            val insideFiles = path == filesRoot || path.startsWith("$filesRoot${File.separator}")
            val insideCache = path == cacheRoot || path.startsWith("$cacheRoot${File.separator}")
            if (insideFiles || insideCache) path else null
        } catch (_: Throwable) {
            null
        }
    }

    private fun closeConversationQuietly() {
        runCatching { activeConversation?.close() }
        activeConversation = null
        activeConversationSignature = null
        activeConversationSystemPrompt = null
        activeConversationSamplerKey = null
        activeConversationTurnCount = 0
        activeConversationLastHistoryCount = -1
        activeConversationHistoryHash = 0
        activeConversationHasImage = false
    }

    private fun closeEngineQuietly() {
        loadedState = null
        closeConversationQuietly()
        val eng = engine
        engine = null
        try {
            if (eng?.isInitialized() == true) eng.close()
        } catch (_: Throwable) {
            // ignore
        }
    }

    private fun cleanPath(path: String): String =
        if (path.startsWith("file://")) (Uri.parse(path).path ?: path) else path
}
