package ph.pixel6.hinto_muna

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.content.pm.ServiceInfo
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.net.VpnService
import android.os.Build
import android.os.ParcelFileDescriptor
import android.util.Log
import androidx.core.app.NotificationCompat
import androidx.core.content.ContextCompat
import org.json.JSONArray
import org.json.JSONObject
import java.io.FileInputStream
import java.io.FileOutputStream
import java.io.IOException
import java.lang.ref.WeakReference
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.nio.charset.StandardCharsets
import java.text.SimpleDateFormat
import java.util.Date
import java.util.Locale
import java.util.concurrent.ArrayBlockingQueue
import java.util.concurrent.ExecutorService
import java.util.concurrent.ThreadFactory
import java.util.concurrent.ThreadPoolExecutor
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicBoolean
import java.util.concurrent.atomic.AtomicInteger
import java.util.concurrent.atomic.AtomicLong

/**
 * Local on-device DNS-only [VpnService] powering Guardia Web Guard.
 *
 * Routes ONLY local virtual DNS server addresses (`10.111.222.2/32` and
 * `fd00:111:222::2/128`) into a local TUN interface so regular TCP/HTTPS
 * traffic stays directly on Wi-Fi/cellular with zero remote VPN server,
 * zero browsing slowdown, and minimal battery impact.
 */
class GuardiaWebGuardVpnService : VpnService() {

    data class ConfigSnapshot(
        val customDomains: Set<String> = emptySet(),
        val gamblingDomains: Set<String> = emptySet(),
        val focusDomains: Set<String> = emptySet(),
        val allowlistDomains: Set<String> = emptySet(),
        val blockGamblingPack: Boolean = true,
        val blockScamDgaPack: Boolean = true,
        val blockAutoInstallPack: Boolean = true,
        val blockMalvertisingPack: Boolean = true,
        val blockAdsTrackersPack: Boolean = false,
        val pauseUntilEpochMs: Long = 0L,
        val packBundle: WebGuardRulePacks.PackBundle = WebGuardRulePacks.PackBundle.EMPTY
    ) {
        internal val normalizedCustom: Set<String> by lazy { normalizeDomainSet(customDomains) }
        internal val normalizedGambling: Set<String> by lazy { normalizeDomainSet(gamblingDomains) }
        internal val normalizedFocus: Set<String> by lazy { normalizeDomainSet(focusDomains) }
        internal val normalizedAllowlist: Set<String> by lazy { normalizeDomainSet(allowlistDomains) }

        val activeRuleCount: Int
            get() {
                val explicitDomains = HashSet<String>(
                    normalizedCustom.size + normalizedFocus.size +
                        if (blockGamblingPack) normalizedGambling.size else 0
                )
                explicitDomains.addAll(normalizedCustom)
                explicitDomains.addAll(normalizedFocus)
                if (blockGamblingPack) {
                    explicitDomains.addAll(normalizedGambling)
                }
                var total = explicitDomains.size
                if (blockGamblingPack) {
                    total += GAMBLING_HOST_TOKENS.size
                }
                if (blockScamDgaPack) {
                    total += ABUSE_SCAM_TLDS.size + 2 // PH brand-spoof + DGA gibberish shields
                }
                if (blockAutoInstallPack) {
                    total += packBundle.autoInstallDomains.size
                }
                if (blockMalvertisingPack) {
                    total += packBundle.malvertisingDomains.size
                }
                if (blockAdsTrackersPack) {
                    total += packBundle.adsFullDomains.size
                }
                return total
            }

        private fun normalizeDomainSet(raw: Set<String>): Set<String> {
            if (raw.isEmpty()) return emptySet()
            val out = HashSet<String>(raw.size)
            for (item in raw) {
                val clean = item.trim().lowercase(Locale.ROOT).trimEnd('.')
                if (clean.isNotEmpty()) out.add(clean)
            }
            return out
        }
    }

    internal data class ParsedDnsQuestion(
        val qname: String,
        val questionEndOffset: Int,
        val qtype: Int = DNS_QTYPE_A,
        val qclass: Int = DNS_QCLASS_IN
    )

