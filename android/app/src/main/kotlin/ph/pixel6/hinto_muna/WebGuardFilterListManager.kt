package ph.pixel6.hinto_muna

import android.content.Context
import android.util.Log
import org.json.JSONArray
import org.json.JSONObject
import java.io.BufferedReader
import java.io.BufferedWriter
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.io.InputStream
import java.io.InputStreamReader
import java.io.OutputStreamWriter
import java.net.HttpURLConnection
import java.net.Inet4Address
import java.net.Inet6Address
import java.net.InetAddress
import java.net.URL
import java.nio.charset.StandardCharsets
import java.util.Locale

/**
 * Zero-server online filterlist subscription manager for Guardia Web Guard
 * (Direct edition ONLY, gated strictly by [BuildConfig.ENABLE_FULL_ADBLOCK]).
 *
 * Fetches well-known public community DNS blocklists directly from GitHub/CDN
 * URLs over HTTPS with conditional GET (`If-None-Match` / `If-Modified-Since`
 * -> HTTP 304), strict byte & domain caps, atomic temp-file swaps, and live
 * hot-reload into [WebGuardRulePacks] + [GuardiaWebGuardVpnService] with zero
 * backend server and zero VPN restart.
 */
object WebGuardFilterListManager {
    private const val TAG = "WebGuardFilterLists"
    private const val PREFS_NAME = "guardia_web_guard_lists_prefs"
    private const val KEY_LISTS_STATE_JSON = "lists_state_json"
    private const val KEY_CUSTOM_LISTS_JSON = "custom_lists_json"
    private const val LISTS_SUBDIR = "web_guard_lists"

    private const val CONNECT_TIMEOUT_MS = 10_000
    private const val READ_TIMEOUT_MS = 20_000
    private const val MAX_REDIRECT_HOPS = 5
    private const val MAX_DOWNLOAD_BYTES = 16L * 1024L * 1024L // 16 MB hard cap
    private const val MAX_DOMAINS_PER_LIST = 300_000
    private const val MAX_CUSTOM_LISTS = 8
    const val DEFAULT_STALE_AGE_MS = 24L * 60L * 60L * 1000L

    private val fileIoLock = Any()

    data class BuiltInListSpec(
        val id: String,
        val name: String,
        val description: String,
        val url: String,
        val category: String,
        val defaultEnabled: Boolean
    )

    data class ListRuntimeState(
        val enabled: Boolean,
        val domainCount: Int = 0,
        val exceptionCount: Int = 0,
        val lastUpdatedEpochMs: Long = 0L,
        val etag: String = "",
        val lastModified: String = "",
        val lastError: String = ""
    )

    data class CustomListSpec(
        val id: String,
        val name: String,
        val url: String
    )

    data class OnlineDomainOverlay(
        val blockedDomains: Set<String> = emptySet(),
        val exceptionDomains: Set<String> = emptySet(),
        val enabledDownloadedListCount: Int = 0
    )

