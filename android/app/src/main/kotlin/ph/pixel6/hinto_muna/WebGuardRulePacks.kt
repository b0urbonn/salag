package ph.pixel6.hinto_muna

import android.content.Context
import android.util.Log
import java.io.BufferedReader
import java.io.InputStreamReader
import java.nio.charset.StandardCharsets
import java.util.Locale

/**
 * Lazy-loaded, reloadable offline + online DNS rule packs for Guardia Web Guard.
 *
 * Uses O(labels) suffix-walk HashSet lookups (typically 2-4 hash probes per query)
 * regardless of pack size (from 140 OEM rules up to 300,000+ community ad/tracker roots).
 *
 * Play vs Direct flavor isolation:
 * - `autoinstall.txt` & `malvertising.txt` live in `src/main/assets/web_guard/` (Play + Direct)
 * - `ads_full.txt` AND zero-server online filterlists (`WebGuardFilterListManager`)
 *   are guarded by [BuildConfig.ENABLE_FULL_ADBLOCK] so the Play Store `.aab`
 *   physically contains zero general ad-network blocking rules.
 */
object WebGuardRulePacks {
    private const val TAG = "WebGuardRulePacks"

    private const val ASSET_AUTOINSTALL = "web_guard/autoinstall.txt"
    private const val ASSET_MALVERTISING = "web_guard/malvertising.txt"
    private const val ASSET_ADS_FULL = "web_guard/ads_full.txt"

    data class PackBundle(
        val autoInstallDomains: Set<String> = emptySet(),
        val malvertisingDomains: Set<String> = emptySet(),
        val adsFullDomains: Set<String> = emptySet(),
        val adsExceptionDomains: Set<String> = emptySet()
    ) {
        companion object {
            val EMPTY = PackBundle()
        }
    }

    private data class CachedAdsPack(
        val blockedDomains: Set<String>,
        val exceptionDomains: Set<String>,
        val onlineListCount: Int
    )

    private val loadLock = Any()

    @Volatile
    private var cachedAutoInstall: Set<String>? = null

    @Volatile
    private var cachedMalvertising: Set<String>? = null

    @Volatile
    private var cachedBundledAdsBaseline: Set<String>? = null

    @Volatile
    private var cachedMergedAds: CachedAdsPack? = null

    val isFullAdBlockSupported: Boolean
        get() = BuildConfig.ENABLE_FULL_ADBLOCK

    val distributionChannel: String
        get() = BuildConfig.DISTRIBUTION_CHANNEL

    fun invalidateAdsPackCache() {
        synchronized(loadLock) {
            cachedMergedAds = null
        }
    }

    fun loadForConfig(
        context: Context,
        needAutoInstall: Boolean,
        needMalvertising: Boolean,
        needAdsFull: Boolean
    ): PackBundle {
        val autoSet = if (needAutoInstall) getAutoInstallDomains(context) else emptySet()
        val malSet = if (needMalvertising) getMalvertisingDomains(context) else emptySet()
        val adsPack = if (needAdsFull && isFullAdBlockSupported) {
            getMergedAdsPack(context)
        } else {
            null
        }
        return PackBundle(
            autoInstallDomains = autoSet,
            malvertisingDomains = malSet,
            adsFullDomains = adsPack?.blockedDomains ?: emptySet(),
            adsExceptionDomains = adsPack?.exceptionDomains ?: emptySet()
        )
    }

    fun getPackCounts(context: Context): Map<String, Int> {
        val auto = getAutoInstallDomains(context).size
        val mal = getMalvertisingDomains(context).size
        val adsPack = if (isFullAdBlockSupported) getMergedAdsPack(context) else null
        return mapOf(
            "autoInstallCount" to auto,
            "malvertisingCount" to mal,
            "adsFullCount" to (adsPack?.blockedDomains?.size ?: 0),
            "onlineFilterListCount" to (adsPack?.onlineListCount ?: 0)
        )
    }

    fun getAutoInstallDomains(context: Context): Set<String> {
        cachedAutoInstall?.let { return it }
        synchronized(loadLock) {
            cachedAutoInstall?.let { return it }
            val loaded = readAssetDomainSet(context, ASSET_AUTOINSTALL, expectedCapacity = 256)
            cachedAutoInstall = loaded
            return loaded
        }
    }