    companion object {
        private const val TAG = "GuardiaWebGuardVpn"

        const val PREFS_NAME = "guardia_web_guard_prefs"
        const val KEY_CUSTOM_DOMAINS = "custom_domains"
        const val KEY_GAMBLING_DOMAINS = "gambling_domains"
        const val KEY_FOCUS_DOMAINS = "focus_domains"
        const val KEY_ALLOWLIST_DOMAINS = "allowlist_domains"
        const val KEY_BLOCK_GAMBLING_PACK = "block_gambling_pack"
        const val KEY_BLOCK_SCAM_DGA_PACK = "block_scam_dga_pack"
        const val KEY_BLOCK_AUTOINSTALL_PACK = "block_autoinstall_pack"
        const val KEY_BLOCK_MALVERTISING_PACK = "block_malvertising_pack"
        const val KEY_BLOCK_ADS_TRACKERS_PACK = "block_ads_trackers_pack"
        const val KEY_PAUSE_UNTIL_MS = "pause_until_epoch_ms"
        const val KEY_LOGS_JSON = "blocked_logs_json"
        const val KEY_BLOCKED_COUNT = "blocked_count"

        const val ACTION_START = "ph.pixel6.hinto_muna.ACTION_START_WEB_GUARD"
        const val ACTION_STOP = "ph.pixel6.hinto_muna.ACTION_STOP_WEB_GUARD"
        const val ACTION_RELOAD = "ph.pixel6.hinto_muna.ACTION_RELOAD_WEB_GUARD"
        const val ACTION_PAUSE_10M = "ph.pixel6.hinto_muna.ACTION_PAUSE_10M_WEB_GUARD"
        const val ACTION_RESUME = "ph.pixel6.hinto_muna.ACTION_RESUME_WEB_GUARD"

        private const val CHANNEL_ID = "guardia_web_guard"
        private const val NOTIFICATION_ID = 7402
        private const val REQ_CODE_OPEN_APP = 200
        private const val REQ_CODE_STOP_SERVICE = 201
        private const val REQ_CODE_PAUSE_SERVICE = 202
        private const val REQ_CODE_RESUME_SERVICE = 203

        private const val VPN_MTU = 1500
        private const val VPN_IPV4_ADDRESS = "10.111.222.1"
        private const val VPN_IPV4_DNS = "10.111.222.2"
        private const val VPN_IPV6_ADDRESS = "fd00:111:222::1"
        private const val VPN_IPV6_DNS = "fd00:111:222::2"

        private const val IP_PROTO_UDP = 17
        private const val DNS_PORT = 53
        internal const val DNS_QTYPE_A = 1
        internal const val DNS_QTYPE_AAAA = 28
        internal const val DNS_QTYPE_HTTPS = 65
        internal const val DNS_QCLASS_IN = 1
        private const val SINKHOLE_TTL_SECONDS = 60
        private const val CANARY_TTL_SECONDS = 5
        internal const val CANARY_DOMAIN = "check.guardia-shield.internal"
        private val CANARY_IPV4 = byteArrayOf(10, 111, 222.toByte(), 99)

        private const val UPSTREAM_TIMEOUT_MS = 2500
        private const val UPSTREAM_WORKERS = 4
        private const val UPSTREAM_QUEUE_CAPACITY = 128

        private const val MAX_LOGS = 100
        private const val DEDUP_WINDOW_MS = 2000L
        private const val COUNTER_FLUSH_INTERVAL_MS = 5000L

        const val REASON_CUSTOM = "custom"
        const val REASON_FOCUS = "focus"
        const val REASON_GAMBLING = "gambling"
        const val REASON_SCAM_DGA = "scam_dga"
        const val REASON_AUTO_INSTALL = "auto_install"
        const val REASON_MALVERTISING = "malvertising"
        const val REASON_AD_TRACKER = "ad_tracker"

        private val UPSTREAM_DNS_SERVERS: List<InetAddress> = listOf(
            InetAddress.getByAddress(byteArrayOf(1, 1, 1, 1)),
            InetAddress.getByAddress(byteArrayOf(8, 8, 8, 8))
        )

        private val IPV4_LITERAL_REGEX = Regex("""^\d{1,3}(\.\d{1,3}){3}$""")
        private val TOKEN_SPLIT_REGEX = Regex("""[-_0-9]+""")

        private val TWO_PART_PUBLIC_SUFFIX_SECOND_LEVELS = setOf(
            "com", "co", "gov", "org", "net", "edu", "ac", "ne", "or", "mil"
        )

        private val VOWELS_WITH_Y = setOf('a', 'e', 'i', 'o', 'u', 'y')

        private val GAMBLING_HOST_TOKENS = listOf(
            "scatter", "jili", "sabong", "esabong", "e-sabong", "pogo", "casino",
            "bet88", "slot88", "slots", "superace", "bingoplus", "arenaplus",
            "okbet", "1xbet", "22bet", "melbet", "colorgame", "color-game",
            "taya777", "panalo", "swerte", "lucky99", "playtime", "jilibet",
            "jiliko", "jilino1", "jlslot", "fc178", "phlwin", "phdream",
            "phbet", "phjoy", "phslot", "phwin"
        )

        private val ABUSE_SCAM_TLDS = setOf(
            "tk", "ml", "ga", "cf", "gq", "cfd", "sbs", "icu", "bet", "casino"
        )

        // Distinctive PH brand names safe for direct substring matching on non-official hosts
        private val DISTINCTIVE_PH_BRANDS = listOf(
            "gcash", "paymaya", "metrobank", "landbank", "unionbank",
            "easytrip", "autosweep", "etravel", "pagibig", "philhealth", "phlpost"
        )

        // Shorter / common-word PH brand tokens matched at segment or prefix/suffix boundaries
        private val BOUNDARY_PH_BRANDS = listOf(
            "maya", "bdo", "bpi", "rcbc", "lto", "sss", "bir", "dti",
            "lbc", "jnt", "smart", "globe", "pldt"
        )

        private val SPOOF_LURE_TOKENS = listOf(
            "verify", "login", "secure", "kyc", "claim", "reward", "bonus",
            "promo", "update", "unlock", "suspend", "freeze", "refund",
            "toll", "fine", "fee", "free", "helpdesk", "support", "wallet"
        )

        private val SHORT_LURE_TOKENS = setOf("kyc", "toll", "fine", "fee", "free")

        // Legitimate core OS/browser/CDN/shortener/official PH domains that heuristic shields
        // must never false-positive on (explicit user custom/focus/gambling rules still apply).
        private val SAFE_HEURISTIC_DOMAINS = setOf(
            // Core OS, DNS, Connectivity & Big Tech infrastructure
            "google.com", "googleapis.com", "gstatic.com", "googleusercontent.com",
            "googlevideo.com", "gvt1.com", "gvt2.com", "1e100.net", "ggpht.com",
            "dns.google", "android.com", "youtu.be", "youtube.com", "ytimg.com",
            "apple.com", "icloud.com", "mzstatic.com", "cdn-apple.com", "aaplimg.com",
            "microsoft.com", "live.com", "office.com", "office365.com", "windows.net",
            "windowsupdate.com", "msftncsi.com", "msftconnecttest.com", "azure.com",
            "azureedge.net", "msecnd.net",
            "cloudflare.com", "cloudflare.net", "cloudflare-dns.com", "cloudflaressl.com",
            "cloudflareinsights.com",
            "github.com", "githubusercontent.com", "githubassets.com",
            "w3.org", "cdn77.com", "cdn77.org",
            // Major CDNs, clouds, certificate authorities & shorteners
            "cloudfront.net", "amazonaws.com", "akamai.net", "akamaiedge.net",
            "akamaihd.net", "akamaized.net", "edgekey.net", "edgesuite.net",
            "fastly.net", "fastlylb.net", "jsdelivr.net", "unpkg.com",
            "letsencrypt.org", "digicert.com", "sectigo.com", "globalsign.com",
            "fbcdn.net", "fbsbx.com", "facebook.com", "instagram.com", "cdninstagram.com",
            "meta.com", "whatsapp.com", "whatsapp.net", "messenger.com",
            "tiktok.com", "tiktokcdn.com", "byteoversea.com",
            "x.com", "twitter.com", "twimg.com", "reddit.com", "redd.it",
            "wikipedia.org", "wikimedia.org", "linkedin.com", "zoom.us",
            "netflix.com", "nflxvideo.net", "spotify.com", "scdn.co",
            "amazon.com", "dhl.com", "fedex.com", "ups.com",
            "bit.ly", "t.co", "tinyurl.com", "goo.gl", "g.co", "amzn.to",
            "ow.ly", "rebrand.ly", "linktr.ee", "is.gd", "rb.gy", "v.gd",
            "s.id", "wa.me", "t.me", "cutt.ly", "buff.ly", "shorturl.at",
            // Official Philippine banks, e-wallets, telcos, couriers & gov agencies
            "gcash.com", "maya.ph", "paymaya.com", "bdo.com.ph", "bpi.com.ph",
            "metrobank.com.ph", "landbank.com", "unionbankph.com", "rcbc.com",
            "securitybank.com", "pnb.com.ph", "chinabank.ph", "eastwestbanker.com",
            "psbank.com.ph", "seabank.ph", "gotyme.com.ph", "cimbbank.com.ph",
            "tonikbank.com", "aub.com.ph", "bankcom.com.ph", "coins.ph",
            "lbcexpress.com", "jtexpress.ph", "phlpost.gov.ph", "flashexpress.ph",
            "ninjavan.co", "shopee.ph", "lazada.com.ph",
            "globe.com.ph", "smart.com.ph", "dito.ph", "pldthome.com", "convergeict.com",
            "meralco.com.ph", "mayniladwater.com.ph", "manilawater.com",
            "easytrip.ph", "autosweeprfid.com", "etravel.gov.ph",
            "sss.gov.ph", "pagibigfund.gov.ph", "philhealth.gov.ph",
            "lto.gov.ph", "bir.gov.ph", "dti.gov.ph", "dswd.gov.ph",
            "pcso.gov.ph", "nbi.gov.ph", "comelec.gov.ph", "gov.ph",
            "sec.gov.ph", "bsp.gov.ph", "ntc.gov.ph", "cicc.gov.ph",
            "mmda.gov.ph", "dfa.gov.ph", "passport.gov.ph", "philsys.gov.ph",
            "egov.gov.ph", "pagcor.ph", "npc.gov.ph", "pnp.gov.ph",
            // Anti-breakage PH payment gateways, captchas & auth infrastructure
            "paymongo.com", "dragonpay.ph", "xendit.co", "pesopay.com",
            "paynamics.net", "instapay.org.ph",
            "hcaptcha.com", "recaptcha.net", "challenges.cloudflare.com",
            "fcm.googleapis.com", "mtalk.google.com", "play.googleapis.com",
            "accounts.google.com", "auth0.com", "okta.com",
            "grab.com", "foodpanda.ph", "angkas.com",
            "huggingface.co", "vercel.app"
        )

        private val serviceRunning = AtomicBoolean(false)
        private val ipIdCounter = AtomicInteger(1)
        private val logLock = Any()
        private val lastLoggedAtByDomain = HashMap<String, Long>()
        private val inMemoryBlockedCount = AtomicLong(-1L)
        private val lastCountFlushMs = AtomicLong(0L)

        @Volatile
        private var currentConfig: ConfigSnapshot? = null

        @Volatile
        private var activeInstance: WeakReference<GuardiaWebGuardVpnService>? = null

        fun isServiceRunning(): Boolean = serviceRunning.get()

        fun start(context: Context): Boolean {
            return try {
                val appCtx = context.applicationContext
                serviceRunning.set(true)
                val intent = Intent(appCtx, GuardiaWebGuardVpnService::class.java)
                    .setAction(ACTION_START)
                ContextCompat.startForegroundService(appCtx, intent)
                true
            } catch (e: Exception) {
                Log.e(TAG, "Failed to start GuardiaWebGuardVpnService", e)
                serviceRunning.set(false)
                false
            }
        }

        fun stop(context: Context) {
            val appCtx = context.applicationContext
            val wasRunning = serviceRunning.getAndSet(false)
            val inst = activeInstance?.get()
            if (inst != null) {
                inst.stopVpnAndSelf()
            }
            if (wasRunning || inst != null) {
                val stopIntent = Intent(appCtx, GuardiaWebGuardVpnService::class.java)
                    .setAction(ACTION_STOP)
                runCatching { appCtx.startService(stopIntent) }
            }
            runCatching {
                appCtx.stopService(Intent(appCtx, GuardiaWebGuardVpnService::class.java))
            }
        }

        fun getStatusMap(context: Context): Map<String, Any> {
            val appCtx = context.applicationContext
            val vpnGranted = try {
                VpnService.prepare(appCtx) == null
            } catch (_: Exception) {
                false
            }
            val config = loadConfig(appCtx)
            flushBlockedCountIfNeeded(appCtx, force = true)
            val blockedCount = getBlockedCount(appCtx)
            val now = System.currentTimeMillis()
            val isPaused = config.pauseUntilEpochMs > now
            val packCounts = WebGuardRulePacks.getPackCounts(appCtx)
            return mapOf(
                "isRunning" to isServiceRunning(),
                "vpnPermissionGranted" to vpnGranted,
                "blockedCount" to blockedCount,
                "activeRuleCount" to config.activeRuleCount,
                "isPaused" to isPaused,
                "pauseUntilEpochMs" to if (isPaused) config.pauseUntilEpochMs else 0L,
                "fullAdBlockAvailable" to WebGuardRulePacks.isFullAdBlockSupported,
                "distributionChannel" to WebGuardRulePacks.distributionChannel,
                "supportUrl" to BuildConfig.SUPPORT_URL,
                "autoInstallRuleCount" to (packCounts["autoInstallCount"] ?: 0),
                "malvertisingRuleCount" to (packCounts["malvertisingCount"] ?: 0),
                "adsFullRuleCount" to (packCounts["adsFullCount"] ?: 0)
            )
        }

        fun setPauseDuration(context: Context, durationMinutes: Int): Map<String, Any> {
            val appCtx = context.applicationContext
            val pauseUntil = if (durationMinutes > 0) {
                System.currentTimeMillis() + durationMinutes.coerceAtMost(240) * 60_000L
            } else {
                0L
            }
            val prefs = appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            prefs.edit().putLong(KEY_PAUSE_UNTIL_MS, pauseUntil).apply()

            val updated = loadConfig(appCtx).copy(pauseUntilEpochMs = pauseUntil)
            currentConfig = updated
            val runningInst = activeInstance?.get()
            if (runningInst != null && serviceRunning.get()) {
                runningInst.applyConfigUpdate(updated)
            }
            return getStatusMap(appCtx)
        }

        fun runDnsSelfTest(context: Context): Map<String, Any> {
            val appCtx = context.applicationContext
            val config = loadConfig(appCtx)
            val running = isServiceRunning()
            val inst = activeInstance?.get()
            val tunLive = running && inst != null && inst.hasActiveTun()
            val now = System.currentTimeMillis()
            val isPaused = config.pauseUntilEpochMs > now

            var privateDnsActive = false
            var privateDnsHost = ""
            var hasInternet = false
            var vpnTransportActive = false

            try {
                val cm = appCtx.getSystemService(ConnectivityManager::class.java)
                if (cm != null) {
                    val networks = cm.allNetworks
                    for (net in networks) {
                        val caps = cm.getNetworkCapabilities(net) ?: continue
                        if (caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)) {
                            vpnTransportActive = true
                        }
                        if (caps.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) &&
                            !caps.hasTransport(NetworkCapabilities.TRANSPORT_VPN)
                        ) {
                            hasInternet = true
                            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                                val lp = cm.getLinkProperties(net)
                                if (lp != null && lp.isPrivateDnsActive) {
                                    val host = lp.privateDnsServerName?.trim().orEmpty()
                                    // Strict Private DNS hostname (DoT) bypasses local UDP/53 VPN DNS
                                    if (host.isNotEmpty()) {
                                        privateDnsActive = true
                                        privateDnsHost = host
                                    }
                                }
                            }
                        }
                    }
                    // Fallback check on default activeNetwork if loop didn't catch non-VPN internet
                    val activeNet = cm.activeNetwork
                    if (activeNet != null && !hasInternet) {
                        val caps = cm.getNetworkCapabilities(activeNet)
                        hasInternet = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true
                    }
                }
            } catch (e: Exception) {
                Log.w(TAG, "Connectivity inspection during DNS self-test failed", e)
            }

            val status = when {
                !running || !tunLive -> "vpn_off"
                isPaused -> "paused"
                privateDnsActive -> "private_dns_bypass"
                !hasInternet -> "offline"
                else -> "active"
            }
            val intercepted = status == "active" && (vpnTransportActive || tunLive)

            return mapOf(
                "status" to status,
                "intercepted" to intercepted,
                "privateDnsActive" to privateDnsActive,
                "privateDnsHost" to privateDnsHost,
                "isPaused" to isPaused,
                "activeRuleCount" to config.activeRuleCount
            )
        }

        fun saveConfig(
            context: Context,
            customDomains: Collection<String>,
            gamblingDomains: Collection<String>,
            focusDomains: Collection<String>,
            allowlistDomains: Collection<String>,
            blockGamblingPack: Boolean,
            blockScamDgaPack: Boolean,
            blockAutoInstallPack: Boolean = true,
            blockMalvertisingPack: Boolean = true,
            blockAdsTrackersPack: Boolean = WebGuardRulePacks.isFullAdBlockSupported,
            pauseUntilEpochMs: Long? = null
        ) {
            val appCtx = context.applicationContext
            val normCustom = customDomains.mapNotNull(::normalizeRuleDomain).toSet()
            val normGambling = gamblingDomains.mapNotNull(::normalizeRuleDomain).toSet()
            val normFocus = focusDomains.mapNotNull(::normalizeRuleDomain).toSet()
            val normAllowlist = allowlistDomains.mapNotNull(::normalizeRuleDomain).toSet()

            val effectiveAdsPack = blockAdsTrackersPack && WebGuardRulePacks.isFullAdBlockSupported
            val prefs = appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val resolvedPauseUntil = pauseUntilEpochMs ?: prefs.getLong(KEY_PAUSE_UNTIL_MS, 0L)

            val bundle = WebGuardRulePacks.loadForConfig(
                context = appCtx,
                needAutoInstall = blockAutoInstallPack,
                needMalvertising = blockMalvertisingPack,
                needAdsFull = effectiveAdsPack
            )

            val snapshot = ConfigSnapshot(
                customDomains = normCustom,
                gamblingDomains = normGambling,
                focusDomains = normFocus,
                allowlistDomains = normAllowlist,
                blockGamblingPack = blockGamblingPack,
                blockScamDgaPack = blockScamDgaPack,
                blockAutoInstallPack = blockAutoInstallPack,
                blockMalvertisingPack = blockMalvertisingPack,
                blockAdsTrackersPack = effectiveAdsPack,
                pauseUntilEpochMs = resolvedPauseUntil,
                packBundle = bundle
            )
            currentConfig = snapshot

            prefs.edit()
                .putStringSet(KEY_CUSTOM_DOMAINS, HashSet(normCustom))
                .putStringSet(KEY_GAMBLING_DOMAINS, HashSet(normGambling))
                .putStringSet(KEY_FOCUS_DOMAINS, HashSet(normFocus))
                .putStringSet(KEY_ALLOWLIST_DOMAINS, HashSet(normAllowlist))
                .putBoolean(KEY_BLOCK_GAMBLING_PACK, blockGamblingPack)
                .putBoolean(KEY_BLOCK_SCAM_DGA_PACK, blockScamDgaPack)
                .putBoolean(KEY_BLOCK_AUTOINSTALL_PACK, blockAutoInstallPack)
                .putBoolean(KEY_BLOCK_MALVERTISING_PACK, blockMalvertisingPack)
                .putBoolean(KEY_BLOCK_ADS_TRACKERS_PACK, effectiveAdsPack)
                .putLong(KEY_PAUSE_UNTIL_MS, resolvedPauseUntil)
                .apply()

            val runningInst = activeInstance?.get()
            if (runningInst != null && serviceRunning.get()) {
                runningInst.applyConfigUpdate(snapshot)
            } else if (serviceRunning.get()) {
                val reloadIntent = Intent(appCtx, GuardiaWebGuardVpnService::class.java)
                    .setAction(ACTION_RELOAD)
                runCatching { appCtx.startService(reloadIntent) }
            }
        }

        fun loadConfig(context: Context): ConfigSnapshot {
            currentConfig?.let { return it }
            return reloadConfigFromPrefs(context)
        }

        private fun reloadConfigFromPrefs(context: Context): ConfigSnapshot {
            val appCtx = context.applicationContext
            val prefs = appCtx.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val blockAutoInstall = prefs.getBoolean(KEY_BLOCK_AUTOINSTALL_PACK, true)
            val blockMalvertising = prefs.getBoolean(KEY_BLOCK_MALVERTISING_PACK, true)
            val defaultAdsPack = WebGuardRulePacks.isFullAdBlockSupported
            val blockAdsTrackers = prefs.getBoolean(KEY_BLOCK_ADS_TRACKERS_PACK, defaultAdsPack) &&
                WebGuardRulePacks.isFullAdBlockSupported
            val pauseUntil = prefs.getLong(KEY_PAUSE_UNTIL_MS, 0L)

            val bundle = WebGuardRulePacks.loadForConfig(
                context = appCtx,
                needAutoInstall = blockAutoInstall,
                needMalvertising = blockMalvertising,
                needAdsFull = blockAdsTrackers
            )

            val snapshot = ConfigSnapshot(
                customDomains = prefs.getStringSet(KEY_CUSTOM_DOMAINS, emptySet())
                    ?.mapNotNull(::normalizeRuleDomain)
                    ?.toSet()
                    .orEmpty(),
                gamblingDomains = prefs.getStringSet(KEY_GAMBLING_DOMAINS, emptySet())
                    ?.mapNotNull(::normalizeRuleDomain)
                    ?.toSet()
                    .orEmpty(),
                focusDomains = prefs.getStringSet(KEY_FOCUS_DOMAINS, emptySet())
                    ?.mapNotNull(::normalizeRuleDomain)
                    ?.toSet()
                    .orEmpty(),
                allowlistDomains = prefs.getStringSet(KEY_ALLOWLIST_DOMAINS, emptySet())
                    ?.mapNotNull(::normalizeRuleDomain)
                    ?.toSet()
                    .orEmpty(),
                blockGamblingPack = prefs.getBoolean(KEY_BLOCK_GAMBLING_PACK, true),
                blockScamDgaPack = prefs.getBoolean(KEY_BLOCK_SCAM_DGA_PACK, true),
                blockAutoInstallPack = blockAutoInstall,
                blockMalvertisingPack = blockMalvertising,
                blockAdsTrackersPack = blockAdsTrackers,
                pauseUntilEpochMs = pauseUntil,
                packBundle = bundle
            )
            currentConfig = snapshot
            return snapshot
        }

        fun loadLogs(context: Context): List<Map<String, Any>> {
            return synchronized(logLock) {
                try {
                    val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    val raw = prefs.getString(KEY_LOGS_JSON, "[]") ?: "[]"
                    val arr = JSONArray(raw)
                    val out = ArrayList<Map<String, Any>>(arr.length())
                    for (i in 0 until arr.length()) {
                        val obj = arr.optJSONObject(i) ?: continue
                        val domain = obj.optString("domain")
                        if (domain.isEmpty()) continue
                        val reason = obj.optString("reason")
                        val vendor = obj.optString("vendor").ifEmpty {
                            WebGuardRulePacks.resolveVendorTag(domain, reason)
                        }
                        out.add(
                            mapOf(
                                "domain" to domain,
                                "reason" to reason,
                                "vendor" to vendor,
                                "timestamp" to obj.optLong("timestamp", 0L)
                            )
                        )
                    }
                    out
                } catch (e: Exception) {
                    Log.w(TAG, "Failed to load Web Guard logs", e)
                    emptyList()
                }
            }
        }

        fun clearLogs(context: Context): Boolean {
            return synchronized(logLock) {
                try {
                    lastLoggedAtByDomain.clear()
                    inMemoryBlockedCount.set(0L)
                    lastCountFlushMs.set(System.currentTimeMillis())
                    val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit()
                        .putString(KEY_LOGS_JSON, "[]")
                        .putLong(KEY_BLOCKED_COUNT, 0L)
                        .apply()
                    true
                } catch (e: Exception) {
                    Log.w(TAG, "Failed to clear Web Guard logs", e)
                    false
                }
            }
        }

        private fun getBlockedCount(context: Context): Int {
            return synchronized(logLock) {
                try {
                    val cached = inMemoryBlockedCount.get()
                    val count = if (cached >= 0L) {
                        cached
                    } else {
                        val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                        val loaded = prefs.getLong(KEY_BLOCKED_COUNT, 0L)
                        inMemoryBlockedCount.set(loaded)
                        loaded
                    }
                    count.coerceIn(0L, Int.MAX_VALUE.toLong()).toInt()
                } catch (_: Exception) {
                    0
                }
            }
        }

        private fun flushBlockedCountIfNeeded(context: Context, force: Boolean) {
            synchronized(logLock) {
                val count = inMemoryBlockedCount.get()
                if (count < 0L) return
                val now = System.currentTimeMillis()
                if (!force && (now - lastCountFlushMs.get()) < COUNTER_FLUSH_INTERVAL_MS) {
                    return
                }
                lastCountFlushMs.set(now)
                runCatching {
                    val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit().putLong(KEY_BLOCKED_COUNT, count).apply()
                }
            }
        }

        private fun recordBlockedLog(context: Context, domain: String, reason: String) {
            val now = System.currentTimeMillis()
            synchronized(logLock) {
                try {
                    val prefs = context.applicationContext.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    var current = inMemoryBlockedCount.get()
                    if (current < 0L) {
                        current = prefs.getLong(KEY_BLOCKED_COUNT, 0L)
                    }
                    val nextCount = current + 1L
                    inMemoryBlockedCount.set(nextCount)

                    val prevAt = lastLoggedAtByDomain[domain]
                    val isBurstDuplicate = prevAt != null && (now - prevAt) < DEDUP_WINDOW_MS

                    if (isBurstDuplicate) {
                        if (now - lastCountFlushMs.get() >= COUNTER_FLUSH_INTERVAL_MS) {
                            lastCountFlushMs.set(now)
                            prefs.edit().putLong(KEY_BLOCKED_COUNT, nextCount).apply()
                        }
                        return
                    }

                    if (lastLoggedAtByDomain.size > 160) {
                        val cutoff = now - DEDUP_WINDOW_MS
                        lastLoggedAtByDomain.entries.removeAll { it.value < cutoff }
                    }
                    lastLoggedAtByDomain[domain] = now

                    val existing = try {
                        JSONArray(prefs.getString(KEY_LOGS_JSON, "[]") ?: "[]")
                    } catch (_: Exception) {
                        JSONArray()
                    }
                    val next = JSONArray()
                    val entry = JSONObject().apply {
                        put("domain", domain)
                        put("reason", reason)
                        put("vendor", WebGuardRulePacks.resolveVendorTag(domain, reason))
                        put("timestamp", now)
                    }
                    next.put(entry)
                    val limit = minOf(existing.length(), MAX_LOGS - 1)
                    for (i in 0 until limit) {
                        next.put(existing.get(i))
                    }
                    lastCountFlushMs.set(now)
                    prefs.edit()
                        .putLong(KEY_BLOCKED_COUNT, nextCount)
                        .putString(KEY_LOGS_JSON, next.toString())
                        .apply()
                } catch (e: Exception) {
                    Log.w(TAG, "Failed to record blocked domain log", e)
                }
            }
        }

        /**
         * Pure, context-free domain rule evaluator for both live DNS filtering
         * and deterministic unit testing.
         *
         * Returns `null` if the domain is ALLOWED, or one of [REASON_CUSTOM],
         * [REASON_FOCUS], [REASON_GAMBLING], [REASON_SCAM_DGA],
         * [REASON_AUTO_INSTALL], [REASON_MALVERTISING], or [REASON_AD_TRACKER]
         * if BLOCKED.
         */
        fun evaluateDomainForTest(
            domain: String,
            config: ConfigSnapshot,
            nowEpochMs: Long = System.currentTimeMillis()
        ): String? {
            val qname = domain.trim().lowercase(Locale.ROOT).trimEnd('.')

            // 1. Ignore empty, single-label, localhost, .local, .arpa, and IP literals
            if (qname.isEmpty() || !qname.contains('.')) return null
            if (qname == "localhost" ||
                qname.endsWith(".localhost") ||
                qname.endsWith(".local") ||
                qname.endsWith(".arpa") ||
                qname.endsWith(".lan") ||
                qname.contains(':') ||
                IPV4_LITERAL_REGEX.matches(qname)
            ) {
                return null
            }

            // 2. Temporary Quick Pause allows traffic until pause expires
            if (config.pauseUntilEpochMs > nowEpochMs) {
                return null
            }

            // 3. Allowlist ALWAYS wins
            if (WebGuardRulePacks.matchesSuffix(qname, config.normalizedAllowlist)) {
                return null
            }

            // 4. Custom Blocked Sites (O(labels) suffix walk)
            if (WebGuardRulePacks.matchesSuffix(qname, config.normalizedCustom)) {
                return REASON_CUSTOM
            }

            // 5. Focus / Distraction Pack (O(labels) suffix walk)
            if (WebGuardRulePacks.matchesSuffix(qname, config.normalizedFocus)) {
                return REASON_FOCUS
            }

            // 6. Core OS, Anti-Breakage & 110 Official PH Domains protect from pack/heuristic FPs
            val isSafeEssential = matchesExactSafeDomain(qname, SAFE_HEURISTIC_DOMAINS)

            // 7. Gambling & Scatter Pack
            if (config.blockGamblingPack) {
                if (WebGuardRulePacks.matchesSuffix(qname, config.normalizedGambling)) {
                    return REASON_GAMBLING
                }
                if (!isSafeEssential && matchesGamblingHeuristic(qname)) {
                    return REASON_GAMBLING
                }
            }

            // 8. Scam & Burner DGA/TLD Shield
            if (config.blockScamDgaPack && !isSafeEssential) {
                val tld = qname.substringAfterLast('.')
                if (tld in ABUSE_SCAM_TLDS) {
                    return REASON_SCAM_DGA
                }
                if (matchesPhBrandSpoof(qname)) {
                    return REASON_SCAM_DGA
                }
                if (matchesDgaGibberish(qname)) {
                    return REASON_SCAM_DGA
                }
            }

            // 9. OEM Auto-Installer & Bloatware Shield (Play + Direct)
            if (config.blockAutoInstallPack && !isSafeEssential) {
                if (WebGuardRulePacks.matchesSuffix(qname, config.packBundle.autoInstallDomains)) {
                    return REASON_AUTO_INSTALL
                }
            }

            // 10. Malvertising & Pop-Up Adware Shield (Play + Direct)
            if (config.blockMalvertisingPack && !isSafeEssential) {
                if (WebGuardRulePacks.matchesSuffix(qname, config.packBundle.malvertisingDomains)) {
                    return REASON_MALVERTISING
                }
            }

            // 11. Full System-Wide Ad & Tracker Blocker Pack (Direct flavor only)
            if (config.blockAdsTrackersPack && !isSafeEssential) {
                if (WebGuardRulePacks.matchesSuffix(qname, config.packBundle.adsFullDomains)) {
                    return REASON_AD_TRACKER
                }
            }

            return null
        }

        internal fun normalizeRuleDomain(raw: String): String? {
            var value = raw.trim().lowercase(Locale.ROOT)
            if (value.isEmpty()) return null
            val schemeIdx = value.indexOf("://")
            if (schemeIdx >= 0) {
                value = value.substring(schemeIdx + 3)
            }
            value = value
                .substringBefore('/')
                .substringBefore('?')
                .substringBefore('#')
                .substringBefore(':')
                .trim()
            while (value.startsWith("*.")) {
                value = value.substring(2)
            }
            value = value.trim('.')
            if (value.startsWith("www.") && value.indexOf('.', startIndex = 4) > 0) {
                value = value.substring(4)
            }
            if (value.isEmpty() || !value.contains('.')) return null
            return value
        }

        private fun matchesExactSafeDomain(qname: String, safeSet: Set<String>): Boolean {
            if (qname in safeSet) return true
            var dotIdx = qname.indexOf('.')
            while (dotIdx >= 0 && dotIdx + 1 < qname.length) {
                val parent = qname.substring(dotIdx + 1)
                if (parent in safeSet) return true
                dotIdx = qname.indexOf('.', dotIdx + 1)
            }
            return false
        }

        private fun extractNonTldLabels(qname: String): List<String> {
            val labels = qname.split('.').filter { it.isNotEmpty() }
            if (labels.size <= 1) return emptyList()
            val last = labels.last()
            val secondLast = labels[labels.size - 2]
            return if (labels.size >= 3 &&
                last.length == 2 &&
                secondLast in TWO_PART_PUBLIC_SUFFIX_SECOND_LEVELS
            ) {
                labels.subList(0, labels.size - 2)
            } else {
                labels.subList(0, labels.size - 1)
            }
        }

        private fun extractRegistrableSld(qname: String): String? {
            val nonTld = extractNonTldLabels(qname)
            return nonTld.lastOrNull()
        }

        private fun matchesGamblingHeuristic(qname: String): Boolean {
            val nonTld = extractNonTldLabels(qname)
            if (nonTld.isEmpty()) return false
            for (label in nonTld) {
                for (token in GAMBLING_HOST_TOKENS) {
                    if (label.contains(token)) {
                        return true
                    }
                }
            }
            return false
        }

        private fun matchesPhBrandSpoof(qname: String): Boolean {
            val nonTld = extractNonTldLabels(qname)
            if (nonTld.isEmpty()) return false

            var hasBrand = false
            var hasLure = false

            val allSegments = ArrayList<String>()
            for (label in nonTld) {
                for (seg in TOKEN_SPLIT_REGEX.split(label)) {
                    if (seg.isNotEmpty()) allSegments.add(seg)
                }
            }

            // Detect PH brand presence (distinctive substring or boundary-safe short brand)
            for (label in nonTld) {
                if (DISTINCTIVE_PH_BRANDS.any { label.contains(it) }) {
                    hasBrand = true
                    break
                }
            }
            if (!hasBrand) {
                val brandAffixes = listOf("ph", "my", "online", "pay", "app", "bank", "portal")
                outer@ for (brand in BOUNDARY_PH_BRANDS) {
                    for (seg in allSegments) {
                        if (seg == brand) {
                            hasBrand = true
                            break@outer
                        }
                        if (seg.length > brand.length && seg.startsWith(brand)) {
                            val remainder = seg.substring(brand.length)
                            if (SPOOF_LURE_TOKENS.any { remainder == it || remainder.startsWith(it) } ||
                                brandAffixes.any { remainder == it || remainder.startsWith(it) }
                            ) {
                                hasBrand = true
                                break@outer
                            }
                        }
                        if (seg.length > brand.length && seg.endsWith(brand)) {
                            val prefix = seg.substring(0, seg.length - brand.length)
                            if (SPOOF_LURE_TOKENS.any { prefix == it || prefix.endsWith(it) } ||
                                brandAffixes.any { prefix == it || prefix.endsWith(it) }
                            ) {
                                hasBrand = true
                                break@outer
                            }
                        }
                    }
                }
            }
            if (!hasBrand) return false

            // Detect lure token presence
            for (lure in SPOOF_LURE_TOKENS) {
                if (lure in SHORT_LURE_TOKENS) {
                    if (allSegments.any { it == lure }) {
                        hasLure = true
                        break
                    }
                    // Also allow direct brand+lure concatenation (e.g. gcashfee, mayakyc, easytriptoll)
                    val allBrands = DISTINCTIVE_PH_BRANDS + BOUNDARY_PH_BRANDS
                    for (label in nonTld) {
                        val compact = label.replace("-", "").replace("_", "")
                        if (allBrands.any { compact.contains("$it$lure") || compact.contains("$lure$it") }) {
                            hasLure = true
                            break
                        }
                    }
                    if (hasLure) break
                } else {
                    if (nonTld.any { it.contains(lure) }) {
                        hasLure = true
                        break
                    }
                }
            }
            return hasLure
        }

        private fun matchesDgaGibberish(qname: String): Boolean {
            val sld = extractRegistrableSld(qname) ?: return false
            if (sld.startsWith("xn--")) return false
            val compact = sld.replace("-", "").replace("_", "")
            if (compact.length < 7) return false

            var letterCount = 0
            var digitCount = 0
            var vowelCount = 0
            var transitions = 0
            var prevType = 0 // 1 = letter, 2 = digit

            for (ch in compact) {
                when (ch) {
                    in 'a'..'z' -> {
                        letterCount++
                        if (ch in VOWELS_WITH_Y) vowelCount++
                        if (prevType == 2) transitions++
                        prevType = 1
                    }
                    in '0'..'9' -> {
                        digitCount++
                        if (prevType == 1) transitions++
                        prevType = 2
                    }
                    else -> {
                        prevType = 0
                    }
                }
            }

            // Check 1: length >= 7, contains both letters & digits with >= 3 letter-digit transitions
            if (compact.length >= 7 && letterCount > 0 && digitCount > 0 && transitions >= 3) {
                return true
            }

            // Compute max consecutive consonant run within hyphen/digit-delimited chunks
            var curCons = 0
            var maxCons = 0
            for (ch in sld) {
                if (ch in 'a'..'z' && ch !in VOWELS_WITH_Y) {
                    curCons++
                    if (curCons > maxCons) maxCons = curCons
                } else {
                    curCons = 0
                }
            }

            // Check 2: length >= 9 with vowel ratio < 0.18 and consonant run >= 5
            if (compact.length >= 9 && letterCount > 0) {
                val vowelRatio = vowelCount.toDouble() / letterCount.toDouble()
                if (vowelRatio < 0.18 && maxCons >= 5) {
                    return true
                }
            }

            return false
        }

        // ── DNS & Packet Helpers (pure, bounds-checked, unit-testable) ───────

        internal fun parseDnsQuestion(dns: ByteArray, dnsLen: Int): ParsedDnsQuestion? {
            if (dnsLen < 12 || dnsLen > dns.size) return null
            val flags = readU16(dns, 2)
            val isResponse = (flags and 0x8000) != 0
            if (isResponse) return null
            val qdCount = readU16(dns, 4)
            if (qdCount < 1) return null

            val labels = ArrayList<String>(6)
            var pos = 12
            var endOfNamePos = -1
            var jumped = false
            var totalNameLen = 0
            var steps = 0
            val visitedOffsets = HashSet<Int>(8)

            while (pos < dnsLen && steps < 64) {
                steps++
                val lenByte = dns[pos].toInt() and 0xFF
                if (lenByte == 0) {
                    if (!jumped) {
                        endOfNamePos = pos + 1
                    }
                    break
                } else if ((lenByte and 0xC0) == 0xC0) {
                    if (pos + 1 >= dnsLen) return null
                    val pointer = ((lenByte and 0x3F) shl 8) or (dns[pos + 1].toInt() and 0xFF)
                    if (pointer < 12 || pointer >= dnsLen || !visitedOffsets.add(pointer)) {
                        return null
                    }
                    if (!jumped) {
                        endOfNamePos = pos + 2
                        jumped = true
                    }
                    pos = pointer
                } else if ((lenByte and 0xC0) != 0) {
                    return null
                } else {
                    if (pos + 1 + lenByte > dnsLen) return null
                    totalNameLen += lenByte + 1
                    if (totalNameLen > 255) return null
                    val label = String(dns, pos + 1, lenByte, StandardCharsets.ISO_8859_1)
                    labels.add(label)
                    pos += 1 + lenByte
                }
            }

            if (endOfNamePos < 0) return null
            val questionEndOffset = endOfNamePos + 4 // QTYPE (2) + QCLASS (2)
            if (questionEndOffset > dnsLen) return null

            val qtype = readU16(dns, endOfNamePos)
            val qclass = readU16(dns, endOfNamePos + 2)
            val qname = labels.joinToString(".")
                .lowercase(Locale.ROOT)
                .trimEnd('.')
            return ParsedDnsQuestion(
                qname = qname,
                questionEndOffset = questionEndOffset,
                qtype = qtype,
                qclass = qclass
            )
        }

        /**
         * Builds a fail-fast local sinkhole response with a 60-second TTL so
         * aggressive mobile ad SDKs cache the block cleanly instead of looping.
         * - QTYPE A (1)    -> 0.0.0.0 (TTL 60s)
         * - QTYPE AAAA (28)-> :: (TTL 60s)
         * - Other (HTTPS/SVCB/etc.) -> NXDOMAIN
         */
        internal fun buildBlockedDnsResponse(
            dnsQuery: ByteArray,
            parsed: ParsedDnsQuestion
        ): ByteArray? {
            if (parsed.qclass == DNS_QCLASS_IN) {
                when (parsed.qtype) {
                    DNS_QTYPE_A -> return buildAddressResponse(
                        dnsQuery = dnsQuery,
                        questionEndOffset = parsed.questionEndOffset,
                        qtype = DNS_QTYPE_A,
                        rdata = ByteArray(4), // 0.0.0.0
                        ttlSeconds = SINKHOLE_TTL_SECONDS
                    )
                    DNS_QTYPE_AAAA -> return buildAddressResponse(
                        dnsQuery = dnsQuery,
                        questionEndOffset = parsed.questionEndOffset,
                        qtype = DNS_QTYPE_AAAA,
                        rdata = ByteArray(16), // ::
                        ttlSeconds = SINKHOLE_TTL_SECONDS
                    )
                }
            }
            return buildNxdomainResponse(dnsQuery, parsed.questionEndOffset)
        }

        internal fun buildCanaryResponse(
            dnsQuery: ByteArray,
            parsed: ParsedDnsQuestion
        ): ByteArray? {
            if (parsed.qclass == DNS_QCLASS_IN && parsed.qtype == DNS_QTYPE_A) {
                return buildAddressResponse(
                    dnsQuery = dnsQuery,
                    questionEndOffset = parsed.questionEndOffset,
                    qtype = DNS_QTYPE_A,
                    rdata = CANARY_IPV4,
                    ttlSeconds = CANARY_TTL_SECONDS
                )
            }
            return buildNxdomainResponse(dnsQuery, parsed.questionEndOffset)
        }

        private fun buildAddressResponse(
            dnsQuery: ByteArray,
            questionEndOffset: Int,
            qtype: Int,
            rdata: ByteArray,
            ttlSeconds: Int
        ): ByteArray? {
            if (questionEndOffset < 12 || questionEndOffset > dnsQuery.size) return null
            val questionLen = questionEndOffset - 12
            val answerLen = 12 + rdata.size // name ptr (2) + type (2) + class (2) + ttl (4) + rdlen (2) + rdata
            val out = ByteArray(12 + questionLen + answerLen)
            // Copy Transaction ID
            out[0] = dnsQuery[0]
            out[1] = dnsQuery[1]
            // QR=1 (0x80), OPCODE=0, AA=0, TC=0, RD=copied from query
            out[2] = (0x80 or (dnsQuery[2].toInt() and 0x01)).toByte()
            // RA=1 (0x80), RCODE=0 (NOERROR)
            out[3] = 0x80.toByte()
            // QDCOUNT = 1, ANCOUNT = 1
            out[4] = 0
            out[5] = 1
            out[6] = 0
            out[7] = 1
            System.arraycopy(dnsQuery, 12, out, 12, questionLen)

            val ans = 12 + questionLen
            // Compression pointer to QNAME at offset 12 (0xC00C)
            out[ans] = 0xC0.toByte()
            out[ans + 1] = 0x0C.toByte()
            writeU16(out, ans + 2, qtype)
            writeU16(out, ans + 4, DNS_QCLASS_IN)
            out[ans + 6] = ((ttlSeconds ushr 24) and 0xFF).toByte()
            out[ans + 7] = ((ttlSeconds ushr 16) and 0xFF).toByte()
            out[ans + 8] = ((ttlSeconds ushr 8) and 0xFF).toByte()
            out[ans + 9] = (ttlSeconds and 0xFF).toByte()
            writeU16(out, ans + 10, rdata.size)
            System.arraycopy(rdata, 0, out, ans + 12, rdata.size)
            return out
        }

        internal fun buildNxdomainResponse(
            dnsQuery: ByteArray,
            questionEndOffset: Int
        ): ByteArray? {
            if (questionEndOffset < 12 || questionEndOffset > dnsQuery.size) return null
            val questionLen = questionEndOffset - 12
            val out = ByteArray(12 + questionLen)
            // Copy Transaction ID
            out[0] = dnsQuery[0]
            out[1] = dnsQuery[1]
            // QR=1 (0x80), OPCODE=0, AA=0, TC=0, RD=copied from query (bit 0)
            out[2] = (0x80 or (dnsQuery[2].toInt() and 0x01)).toByte()
            // RA=1 (0x80), Z=0, RCODE=3 (NXDOMAIN)
            out[3] = (0x80 or 0x03).toByte()
            // QDCOUNT = 1
            out[4] = 0
            out[5] = 1
            // ANCOUNT = 0, NSCOUNT = 0, ARCOUNT = 0 (already zero-initialized)
            System.arraycopy(dnsQuery, 12, out, 12, questionLen)
            return out
        }

        internal fun buildTruncatedResponse(
            dnsQuery: ByteArray,
            questionEndOffset: Int
        ): ByteArray? {
            if (questionEndOffset < 12 || questionEndOffset > dnsQuery.size) return null
            val questionLen = questionEndOffset - 12
            val out = ByteArray(12 + questionLen)
            out[0] = dnsQuery[0]
            out[1] = dnsQuery[1]
            // QR=1 (0x80), TC=1 (0x02), RD=copied
            out[2] = (0x82 or (dnsQuery[2].toInt() and 0x01)).toByte()
            // RA=1 (0x80), RCODE=0 (NOERROR)
            out[3] = 0x80.toByte()
            out[4] = 0
            out[5] = 1
            System.arraycopy(dnsQuery, 12, out, 12, questionLen)
            return out
        }

        internal fun buildIpv4UdpPacket(
            srcIp: ByteArray,
            dstIp: ByteArray,
            srcPort: Int,
            dstPort: Int,
            payload: ByteArray
        ): ByteArray? {
            if (srcIp.size != 4 || dstIp.size != 4) return null
            val udpLen = 8 + payload.size
            val totalLen = 20 + udpLen
            if (totalLen > 65535) return null

            val packet = ByteArray(totalLen)
            // IPv4 header (20 bytes)
            packet[0] = 0x45.toByte() // Version 4, IHL 5
            packet[1] = 0x00
            writeU16(packet, 2, totalLen)
            writeU16(packet, 4, ipIdCounter.getAndIncrement() and 0xFFFF)
            packet[6] = 0x00
            packet[7] = 0x00
            packet[8] = 64.toByte() // TTL
            packet[9] = IP_PROTO_UDP.toByte()
            // Header checksum at [10..11] starts as 0
            System.arraycopy(srcIp, 0, packet, 12, 4)
            System.arraycopy(dstIp, 0, packet, 16, 4)
            val ipChecksum = finalizeChecksum(sumOnesComplement(packet, 0, 20, 0))
            writeU16(packet, 10, ipChecksum)

            // UDP header (8 bytes) + payload
            val udpOffset = 20
            writeU16(packet, udpOffset, srcPort)
            writeU16(packet, udpOffset + 2, dstPort)
            writeU16(packet, udpOffset + 4, udpLen)
            // UDP checksum at [26..27] starts as 0
            System.arraycopy(payload, 0, packet, udpOffset + 8, payload.size)

            // IPv4 pseudo-header + UDP header/payload checksum (RFC 768 / RFC 1071)
            var sum = sumOnesComplement(srcIp, 0, 4, 0)
            sum = sumOnesComplement(dstIp, 0, 4, sum)
            sum += IP_PROTO_UDP
            sum += udpLen
            sum = sumOnesComplement(packet, udpOffset, udpLen, sum)
            var udpChecksum = finalizeChecksum(sum)
            if (udpChecksum == 0) udpChecksum = 0xFFFF
            writeU16(packet, udpOffset + 6, udpChecksum)

            return packet
        }

        internal fun buildIpv6UdpPacket(
            srcIp: ByteArray,
            dstIp: ByteArray,
            srcPort: Int,
            dstPort: Int,
            payload: ByteArray
        ): ByteArray? {
            if (srcIp.size != 16 || dstIp.size != 16) return null
            val udpLen = 8 + payload.size
            if (udpLen > 65535) return null
            val totalLen = 40 + udpLen

            val packet = ByteArray(totalLen)
            // IPv6 header (40 bytes)
            packet[0] = 0x60.toByte() // Version 6
            packet[1] = 0x00
            packet[2] = 0x00
            packet[3] = 0x00
            writeU16(packet, 4, udpLen) // Payload length
            packet[6] = IP_PROTO_UDP.toByte() // Next header = UDP
            packet[7] = 64.toByte() // Hop limit
            System.arraycopy(srcIp, 0, packet, 8, 16)
            System.arraycopy(dstIp, 0, packet, 24, 16)

            // UDP header (8 bytes) + payload
            val udpOffset = 40
            writeU16(packet, udpOffset, srcPort)
            writeU16(packet, udpOffset + 2, dstPort)
            writeU16(packet, udpOffset + 4, udpLen)
            System.arraycopy(payload, 0, packet, udpOffset + 8, payload.size)

            // IPv6 pseudo-header + UDP header/payload checksum (RFC 8200 §8.1)
            var sum = sumOnesComplement(srcIp, 0, 16, 0)
            sum = sumOnesComplement(dstIp, 0, 16, sum)
            sum += (udpLen ushr 16) and 0xFFFF
            sum += udpLen and 0xFFFF
            sum += IP_PROTO_UDP
            sum = sumOnesComplement(packet, udpOffset, udpLen, sum)
            var udpChecksum = finalizeChecksum(sum)
            if (udpChecksum == 0) udpChecksum = 0xFFFF
            writeU16(packet, udpOffset + 6, udpChecksum)

            return packet
        }

        private fun readU16(buf: ByteArray, offset: Int): Int {
            return ((buf[offset].toInt() and 0xFF) shl 8) or (buf[offset + 1].toInt() and 0xFF)
        }

        private fun writeU16(buf: ByteArray, offset: Int, value: Int) {
            buf[offset] = ((value ushr 8) and 0xFF).toByte()
            buf[offset + 1] = (value and 0xFF).toByte()
        }

        private fun sumOnesComplement(
            data: ByteArray,
            offset: Int,
            length: Int,
            initialSum: Int
        ): Int {
            var sum = initialSum
            var i = offset
            val end = offset + length
            while (i + 1 < end) {
                val word = ((data[i].toInt() and 0xFF) shl 8) or (data[i + 1].toInt() and 0xFF)
                sum += word
                i += 2
            }
            if (i < end) {
                sum += (data[i].toInt() and 0xFF) shl 8
            }
            return sum
        }

        private fun finalizeChecksum(rawSum: Int): Int {
            var sum = rawSum
            while ((sum ushr 16) != 0) {
                sum = (sum and 0xFFFF) + (sum ushr 16)
            }
            return sum.inv() and 0xFFFF
        }
    }

    private val lifecycleLock = Any()
    private val tunWriteLock = Any()
    private val isRunning = AtomicBoolean(false)
    private val activeSessionId = AtomicLong(0L)

    @Volatile
    private var configSnapshot: ConfigSnapshot = ConfigSnapshot()

    private var tunInterface: ParcelFileDescriptor? = null
    private var tunOutputStream: FileOutputStream? = null
    private var readerThread: Thread? = null
    private var upstreamExecutor: ExecutorService? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        val action = intent?.action ?: ACTION_START

        when (action) {
            ACTION_STOP -> {
                stopVpnAndSelf()
                return START_NOT_STICKY
            }
            ACTION_PAUSE_10M -> {
                setPauseDuration(applicationContext, 10)
                return if (isRunning.get()) START_STICKY else START_NOT_STICKY
            }
            ACTION_RESUME -> {
                setPauseDuration(applicationContext, 0)
                return if (isRunning.get()) START_STICKY else START_NOT_STICKY
            }
            ACTION_RELOAD -> {
                val updated = reloadConfigFromPrefs(applicationContext)
                configSnapshot = updated
                if (isRunning.get()) {
                    updateNotification(updated)
                    return START_STICKY
                }
                stopSelf(startId)
                return START_NOT_STICKY
            }
            else -> {
                // ACTION_START (or system restart with null intent)
                createNotificationChannel()
                val loaded = reloadConfigFromPrefs(applicationContext)
                configSnapshot = loaded
                startAsForeground(loaded)

                if (prepare(this) != null) {
                    Log.w(TAG, "VPN permission not granted; stopping Web Guard service")
                    stopVpnAndSelf()
                    return START_NOT_STICKY
                }

                val started = startVpnIfNeeded()
                if (!started) {
                    stopVpnAndSelf()
                    return START_NOT_STICKY
                }
                updateNotification(loaded)
                return START_STICKY
            }
        }
    }

    override fun onRevoke() {
        Log.i(TAG, "Guardia Web Guard VPN revoked by system/user")
        stopVpnAndSelf()
        super.onRevoke()
    }

    override fun onDestroy() {
        teardownVpnResources()
        super.onDestroy()
    }

    private fun hasActiveTun(): Boolean = isRunning.get() && tunInterface != null

    private fun applyConfigUpdate(snapshot: ConfigSnapshot) {
        configSnapshot = snapshot
        if (isRunning.get()) {
            updateNotification(snapshot)
        }
    }

    private fun startVpnIfNeeded(): Boolean {
        synchronized(lifecycleLock) {
            if (isRunning.get() && tunInterface != null) {
                serviceRunning.set(true)
                activeInstance = WeakReference(this)
                return true
            }

            val builder = Builder()
                .setSession("Guardia Web Guard")
                .setMtu(VPN_MTU)
                .setBlocking(true)
                .addAddress(VPN_IPV4_ADDRESS, 32)
                .addDnsServer(VPN_IPV4_DNS)
                .addRoute(VPN_IPV4_DNS, 32)

            try {
                builder
                    .addAddress(VPN_IPV6_ADDRESS, 128)
                    .addDnsServer(VPN_IPV6_DNS)
                    .addRoute(VPN_IPV6_DNS, 128)
            } catch (e: Exception) {
                Log.w(TAG, "IPv6 TUN configuration skipped on this device", e)
            }

            try {
                builder.addDisallowedApplication(packageName)
            } catch (_: Exception) {
                // Best-effort loop prevention; upstream sockets are also explicitly protected
            }

            val pfd = try {
                builder.establish()
            } catch (e: Exception) {
                Log.e(TAG, "Failed to establish local DNS TUN interface", e)
                null
            }

            if (pfd == null) {
                Log.w(TAG, "VpnService.Builder.establish() returned null")
                return false
            }

            val sessionId = activeSessionId.incrementAndGet()
            tunInterface = pfd
            tunOutputStream = FileOutputStream(pfd.fileDescriptor)
            upstreamExecutor = createUpstreamExecutor()
            isRunning.set(true)
            serviceRunning.set(true)
            activeInstance = WeakReference(this)

            val thread = Thread(
                { runPacketLoop(pfd, sessionId) },
                "GuardiaWebGuardTunReader-$sessionId"
            ).apply {
                isDaemon = true
            }
            readerThread = thread
            thread.start()
            Log.i(TAG, "Guardia Web Guard DNS-only VPN started (session=$sessionId)")
            return true
        }
    }

    private fun createUpstreamExecutor(): ExecutorService {
        val threadCounter = AtomicInteger(1)
        val factory = ThreadFactory { runnable ->
            Thread(runnable, "GuardiaDnsUpstream-${threadCounter.getAndIncrement()}").apply {
                isDaemon = true
            }
        }
        return ThreadPoolExecutor(
            UPSTREAM_WORKERS,
            UPSTREAM_WORKERS,
            0L,
            TimeUnit.MILLISECONDS,
            ArrayBlockingQueue(UPSTREAM_QUEUE_CAPACITY),
            factory,
            ThreadPoolExecutor.DiscardOldestPolicy()
        )
    }

    internal fun stopVpnAndSelf() {
        teardownVpnResources()
        stopForegroundCompat()
        stopSelf()
    }

    private fun teardownVpnResources() {
        val threadToInterrupt: Thread?
        val pfdToClose: ParcelFileDescriptor?
        val executorToShutdown: ExecutorService?

        synchronized(lifecycleLock) {
            isRunning.set(false)
            serviceRunning.set(false)
            activeSessionId.incrementAndGet()

            if (activeInstance?.get() === this) {
                activeInstance = null
            }

            threadToInterrupt = readerThread
            readerThread = null

            pfdToClose = tunInterface
            tunInterface = null

            synchronized(tunWriteLock) {
                tunOutputStream = null
            }

            executorToShutdown = upstreamExecutor
            upstreamExecutor = null
        }

        runCatching { flushBlockedCountIfNeeded(applicationContext, force = true) }
        runCatching { pfdToClose?.close() }
        runCatching { executorToShutdown?.shutdownNow() }
        if (threadToInterrupt != null && threadToInterrupt !== Thread.currentThread()) {
            runCatching { threadToInterrupt.interrupt() }
        }
    }

    // ── TUN Packet Loop & DNS Dispatch ───────────────────────────────────────

    private fun runPacketLoop(pfd: ParcelFileDescriptor, sessionId: Long) {
        val buffer = ByteArray(4096)
        try {
            val input = FileInputStream(pfd.fileDescriptor)
            while (isRunning.get() &&
                activeSessionId.get() == sessionId &&
                !Thread.currentThread().isInterrupted
            ) {
                val len = try {
                    input.read(buffer)
                } catch (e: IOException) {
                    if (isRunning.get() && activeSessionId.get() == sessionId) {
                        Log.w(TAG, "TUN read interrupted", e)
                    }
                    break
                }
                if (len < 0) break
                if (len == 0) continue

                try {
                    handleIncomingPacket(buffer, len)
                } catch (e: Exception) {
                    Log.w(TAG, "Dropped malformed packet from TUN", e)
                }
            }
        } catch (e: Exception) {
            if (isRunning.get() && activeSessionId.get() == sessionId) {
                Log.e(TAG, "TUN reader loop terminated unexpectedly", e)
            }
        } finally {
            if (activeSessionId.get() == sessionId && isRunning.get()) {
                stopVpnAndSelf()
            }
        }
    }

    private fun handleIncomingPacket(packet: ByteArray, len: Int) {
        if (len < 20 || len > packet.size) return
        val version = (packet[0].toInt() ushr 4) and 0x0F
        when (version) {
            4 -> handleIpv4Packet(packet, len)
            6 -> handleIpv6Packet(packet, len)
        }
    }

    private fun handleIpv4Packet(packet: ByteArray, len: Int) {
        if (len < 28) return
        val ihl = (packet[0].toInt() and 0x0F) * 4
        if (ihl < 20 || len < ihl + 8) return

        val ipTotalLen = readU16(packet, 2)
        if (ipTotalLen < ihl + 8 || ipTotalLen > len) return

        // Skip fragmented IPv4 packets safely
        val fragField = readU16(packet, 6)
        if ((fragField and 0x1FFF) != 0 || (fragField and 0x2000) != 0) return

        val protocol = packet[9].toInt() and 0xFF
        if (protocol != IP_PROTO_UDP) return

        val udpOffset = ihl
        val srcPort = readU16(packet, udpOffset)
        val dstPort = readU16(packet, udpOffset + 2)
        if (dstPort != DNS_PORT) return

        val udpLen = readU16(packet, udpOffset + 4)
        if (udpLen < 8 || udpOffset + udpLen > ipTotalLen) return

        val dnsOffset = udpOffset + 8
        val dnsLen = udpLen - 8
        if (dnsLen < 12) return

        val clientIp = packet.copyOfRange(12, 16)
        val serverIp = packet.copyOfRange(16, 20)
        val dnsPayload = packet.copyOfRange(dnsOffset, dnsOffset + dnsLen)

        processDnsQuery(
            isIpv6 = false,
            clientIp = clientIp,
            serverIp = serverIp,
            clientPort = srcPort,
            serverPort = dstPort,
            dnsPayload = dnsPayload
        )
    }

    private fun handleIpv6Packet(packet: ByteArray, len: Int) {
        if (len < 48) return
        val payloadLen = readU16(packet, 4)
        if (payloadLen < 8 || 40 + payloadLen > len) return

        val nextHeader = packet[6].toInt() and 0xFF
        if (nextHeader != IP_PROTO_UDP) return

        val udpOffset = 40
        val srcPort = readU16(packet, udpOffset)
        val dstPort = readU16(packet, udpOffset + 2)
        if (dstPort != DNS_PORT) return

        val udpLen = readU16(packet, udpOffset + 4)
        if (udpLen < 8 || udpOffset + udpLen > 40 + payloadLen) return

        val dnsOffset = udpOffset + 8
        val dnsLen = udpLen - 8
        if (dnsLen < 12) return

        val clientIp = packet.copyOfRange(8, 24)
        val serverIp = packet.copyOfRange(24, 40)
        val dnsPayload = packet.copyOfRange(dnsOffset, dnsOffset + dnsLen)

        processDnsQuery(
            isIpv6 = true,
            clientIp = clientIp,
            serverIp = serverIp,
            clientPort = srcPort,
            serverPort = dstPort,
            dnsPayload = dnsPayload
        )
    }

    private fun processDnsQuery(
        isIpv6: Boolean,
        clientIp: ByteArray,
        serverIp: ByteArray,
        clientPort: Int,
        serverPort: Int,
        dnsPayload: ByteArray
    ) {
        val flags = readU16(dnsPayload, 2)
        // Ignore DNS responses; forward non-standard DNS opcodes straight upstream
        if ((flags and 0x8000) != 0) return
        val opcode = (flags ushr 11) and 0x0F

        val parsed = if (opcode == 0) parseDnsQuestion(dnsPayload, dnsPayload.size) else null
        if (parsed != null) {
            if (parsed.qname == CANARY_DOMAIN) {
                val canary = buildCanaryResponse(dnsPayload, parsed) ?: return
                val replyPacket = if (isIpv6) {
                    buildIpv6UdpPacket(serverIp, clientIp, serverPort, clientPort, canary)
                } else {
                    buildIpv4UdpPacket(serverIp, clientIp, serverPort, clientPort, canary)
                } ?: return
                writeTunPacket(replyPacket)
                return
            }

            val blockReason = evaluateDomainForTest(parsed.qname, configSnapshot)
            if (blockReason != null) {
                val blocked = buildBlockedDnsResponse(dnsPayload, parsed) ?: return
                val replyPacket = if (isIpv6) {
                    buildIpv6UdpPacket(serverIp, clientIp, serverPort, clientPort, blocked)
                } else {
                    buildIpv4UdpPacket(serverIp, clientIp, serverPort, clientPort, blocked)
                } ?: return

                writeTunPacket(replyPacket)
                recordBlockedLog(applicationContext, parsed.qname, blockReason)
                return
            }
        }

        // Allowed (or non-standard query): forward asynchronously on bounded upstream pool
        val executor = upstreamExecutor ?: return
        if (executor.isShutdown || !isRunning.get()) return
        try {
            executor.execute {
                forwardDnsUpstream(
                    isIpv6 = isIpv6,
                    clientIp = clientIp,
                    serverIp = serverIp,
                    clientPort = clientPort,
                    serverPort = serverPort,
                    dnsPayload = dnsPayload,
                    questionEndOffset = parsed?.questionEndOffset
                )
            }
        } catch (_: Exception) {
            // Executor shut down during teardown
        }
    }

    private fun forwardDnsUpstream(
        isIpv6: Boolean,
        clientIp: ByteArray,
        serverIp: ByteArray,
        clientPort: Int,
        serverPort: Int,
        dnsPayload: ByteArray,
        questionEndOffset: Int?
    ) {
        if (!isRunning.get()) return
        val upstreamResponse = queryUpstreamDns(dnsPayload) ?: return
        if (!isRunning.get()) return

        var replyPacket = if (isIpv6) {
            buildIpv6UdpPacket(serverIp, clientIp, serverPort, clientPort, upstreamResponse)
        } else {
            buildIpv4UdpPacket(serverIp, clientIp, serverPort, clientPort, upstreamResponse)
        } ?: return

        if (replyPacket.size > VPN_MTU && questionEndOffset != null) {
            val tcPayload = buildTruncatedResponse(dnsPayload, questionEndOffset) ?: return
            replyPacket = if (isIpv6) {
                buildIpv6UdpPacket(serverIp, clientIp, serverPort, clientPort, tcPayload)
            } else {
                buildIpv4UdpPacket(serverIp, clientIp, serverPort, clientPort, tcPayload)
            } ?: return
        }

        writeTunPacket(replyPacket)
    }

    private fun queryUpstreamDns(dnsPayload: ByteArray): ByteArray? {
        for (server in UPSTREAM_DNS_SERVERS) {
            if (!isRunning.get()) return null
            var socket: DatagramSocket? = null
            try {
                socket = DatagramSocket()
                if (!protect(socket)) {
                    Log.w(TAG, "protect(DatagramSocket) returned false")
                    continue
                }
                socket.soTimeout = UPSTREAM_TIMEOUT_MS
                val request = DatagramPacket(dnsPayload, dnsPayload.size, server, DNS_PORT)
                socket.send(request)

                val respBuf = ByteArray(4096)
                val response = DatagramPacket(respBuf, respBuf.size)
                socket.receive(response)
                if (response.length >= 12) {
                    return respBuf.copyOf(response.length)
                }
            } catch (_: IOException) {
                // Timeout or transient network failure; try fallback upstream DNS server
            } catch (_: Exception) {
                // Unexpected socket error; try fallback upstream DNS server
            } finally {
                runCatching { socket?.close() }
            }
        }
        return null
    }

    private fun writeTunPacket(packet: ByteArray) {
        synchronized(tunWriteLock) {
            val out = tunOutputStream ?: return
            if (!isRunning.get()) return
            try {
                out.write(packet)
            } catch (_: IOException) {
                // TUN closed concurrently during teardown
            }
        }
    }

    // ── Foreground Service Notification (API 34+ specialUse compliant) ───────

    private fun createNotificationChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val manager = getSystemService(NotificationManager::class.java) ?: return
        val channel = NotificationChannel(
            CHANNEL_ID,
            "Guardia Web Guard",
            NotificationManager.IMPORTANCE_LOW
        ).apply {
            description = "Local on-device DNS-only website and scam/gambling domain blocker."
            setSound(null, null)
            enableVibration(false)
            setShowBadge(false)
        }
        manager.createNotificationChannel(channel)
    }

    private fun startAsForeground(config: ConfigSnapshot) {
        val notification = buildNotification(config)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startForeground(
                NOTIFICATION_ID,
                notification,
                ServiceInfo.FOREGROUND_SERVICE_TYPE_SPECIAL_USE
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

    private fun buildNotification(config: ConfigSnapshot): Notification {
        val openIntent = Intent(this, MainActivity::class.java).apply {
            addFlags(
                Intent.FLAG_ACTIVITY_NEW_TASK or
                    Intent.FLAG_ACTIVITY_SINGLE_TOP or
                    Intent.FLAG_ACTIVITY_CLEAR_TOP
            )
        }
        val openPendingIntent = PendingIntent.getActivity(
            this,
            REQ_CODE_OPEN_APP,
            openIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val stopIntent = Intent(this, GuardiaWebGuardVpnService::class.java)
            .setAction(ACTION_STOP)
        val stopPendingIntent = PendingIntent.getService(
            this,
            REQ_CODE_STOP_SERVICE,
            stopIntent,
            PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        )

        val isPaused = config.pauseUntilEpochMs > System.currentTimeMillis()
        val ruleCount = config.activeRuleCount
        val title = if (isPaused) {
            "Guardia Web Guard paused"
        } else {
            "Guardia Web Guard active"
        }
        val contentText = if (isPaused) {
            val untilStr = SimpleDateFormat("HH:mm", Locale.getDefault())
                .format(Date(config.pauseUntilEpochMs))
            "Temporarily paused until $untilStr · Tap Resume to re-enable DNS shield"
        } else if (ruleCount > 0) {
            "$ruleCount active rules · Filtering locally on device · No remote VPN"
        } else {
            "Filtering locally on device · No remote VPN"
        }

        val builder = NotificationCompat.Builder(this, CHANNEL_ID)
            .setSmallIcon(R.drawable.ic_splash_mark)
            .setContentTitle(title)
            .setContentText(contentText)
            .setStyle(NotificationCompat.BigTextStyle().bigText(contentText))
            .setCategory(NotificationCompat.CATEGORY_SERVICE)
            .setPriority(NotificationCompat.PRIORITY_LOW)
            .setOngoing(true)
            .setOnlyAlertOnce(true)
            .setSilent(true)
            .setContentIntent(openPendingIntent)

        if (isPaused) {
            val resumeIntent = Intent(this, GuardiaWebGuardVpnService::class.java)
                .setAction(ACTION_RESUME)
            val resumePendingIntent = PendingIntent.getService(
                this,
                REQ_CODE_RESUME_SERVICE,
                resumeIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            builder.addAction(android.R.drawable.ic_media_play, "Resume", resumePendingIntent)
        } else {
            val pauseIntent = Intent(this, GuardiaWebGuardVpnService::class.java)
                .setAction(ACTION_PAUSE_10M)
            val pausePendingIntent = PendingIntent.getService(
                this,
                REQ_CODE_PAUSE_SERVICE,
                pauseIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            builder.addAction(android.R.drawable.ic_media_pause, "Pause 10m", pausePendingIntent)
        }

        return builder
            .addAction(android.R.drawable.ic_menu_close_clear_cancel, "Stop", stopPendingIntent)
            .build()
    }

    private fun updateNotification(config: ConfigSnapshot) {
        try {
            val manager = getSystemService(NotificationManager::class.java) ?: return
            manager.notify(NOTIFICATION_ID, buildNotification(config))
        } catch (_: SecurityException) {
            // POST_NOTIFICATIONS denied; foreground VPN service continues normally
        }
    }
}