    val BUILT_IN_DIRECTORY: List<BuiltInListSpec> = listOf(
        BuiltInListSpec(
            id = "hagezi_light",
            name = "HaGeZi Multi Light",
            description = "Balanced ads, trackers & metrics blocklist — high hit rate, minimal breakage",
            url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/domains/light.txt",
            category = "recommended",
            defaultEnabled = true
        ),
        BuiltInListSpec(
            id = "adguard_dns",
            name = "AdGuard DNS Filter",
            description = "Mobile ad SDKs, banner ads, pop-ups & web trackers with built-in anti-breakage overrides",
            url = "https://adguardteam.github.io/AdGuardSDNSFilter/Filters/filter.txt",
            category = "recommended",
            defaultEnabled = true
        ),
        BuiltInListSpec(
            id = "oisd_small",
            name = "OISD Small",
            description = "Curated anti-breakage ad & tracker list tuned for mobile phones",
            url = "https://small.oisd.nl/domainswild2",
            category = "balanced",
            defaultEnabled = false
        ),
        BuiltInListSpec(
            id = "hagezi_normal",
            name = "HaGeZi Multi Normal",
            description = "Stronger all-round ads, trackers, telemetry & scam protection",
            url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/domains/normal.txt",
            category = "strong",
            defaultEnabled = false
        ),
        BuiltInListSpec(
            id = "hagezi_pro",
            name = "HaGeZi Multi Pro",
            description = "Aggressive ad & telemetry blocking (may require allowlisting rare shopping/promo links)",
            url = "https://cdn.jsdelivr.net/gh/hagezi/dns-blocklists@latest/domains/pro.txt",
            category = "strong",
            defaultEnabled = false
        ),
        BuiltInListSpec(
            id = "oisd_big",
            name = "OISD Big",
            description = "Comprehensive ad, tracker & malvertising domain catalog",
            url = "https://big.oisd.nl/domainswild2",
            category = "strong",
            defaultEnabled = false
        ),
        BuiltInListSpec(
            id = "stevenblack",
            name = "StevenBlack Unified Hosts",
            description = "Classic community adware + malware unified hosts file",
            url = "https://raw.githubusercontent.com/StevenBlack/hosts/master/hosts",
            category = "balanced",
            defaultEnabled = false
        ),
        BuiltInListSpec(
            id = "peter_lowe",
            name = "Peter Lowe's Ad & Tracker List",
            description = "Ultra-lightweight classic ad-server blocklist (<4,000 domains)",
            url = "https://pgl.yoyo.org/adservers/serverlist.php?hostformat=nohtml&showintro=0&mimetype=plaintext",
            category = "light",
            defaultEnabled = false
        )
    )

    private val lock = Any()

    fun isSupported(): Boolean = BuildConfig.ENABLE_FULL_ADBLOCK

    fun getAllListsInfo(context: Context): List<Map<String, Any>> {
        if (!isSupported()) return emptyList()
        val appCtx = context.applicationContext
        synchronized(lock) {
            val stateMap = loadStateMapLocked(appCtx)
            val customSpecs = loadCustomSpecsLocked(appCtx)
            val result = ArrayList<Map<String, Any>>(BUILT_IN_DIRECTORY.size + customSpecs.size)

            for (spec in BUILT_IN_DIRECTORY) {
                val st = stateMap[spec.id] ?: ListRuntimeState(enabled = spec.defaultEnabled)
                result.add(
                    mapOf(
                        "id" to spec.id,
                        "name" to spec.name,
                        "description" to spec.description,
                        "url" to spec.url,
                        "category" to spec.category,
                        "enabled" to st.enabled,
                        "isCustom" to false,
                        "domainCount" to st.domainCount,
                        "lastUpdatedEpochMs" to st.lastUpdatedEpochMs,
                        "lastError" to st.lastError
                    )
                )
            }

            for (custom in customSpecs) {
                val st = stateMap[custom.id] ?: ListRuntimeState(enabled = true)
                result.add(
                    mapOf(
                        "id" to custom.id,
                        "name" to custom.name,
                        "description" to "Custom HTTPS filterlist",
                        "url" to custom.url,
                        "category" to "custom",
                        "enabled" to st.enabled,
                        "isCustom" to true,
                        "domainCount" to st.domainCount,
                        "lastUpdatedEpochMs" to st.lastUpdatedEpochMs,
                        "lastError" to st.lastError
                    )
                )
            }

            return result
        }
    }