    fun getMalvertisingDomains(context: Context): Set<String> {
        cachedMalvertising?.let { return it }
        synchronized(loadLock) {
            cachedMalvertising?.let { return it }
            val loaded = readAssetDomainSet(context, ASSET_MALVERTISING, expectedCapacity = 512)
            cachedMalvertising = loaded
            return loaded
        }
    }

    fun getAdsFullDomains(context: Context): Set<String> {
        if (!isFullAdBlockSupported) return emptySet()
        return getMergedAdsPack(context).blockedDomains
    }

    private fun getMergedAdsPack(context: Context): CachedAdsPack {
        cachedMergedAds?.let { return it }
        synchronized(loadLock) {
            cachedMergedAds?.let { return it }
            val baseline = cachedBundledAdsBaseline ?: readAssetDomainSet(
                context,
                ASSET_ADS_FULL,
                expectedCapacity = 36_000
            ).also { cachedBundledAdsBaseline = it }

            val overlay = WebGuardFilterListManager.loadEnabledOnlineOverlay(context)
            val merged = if (overlay.blockedDomains.isEmpty() && overlay.exceptionDomains.isEmpty()) {
                CachedAdsPack(
                    blockedDomains = baseline,
                    exceptionDomains = emptySet(),
                    onlineListCount = 0
                )
            } else {
                val combined = HashSet<String>(baseline.size + overlay.blockedDomains.size)
                combined.addAll(baseline)
                combined.addAll(overlay.blockedDomains)
                if (overlay.exceptionDomains.isNotEmpty()) {
                    combined.removeAll(overlay.exceptionDomains)
                }
                CachedAdsPack(
                    blockedDomains = combined,
                    exceptionDomains = overlay.exceptionDomains,
                    onlineListCount = overlay.enabledDownloadedListCount
                )
            }
            cachedMergedAds = merged
            return merged
        }
    }

    /**
     * O(labels) suffix-walk matcher against a pre-normalized lowercase domain [Set].
     * Matches exact host (`qname == rule`) or any subdomain (`qname.endsWith(".$rule")`).
     */
    fun matchesSuffix(qname: String, normalizedDomainSet: Set<String>): Boolean {
        if (normalizedDomainSet.isEmpty() || qname.isEmpty()) return false
        if (qname in normalizedDomainSet) return true
        var dotIdx = qname.indexOf('.')
        while (dotIdx >= 0 && dotIdx + 1 < qname.length) {
            if (qname.substring(dotIdx + 1) in normalizedDomainSet) return true
            dotIdx = qname.indexOf('.', dotIdx + 1)
        }
        return false
    }