    fun toggleList(context: Context, listId: String, enabled: Boolean): List<Map<String, Any>> {
        if (!isSupported()) return emptyList()
        val appCtx = context.applicationContext
        val cleanId = listId.trim()
        if (cleanId.isEmpty()) return getAllListsInfo(appCtx)

        synchronized(lock) {
            val stateMap = loadStateMapLocked(appCtx)
            val defaultEnabled = BUILT_IN_DIRECTORY.firstOrNull { it.id == cleanId }?.defaultEnabled ?: true
            val existing = stateMap[cleanId] ?: ListRuntimeState(enabled = defaultEnabled)
            stateMap[cleanId] = existing.copy(enabled = enabled)
            saveStateMapLocked(appCtx, stateMap)
        }

        WebGuardRulePacks.invalidateAdsPackCache()
        GuardiaWebGuardVpnService.reloadPacksIfRunning(appCtx)
        return getAllListsInfo(appCtx)
    }

    fun addCustomList(context: Context, name: String, rawUrl: String): Map<String, Any> {
        if (!isSupported()) {
            return mapOf("ok" to false, "error" to "Online ad-blocker lists are available in Direct edition only.")
        }
        val appCtx = context.applicationContext
        val cleanName = name.trim().take(64).ifEmpty { "Custom List" }
        val validatedUrl = validateHttpsListUrl(rawUrl)
            ?: return mapOf("ok" to false, "error" to "Please enter a valid public https:// filterlist URL.")

        val newId: String
        synchronized(lock) {
            val existing = loadCustomSpecsLocked(appCtx).toMutableList()
            if (existing.any { it.url.equals(validatedUrl, ignoreCase = true) }) {
                return mapOf("ok" to false, "error" to "That filterlist URL is already added.")
            }
            if (existing.size >= MAX_CUSTOM_LISTS) {
                return mapOf("ok" to false, "error" to "Maximum of $MAX_CUSTOM_LISTS custom filterlists reached.")
            }
            newId = "custom_${System.currentTimeMillis()}_${(validatedUrl.hashCode() and 0xFFFF)}"
            existing.add(CustomListSpec(id = newId, name = cleanName, url = validatedUrl))
            saveCustomSpecsLocked(appCtx, existing)

            val stateMap = loadStateMapLocked(appCtx)
            stateMap[newId] = ListRuntimeState(enabled = true)
            saveStateMapLocked(appCtx, stateMap)
        }

        // Immediately try downloading the newly added custom list
        refreshLists(appCtx, targetListId = newId)
        return mapOf(
            "ok" to true,
            "id" to newId,
            "lists" to getAllListsInfo(appCtx)
        )
    }

    fun removeCustomList(context: Context, listId: String): List<Map<String, Any>> {
        if (!isSupported()) return emptyList()
        val appCtx = context.applicationContext
        val cleanId = listId.trim()
        synchronized(lock) {
            val existing = loadCustomSpecsLocked(appCtx).filterNot { it.id == cleanId }
            saveCustomSpecsLocked(appCtx, existing)
            val stateMap = loadStateMapLocked(appCtx)
            stateMap.remove(cleanId)
            saveStateMapLocked(appCtx, stateMap)
            deleteListFiles(appCtx, cleanId)
        }
        WebGuardRulePacks.invalidateAdsPackCache()
        GuardiaWebGuardVpnService.reloadPacksIfRunning(appCtx)
        return getAllListsInfo(appCtx)
    }

    /**
     * Refreshes either a specific list ([targetListId]) or all enabled lists via
     * HTTPS conditional GET. Runs synchronously — call from an IO/background thread.
     */
    fun refreshLists(
        context: Context,
        targetListId: String? = null,
        onlyIfStaleMs: Long = 0L
    ): Map<String, Any> {
        if (!isSupported()) {
            return mapOf(
                "supported" to false,
                "updatedCount" to 0,
                "unchangedCount" to 0,
                "failedCount" to 0,
                "lists" to emptyList<Map<String, Any>>()
            )
        }
        val appCtx = context.applicationContext
        val targets = mutableListOf<Triple<String, String, ListRuntimeState>>()
        val now = System.currentTimeMillis()

        synchronized(lock) {
            val stateMap = loadStateMapLocked(appCtx)
            val customSpecs = loadCustomSpecsLocked(appCtx)

            for (spec in BUILT_IN_DIRECTORY) {
                val st = stateMap[spec.id] ?: ListRuntimeState(enabled = spec.defaultEnabled)
                val matchesId = targetListId == null || targetListId == spec.id
                if (!matchesId) continue
                if (targetListId == null && !st.enabled) continue
                if (onlyIfStaleMs > 0L && st.lastUpdatedEpochMs > 0L && (now - st.lastUpdatedEpochMs) < onlyIfStaleMs) {
                    continue
                }
                targets.add(Triple(spec.id, spec.url, st))
            }
            for (custom in customSpecs) {
                val st = stateMap[custom.id] ?: ListRuntimeState(enabled = true)
                val matchesId = targetListId == null || targetListId == custom.id
                if (!matchesId) continue
                if (targetListId == null && !st.enabled) continue
                if (onlyIfStaleMs > 0L && st.lastUpdatedEpochMs > 0L && (now - st.lastUpdatedEpochMs) < onlyIfStaleMs) {
                    continue
                }
                targets.add(Triple(custom.id, custom.url, st))
            }
        }

        var updatedCount = 0
        var unchangedCount = 0
        var failedCount = 0

        for ((id, url, prevState) in targets) {
            val fetchRes = fetchAndPersistSingleList(appCtx, id, url, prevState)
            when (fetchRes.outcome) {
                FetchOutcome.UPDATED -> updatedCount++
                FetchOutcome.NOT_MODIFIED -> unchangedCount++
                FetchOutcome.FAILED -> failedCount++
            }
            synchronized(lock) {
                val stateMap = loadStateMapLocked(appCtx)
                val current = stateMap[id] ?: prevState
                stateMap[id] = fetchRes.nextState.copy(enabled = current.enabled)
                saveStateMapLocked(appCtx, stateMap)
            }
        }

        if (updatedCount > 0) {
            WebGuardRulePacks.invalidateAdsPackCache()
            GuardiaWebGuardVpnService.reloadPacksIfRunning(appCtx)
        }

        return mapOf(
            "supported" to true,
            "updatedCount" to updatedCount,
            "unchangedCount" to unchangedCount,
            "failedCount" to failedCount,
            "lists" to getAllListsInfo(appCtx)
        )
    }

    /**
     * Loads all enabled & downloaded online filterlists from local internal storage.
     */
    fun loadEnabledOnlineOverlay(context: Context): OnlineDomainOverlay {
        if (!isSupported()) return OnlineDomainOverlay()
        val appCtx = context.applicationContext

        val enabledIds: List<String> = synchronized(lock) {
            val stateMap = loadStateMapLocked(appCtx)
            val customSpecs = loadCustomSpecsLocked(appCtx)
            val ids = mutableListOf<String>()
            for (spec in BUILT_IN_DIRECTORY) {
                val st = stateMap[spec.id] ?: ListRuntimeState(enabled = spec.defaultEnabled)
                if (st.enabled) ids.add(spec.id)
            }
            for (custom in customSpecs) {
                val st = stateMap[custom.id] ?: ListRuntimeState(enabled = true)
                if (st.enabled) ids.add(custom.id)
            }
            ids
        }

        if (enabledIds.isEmpty()) return OnlineDomainOverlay()

        val blocked = HashSet<String>(32_768)
        val exceptions = HashSet<String>(512)
        var loadedCount = 0

        synchronized(fileIoLock) {
            for (id in enabledIds) {
                val blockFile = listDomainsFile(appCtx, id)
                if (blockFile.isFile) {
                    val added = readNormalizedFileInto(blockFile, blocked)
                    if (added > 0) loadedCount++
                }
                val allowFile = listExceptionsFile(appCtx, id)
                if (allowFile.isFile) {
                    readNormalizedFileInto(allowFile, exceptions)
                }
            }
        }

        if (exceptions.isNotEmpty()) {
            blocked.removeAll(exceptions)
        }

        return OnlineDomainOverlay(
            blockedDomains = blocked,
            exceptionDomains = exceptions,
            enabledDownloadedListCount = loadedCount
        )
    }