    /**
     * Produces a human-friendly vendor/source tag for the local Blocked Log so
     * users can immediately identify what caused an auto-install or pop-up ad.
     */
    fun resolveVendorTag(domain: String, reason: String): String {
        val d = domain.trim().lowercase(Locale.ROOT)
        return when (reason) {
            GuardiaWebGuardVpnService.REASON_AUTO_INSTALL -> when {
                d.contains("digitalturbine") || d.contains("dtignite") ||
                    d.contains("dti-cdn") || d.contains("logiagroup") ||
                    d.contains("appnext") -> "Digital Turbine Auto-Installer"
                d.contains("ironsrc") || d.contains("supersonicads") ||
                    d.contains("ssacdn") -> "ironSource AppCloud"
                d.contains("transsion") || d.contains("palmstore") ||
                    d.contains("palmplaystore") || d.contains("ahagames") ||
                    d.contains("shalltry") || d.contains("phoenixbrowser") ->
                    "Transsion / Palm Store Push"
                d.contains("xiaomi") || d.contains("miui") || d.contains("avlyun") ||
                    d == "ad.mi.com" -> "Xiaomi MSA / System Ads"
                d.contains("oppomobile") || d.contains("heytap") ||
                    d.contains("coloros") -> "Oppo / Realme HeyTap Ads"
                d.contains("vivo") -> "Vivo System Ad Push"
                d.contains("samsung") || d.contains("glance") -> "Samsung / Glance Ads"
                d.contains("airpush") || d.contains("startapp") ||
                    d.contains("batmobi") || d.contains("leadbolt") ||
                    d.contains("revmob") || d.contains("mobfox") -> "Adware Push SDK"
                d.contains("ushareit") || d.contains("ucweb") ||
                    d.contains("uc.cn") || d.contains("cheetah") ||
                    d.contains("cleanmaster") || d.contains("apus") -> "Bloatware Ad Push"
                else -> "OEM Auto-Installer / Bloat"
            }

            GuardiaWebGuardVpnService.REASON_MALVERTISING -> when {
                d.contains("coinhive") || d.contains("coin-hive") ||
                    d.contains("cryptoloot") || d.contains("crypto-loot") ||
                    d.contains("miner") || d.contains("authedmine") ||
                    d.contains("jsecoin") || d.contains("coinimp") -> "Browser Cryptojacker"
                d.contains("propeller") || d.contains("monetag") ||
                    d.contains("propu.sh") -> "PropellerAds Pop-Under"
                d.contains("popads") || d.contains("popcash") ||
                    d.contains("popmyads") -> "Pop-Under Ad Network"
                d.contains("adsterra") || d.contains("highrevenuegate") ||
                    d.contains("effectivegatecpm") || d.contains("profitablegatecpm") ->
                    "Adsterra Redirector"
                d.contains("exoclick") || d.contains("exosrv") ||
                    d.contains("magsrv") || d.contains("realsrv") ||
                    d.contains("exdynsrv") -> "ExoClick Pop-Up Network"
                d.contains("clickadu") || d.contains("hilltopads") ||
                    d.contains("admaven") || d.contains("adcash") ||
                    d.contains("galaksion") || d.contains("zeropark") -> "Redirect / Pop-Up Adware"
                d.contains("push") || d.contains("notix") ||
                    d.contains("evadav") || d.contains("rollerads") -> "Push-Spam Ad Server"
                else -> "Malvertising / Scam Redirect"
            }

            GuardiaWebGuardVpnService.REASON_AD_TRACKER -> when {
                d.contains("doubleclick") || d.contains("googlesyndication") ||
                    d.contains("googleadservices") || d.contains("admob") ||
                    d.contains("adservice.google") || d.contains("adtrafficquality.google") ||
                    d.contains("fundingchoicesmessages") || d.contains("imasdk.googleapis") ->
                    "Google Ads / AdMob"
                d.contains("applovin") || d.contains("applvn") -> "AppLovin In-App Ads"
                d.contains("unityads") || d.contains("unity3d") -> "Unity In-App Ads"
                d.contains("pangle") || d.contains("tiktok") || d.contains("pglstatp") ->
                    "Pangle / TikTok Ads"
                d.contains("mintegral") || d.contains("rayjump") -> "Mintegral In-App Ads"
                d.contains("vungle") || d.contains("liftoff") -> "Vungle / Liftoff Ads"
                d.contains("inmobi") || d.contains("bigo") || d.contains("moloco") ->
                    "Mobile Ad SDK"
                d.contains("taboola") || d.contains("outbrain") || d.contains("mgid") ||
                    d.contains("innity") -> "Clickbait Native Ads"
                d.contains("facebook") || d.contains("criteo") ||
                    d.contains("amazon-adsystem") -> "Cross-Site Ad Network"
                d.contains("shopee") || d.contains("lazada") || d.contains("grab") ->
                    "E-Commerce Ad Tracker"
                d.contains("adjust") || d.contains("appsflyer") ||
                    d.contains("branch") || d.contains("mixpanel") ||
                    d.contains("amplitude") || d.contains("hotjar") ||
                    d.contains("google-analytics") || d.contains("app-measurement") ||
                    d.contains("doubleverify") ->
                    "Cross-App Tracker"
                else -> "Website / In-App Ad"
            }

            GuardiaWebGuardVpnService.REASON_GAMBLING -> "Illegal Gambling / Scatter"
            GuardiaWebGuardVpnService.REASON_SCAM_DGA -> "Scam / Burner Domain"
            GuardiaWebGuardVpnService.REASON_FOCUS -> "Focus Blocker"
            else -> "Custom Blocked Site"
        }
    }

    private fun readAssetDomainSet(
        context: Context,
        assetPath: String,
        expectedCapacity: Int
    ): Set<String> {
        val set = HashSet<String>(expectedCapacity)
        try {
            context.applicationContext.assets.open(assetPath).use { stream ->
                BufferedReader(InputStreamReader(stream, StandardCharsets.UTF_8)).use { reader ->
                    var line = reader.readLine()
                    while (line != null) {
                        val trimmed = line.trim()
                        if (trimmed.isNotEmpty() && trimmed[0] != '#') {
                            set.add(trimmed.lowercase(Locale.ROOT))
                        }
                        line = reader.readLine()
                    }
                }
            }
        } catch (e: Exception) {
            Log.w(TAG, "Asset pack $assetPath unavailable (${e.javaClass.simpleName})")
        }
        return set
    }
}