    internal fun validateHttpsListUrl(rawUrl: String): String? {
        val trimmed = rawUrl.trim()
        if (trimmed.isEmpty() || trimmed.length > 512) return null
        val parsed = try {
            URL(trimmed)
        } catch (_: Exception) {
            return null
        }
        if (!parsed.protocol.equals("https", ignoreCase = true)) return null
        if (!parsed.userInfo.isNullOrEmpty()) return null
        if (parsed.port != -1 && parsed.port != 443) return null
        val host = parsed.host?.trim()?.lowercase(Locale.ROOT).orEmpty()
        if (host.isEmpty() || !host.contains('.') || host == "localhost" ||
            host.endsWith(".local") || host.endsWith(".lan") || host.endsWith(".internal") ||
            host.endsWith(".localhost") || host.endsWith(".arpa")
        ) {
            return null
        }
        // Reject raw IPv4 / IPv6 literals to avoid SSRF into private LAN
        if (host.startsWith("[") || host.contains(':') || host.all { it.isDigit() || it == '.' }) {
            return null
        }
        return trimmed
    }

    internal fun isPrivateOrReservedAddress(addr: InetAddress): Boolean {
        if (addr.isLoopbackAddress ||
            addr.isSiteLocalAddress ||
            addr.isLinkLocalAddress ||
            addr.isAnyLocalAddress ||
            addr.isMulticastAddress
        ) {
            return true
        }
        val bytes = addr.address
        if (addr is Inet4Address && bytes.size == 4) {
            return isReservedIpv4Bytes(bytes, 0)
        }
        if (addr is Inet6Address && bytes.size == 16) {
            val b0 = bytes[0].toInt() and 0xFF
            // IPv6 ULA fc00::/7
            if ((b0 and 0xFE) == 0xFC) return true
            // IPv4-mapped IPv6 ::ffff:0:0/96
            var isV4Mapped = true
            for (i in 0 until 10) {
                if (bytes[i].toInt() != 0) {
                    isV4Mapped = false
                    break
                }
            }
            if (isV4Mapped &&
                (bytes[10].toInt() and 0xFF) == 0xFF &&
                (bytes[11].toInt() and 0xFF) == 0xFF
            ) {
                return isReservedIpv4Bytes(bytes, 12)
            }
        }
        return false
    }

    private fun isReservedIpv4Bytes(bytes: ByteArray, offset: Int): Boolean {
        val o0 = bytes[offset].toInt() and 0xFF
        val o1 = bytes[offset + 1].toInt() and 0xFF
        return when {
            o0 == 0 -> true // 0.0.0.0/8
            o0 == 10 -> true // 10.0.0.0/8
            o0 == 100 && o1 in 64..127 -> true // CGNAT 100.64.0.0/10
            o0 == 127 -> true // 127.0.0.0/8
            o0 == 169 && o1 == 254 -> true // Link-local 169.254.0.0/16
            o0 == 172 && o1 in 16..31 -> true // 172.16.0.0/12
            o0 == 192 && o1 == 168 -> true // 192.168.0.0/16
            o0 >= 224 -> true // Multicast / reserved
            else -> false
        }
    }

    private enum class FetchOutcome { UPDATED, NOT_MODIFIED, FAILED }

    private data class FetchResult(
        val outcome: FetchOutcome,
        val nextState: ListRuntimeState
    )

    private fun fetchAndPersistSingleList(
        context: Context,
        id: String,
        urlStr: String,
        prevState: ListRuntimeState
    ): FetchResult {
        var conn: HttpURLConnection? = null
        val now = System.currentTimeMillis()
        try {
            var currentUrlStr = validateHttpsListUrl(urlStr)
                ?: return FetchResult(
                    FetchOutcome.FAILED,
                    prevState.copy(lastError = "Invalid HTTPS list URL")
                )

            var responseCode = -1
            for (hop in 0..MAX_REDIRECT_HOPS) {
                val url = URL(currentUrlStr)
                // Guard against DNS rebinding and redirects to private/loopback/ULA/CGNAT addresses
                val resolved = InetAddress.getAllByName(url.host)
                if (resolved.isEmpty() || resolved.any { isPrivateOrReservedAddress(it) }) {
                    return FetchResult(
                        FetchOutcome.FAILED,
                        prevState.copy(lastError = "Blocked private/local address")
                    )
                }

                runCatching { conn?.disconnect() }
                conn = (url.openConnection() as HttpURLConnection).apply {
                    instanceFollowRedirects = false
                    connectTimeout = CONNECT_TIMEOUT_MS
                    readTimeout = READ_TIMEOUT_MS
                    requestMethod = "GET"
                    setRequestProperty("User-Agent", "GuardiaWebGuard/1.4 (Android; Direct)")
                    setRequestProperty("Accept", "text/plain, */*")
                    if (hop == 0 && prevState.etag.isNotEmpty() && listDomainsFile(context, id).isFile) {
                        setRequestProperty("If-None-Match", prevState.etag)
                    }
                    if (hop == 0 && prevState.lastModified.isNotEmpty() && listDomainsFile(context, id).isFile) {
                        setRequestProperty("If-Modified-Since", prevState.lastModified)
                    }
                }

                responseCode = conn.responseCode
                if (responseCode == HttpURLConnection.HTTP_MOVED_PERM ||
                    responseCode == HttpURLConnection.HTTP_MOVED_TEMP ||
                    responseCode == HttpURLConnection.HTTP_SEE_OTHER ||
                    responseCode == 307 ||
                    responseCode == 308
                ) {
                    if (hop == MAX_REDIRECT_HOPS) {
                        return FetchResult(
                            FetchOutcome.FAILED,
                            prevState.copy(lastError = "Too many redirects")
                        )
                    }
                    val location = conn.getHeaderField("Location")?.trim().orEmpty()
                    if (location.isEmpty()) {
                        return FetchResult(
                            FetchOutcome.FAILED,
                            prevState.copy(lastError = "Empty redirect target")
                        )
                    }
                    val nextResolvedUrl = try {
                        URL(url, location).toExternalForm()
                    } catch (_: Exception) {
                        return FetchResult(
                            FetchOutcome.FAILED,
                            prevState.copy(lastError = "Invalid redirect URL")
                        )
                    }
                    currentUrlStr = validateHttpsListUrl(nextResolvedUrl)
                        ?: return FetchResult(
                            FetchOutcome.FAILED,
                            prevState.copy(lastError = "Blocked redirect to non-HTTPS or private host")
                        )
                    continue
                }
                break
            }

            val activeConn = conn ?: return FetchResult(
                FetchOutcome.FAILED,
                prevState.copy(lastError = "Connection failed")
            )
            if (responseCode == HttpURLConnection.HTTP_NOT_MODIFIED) {
                return FetchResult(
                    FetchOutcome.NOT_MODIFIED,
                    prevState.copy(lastUpdatedEpochMs = now, lastError = "")
                )
            }
            if (responseCode !in 200..299) {
                return FetchResult(
                    FetchOutcome.FAILED,
                    prevState.copy(lastError = "HTTP $responseCode")
                )
            }

            val declaredLength = activeConn.contentLengthLong
            if (declaredLength > MAX_DOWNLOAD_BYTES) {
                return FetchResult(
                    FetchOutcome.FAILED,
                    prevState.copy(lastError = "Filterlist exceeds 16 MB limit")
                )
            }

            val parsed = BoundedInputStream(activeConn.inputStream, MAX_DOWNLOAD_BYTES).use { limited ->
                BufferedReader(InputStreamReader(limited, StandardCharsets.UTF_8)).use { reader ->
                    WebGuardFilterListParser.parseFilterStream(reader, maxDomains = MAX_DOMAINS_PER_LIST)
                }
            }

            if (parsed.blockedDomains.isEmpty()) {
                return FetchResult(
                    FetchOutcome.FAILED,
                    prevState.copy(lastError = "List returned 0 valid domains")
                )
            }

            synchronized(fileIoLock) {
                writeDomainsAtomically(listDomainsFile(context, id), parsed.blockedDomains)
                if (parsed.exceptionDomains.isNotEmpty()) {
                    writeDomainsAtomically(listExceptionsFile(context, id), parsed.exceptionDomains)
                } else {
                    listExceptionsFile(context, id).delete()
                }
            }

            val newEtag = activeConn.getHeaderField("ETag")?.trim().orEmpty()
            val newLastMod = activeConn.getHeaderField("Last-Modified")?.trim().orEmpty()

            Log.i(
                TAG,
                "Updated filterlist '$id': ${parsed.blockedDomains.size} blocked, " +
                    "${parsed.exceptionDomains.size} exceptions"
            )
            return FetchResult(
                FetchOutcome.UPDATED,
                prevState.copy(
                    domainCount = parsed.blockedDomains.size,
                    exceptionCount = parsed.exceptionDomains.size,
                    lastUpdatedEpochMs = now,
                    etag = newEtag,
                    lastModified = newLastMod,
                    lastError = ""
                )
            )
        } catch (e: Exception) {
            val msg = e.message?.take(90) ?: e.javaClass.simpleName
            Log.w(TAG, "Failed to update filterlist '$id': $msg")
            return FetchResult(
                FetchOutcome.FAILED,
                prevState.copy(lastError = msg)
            )
        } finally {
            runCatching { conn?.disconnect() }
        }
    }

    private fun listsDir(context: Context): File {
        val dir = File(context.filesDir, LISTS_SUBDIR)
        if (!dir.exists()) dir.mkdirs()
        return dir
    }

    private fun listDomainsFile(context: Context, id: String): File =
        File(listsDir(context), "${sanitizeId(id)}.txt")

    private fun listExceptionsFile(context: Context, id: String): File =
        File(listsDir(context), "${sanitizeId(id)}.allow.txt")

    private fun deleteListFiles(context: Context, id: String) {
        synchronized(fileIoLock) {
            runCatching { listDomainsFile(context, id).delete() }
            runCatching { listExceptionsFile(context, id).delete() }
        }
    }

    private fun sanitizeId(id: String): String =
        id.replace(Regex("[^a-zA-Z0-9_-]"), "_")

    private fun writeDomainsAtomically(target: File, domains: Set<String>) {
        val tmp = File(target.parentFile, "${target.name}.tmp")
        BufferedWriter(OutputStreamWriter(FileOutputStream(tmp), StandardCharsets.UTF_8)).use { writer ->
            for (d in domains) {
                writer.write(d)
                writer.newLine()
            }
            writer.flush()
        }
        // POSIX rename atomically replaces target without leaving a missing-file window
        if (!tmp.renameTo(target)) {
            if (target.exists()) target.delete()
            if (!tmp.renameTo(target)) {
                tmp.copyTo(target, overwrite = true)
                tmp.delete()
            }
        }
    }

    private fun readNormalizedFileInto(file: File, target: MutableSet<String>): Int {
        var count = 0
        try {
            BufferedReader(InputStreamReader(FileInputStream(file), StandardCharsets.UTF_8)).use { reader ->
                var line = reader.readLine()
                while (line != null) {
                    val trimmed = line.trim()
                    if (trimmed.isNotEmpty() && trimmed[0] != '#') {
                        target.add(trimmed)
                        count++
                    }
                    line = reader.readLine()
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Failed reading cached filterlist ${file.name}", e)
        }
        return count
    }

    private fun loadStateMapLocked(context: Context): MutableMap<String, ListRuntimeState> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_LISTS_STATE_JSON, "{}") ?: "{}"
        val out = LinkedHashMap<String, ListRuntimeState>()
        try {
            val root = JSONObject(raw)
            val keys = root.keys()
            while (keys.hasNext()) {
                val id = keys.next()
                val obj = root.optJSONObject(id) ?: continue
                out[id] = ListRuntimeState(
                    enabled = obj.optBoolean("enabled", false),
                    domainCount = obj.optInt("domainCount", 0),
                    exceptionCount = obj.optInt("exceptionCount", 0),
                    lastUpdatedEpochMs = obj.optLong("lastUpdatedEpochMs", 0L),
                    etag = obj.optString("etag", ""),
                    lastModified = obj.optString("lastModified", ""),
                    lastError = obj.optString("lastError", "")
                )
            }
        } catch (_: Exception) {
            // Return empty map on corrupted prefs
        }
        return out
    }

    private fun saveStateMapLocked(context: Context, map: Map<String, ListRuntimeState>) {
        val root = JSONObject()
        for ((id, st) in map) {
            val obj = JSONObject().apply {
                put("enabled", st.enabled)
                put("domainCount", st.domainCount)
                put("exceptionCount", st.exceptionCount)
                put("lastUpdatedEpochMs", st.lastUpdatedEpochMs)
                put("etag", st.etag)
                put("lastModified", st.lastModified)
                put("lastError", st.lastError)
            }
            root.put(id, obj)
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_LISTS_STATE_JSON, root.toString())
            .apply()
    }

    private fun loadCustomSpecsLocked(context: Context): List<CustomListSpec> {
        val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val raw = prefs.getString(KEY_CUSTOM_LISTS_JSON, "[]") ?: "[]"
        val out = mutableListOf<CustomListSpec>()
        try {
            val arr = JSONArray(raw)
            for (i in 0 until arr.length()) {
                val obj = arr.optJSONObject(i) ?: continue
                val id = obj.optString("id", "").trim()
                val name = obj.optString("name", "").trim()
                val url = obj.optString("url", "").trim()
                if (id.isNotEmpty() && url.isNotEmpty()) {
                    out.add(CustomListSpec(id, name.ifEmpty { "Custom List" }, url))
                }
            }
        } catch (_: Exception) {
            // Ignore
        }
        return out
    }

    private fun saveCustomSpecsLocked(context: Context, list: List<CustomListSpec>) {
        val arr = JSONArray()
        for (item in list) {
            arr.put(
                JSONObject().apply {
                    put("id", item.id)
                    put("name", item.name)
                    put("url", item.url)
                }
            )
        }
        context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            .edit()
            .putString(KEY_CUSTOM_LISTS_JSON, arr.toString())
            .apply()
    }

    private class BoundedInputStream(
        private val delegate: InputStream,
        private val maxBytes: Long
    ) : InputStream() {
        private var bytesRead = 0L

        override fun read(): Int {
            val b = delegate.read()
            if (b < 0) return -1
            bytesRead++
            if (bytesRead > maxBytes) {
                throw IOException("Filterlist exceeds 16 MB limit")
            }
            return b
        }

        override fun read(b: ByteArray, off: Int, len: Int): Int {
            if (len <= 0) return 0
            val remaining = maxBytes - bytesRead
            val toRead = minOf(len.toLong(), remaining + 1L).toInt().coerceAtLeast(1)
            val n = delegate.read(b, off, toRead)
            if (n <= 0) return n
            bytesRead += n
            if (bytesRead > maxBytes) {
                throw IOException("Filterlist exceeds 16 MB limit")
            }
            return n
        }

        override fun close() = delegate.close()
    }
}
