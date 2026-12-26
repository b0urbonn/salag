package ph.pixel6.hinto_muna

import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File
import java.nio.charset.StandardCharsets

/**
 * JVM unit tests & performance benchmark for Guardia Web Guard v1.3.0:
 * - O(labels) suffix-walk matching against real compiled offline packs (28,000+ domains)
 * - 13-step precedence (Pause > Allowlist > Custom > Focus > PH Safe > Packs)
 * - Fail-fast 0.0.0.0 / :: (60s TTL) & Type-65 HTTPS DNS packet construction
 * - Synthetic canary self-test packet (`check.guardia-shield.internal` -> 10.111.222.99)
 * - Vendor attribution tags for OEM auto-installers, malvertising & ad SDKs
 * - Play vs Direct flavor BuildConfig isolation
 */
class WebGuardAdBlockerEngineTest {

    private fun loadPackFile(relativePath: String): Set<String> {
        val candidates = listOf(
            File(relativePath),
            File("app/$relativePath"),
            File("../$relativePath")
        )
        val file = candidates.firstOrNull { it.isFile }
            ?: error("Could not locate pack file $relativePath from ${File(".").absolutePath}")
        return file.readLines(StandardCharsets.UTF_8)
            .map { it.trim().lowercase() }
            .filter { it.isNotEmpty() && !it.startsWith("#") }
            .toSet()
    }

    private fun buildSampleDnsQuery(domain: String, qtype: Int = 1): ByteArray {
        val labels = domain.split(".")
        val body = ArrayList<Byte>()
        // Header: txid=0x1234, flags=0x0100 (RD=1), qdcount=1
        body.addAll(listOf(0x12, 0x34, 0x01, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x00, 0x00, 0x00).map { it.toByte() })
        for (lbl in labels) {
            val bytes = lbl.toByteArray(StandardCharsets.ISO_8859_1)
            body.add(bytes.size.toByte())
            bytes.forEach { body.add(it) }
        }
        body.add(0) // root terminator
        body.add(((qtype ushr 8) and 0xFF).toByte())
        body.add((qtype and 0xFF).toByte())
        body.add(0)
        body.add(1) // QCLASS IN
        return body.toByteArray()
    }

    @Test
    fun buildConfigFlavorIsolationMatchesDistributionChannel() {
        if (BuildConfig.DISTRIBUTION_CHANNEL == "play") {
            assertFalse("Play flavor must never enable full ad-block", BuildConfig.ENABLE_FULL_ADBLOCK)
            assertFalse("Play flavor must never enable ghost APK scan", BuildConfig.ENABLE_GHOST_APK_SCAN)
        } else {
            assertEquals("direct", BuildConfig.DISTRIBUTION_CHANNEL)
            assertTrue("Direct flavor must enable full ad-block", BuildConfig.ENABLE_FULL_ADBLOCK)
            assertTrue("Direct flavor must enable ghost APK scan", BuildConfig.ENABLE_GHOST_APK_SCAN)
        }
    }

    @Test
    fun realOfflinePacksBlockAutoInstallersMalvertisingAndProtectPhBanks() {
        val autoPack = loadPackFile("src/main/assets/web_guard/autoinstall.txt")
        val malPack = loadPackFile("src/main/assets/web_guard/malvertising.txt")
        val adsPack = loadPackFile("src/direct/assets/web_guard/ads_full.txt")

        assertTrue("autoinstall pack should have >= 100 roots", autoPack.size >= 100)
        assertTrue("malvertising pack should have >= 150 roots", malPack.size >= 150)
        assertTrue("ads_full pack should have >= 20000 roots", adsPack.size >= 20000)

        val bundle = WebGuardRulePacks.PackBundle(
            autoInstallDomains = autoPack,
            malvertisingDomains = malPack,
            adsFullDomains = adsPack
        )
        val cfg = GuardiaWebGuardVpnService.ConfigSnapshot(
            customDomains = setOf("custom-block.example"),
            focusDomains = setOf("tiktok.com"),
            allowlistDomains = setOf("allow-me.propellerads.com"),
            blockGamblingPack = true,
            blockScamDgaPack = true,
            blockAutoInstallPack = true,
            blockMalvertisingPack = true,
            blockAdsTrackersPack = true,
            packBundle = bundle
        )

        // OEM Auto-Installers blocked (including deep subdomains)
        assertEquals(
            GuardiaWebGuardVpnService.REASON_AUTO_INSTALL,
            GuardiaWebGuardVpnService.evaluateDomainForTest("ignite.digitalturbine.com", cfg)
        )
        assertEquals(
            GuardiaWebGuardVpnService.REASON_AUTO_INSTALL,
            GuardiaWebGuardVpnService.evaluateDomainForTest("appcloud.ironsrc.com", cfg)
        )
        assertEquals(
            GuardiaWebGuardVpnService.REASON_AUTO_INSTALL,
            GuardiaWebGuardVpnService.evaluateDomainForTest("api.ad.intl.xiaomi.com", cfg)
        )
        assertEquals(
            GuardiaWebGuardVpnService.REASON_AUTO_INSTALL,
            GuardiaWebGuardVpnService.evaluateDomainForTest("cdn.palmstore.com", cfg)
        )

        // Malvertising & Pop-Under Adware blocked
        assertEquals(
            GuardiaWebGuardVpnService.REASON_MALVERTISING,
            GuardiaWebGuardVpnService.evaluateDomainForTest("cdn.propellerads.com", cfg)
        )
        assertEquals(
            GuardiaWebGuardVpnService.REASON_MALVERTISING,
            GuardiaWebGuardVpnService.evaluateDomainForTest("c1.popads.net", cfg)
        )
        assertEquals(
            GuardiaWebGuardVpnService.REASON_MALVERTISING,
            GuardiaWebGuardVpnService.evaluateDomainForTest("coinhive.com", cfg)
        )

        // Direct Full Ad & Tracker Blocker blocks website & in-app ad SDKs
        assertEquals(
            GuardiaWebGuardVpnService.REASON_AD_TRACKER,
            GuardiaWebGuardVpnService.evaluateDomainForTest("pubads.g.doubleclick.net", cfg)
        )
        assertEquals(
            GuardiaWebGuardVpnService.REASON_AD_TRACKER,
            GuardiaWebGuardVpnService.evaluateDomainForTest("d.applovin.com", cfg)
        )

        // Allowlist ALWAYS overrides packs
        assertNull(
            GuardiaWebGuardVpnService.evaluateDomainForTest("allow-me.propellerads.com", cfg)
        )

        // Core PH banks, e-wallets, payments & OS infrastructure NEVER blocked
        val protectedDomains = listOf(
            "gcash.com",
            "app.gcash.com",
            "maya.ph",
            "bdo.com.ph",
            "bpi.com.ph",
            "shopee.ph",
            "lazada.com.ph",
            "paymongo.com",
            "dragonpay.ph",
            "fcm.googleapis.com",
            "mtalk.google.com",
            "play.googleapis.com",
            "challenges.cloudflare.com",
            "google.com"
        )
        for (safe in protectedDomains) {
            assertNull("Protected domain must never be blocked: $safe",
                GuardiaWebGuardVpnService.evaluateDomainForTest(safe, cfg))
        }

        // Quick Pause temporarily allows everything until pause expires
        val now = 1_700_000_000_000L
        val pausedCfg = cfg.copy(pauseUntilEpochMs = now + 300_000L)
        assertNull(
            GuardiaWebGuardVpnService.evaluateDomainForTest("ignite.digitalturbine.com", pausedCfg, nowEpochMs = now)
        )
        assertEquals(
            GuardiaWebGuardVpnService.REASON_AUTO_INSTALL,
            GuardiaWebGuardVpnService.evaluateDomainForTest("ignite.digitalturbine.com", pausedCfg, nowEpochMs = now + 300_001L)
        )
    }

    @Test
    fun dnsSinkholeBuildsValidZeroIpAndCanaryPackets() {
        // 1. QTYPE=A -> 0.0.0.0 with 60s TTL
        val qA = buildSampleDnsQuery("pubads.g.doubleclick.net", qtype = 1)
        val parsedA = GuardiaWebGuardVpnService.parseDnsQuestion(qA, qA.size)
        assertNotNull(parsedA)
        assertEquals("pubads.g.doubleclick.net", parsedA!!.qname)
        assertEquals(1, parsedA.qtype)
        val respA = GuardiaWebGuardVpnService.buildBlockedDnsResponse(qA, parsedA)
        assertNotNull(respA)
        // ANCOUNT == 1, RCODE == 0, last 4 bytes == 0.0.0.0
        assertEquals(1, respA!![7].toInt() and 0xFF)
        assertEquals(0, respA[3].toInt() and 0x0F)
        assertEquals(0, respA[respA.size - 4].toInt())
        assertEquals(0, respA[respA.size - 3].toInt())
        assertEquals(0, respA[respA.size - 2].toInt())
        assertEquals(0, respA[respA.size - 1].toInt())

        // 2. QTYPE=AAAA -> :: (16 zero bytes)
        val qAAAA = buildSampleDnsQuery("c1.popads.net", qtype = 28)
        val parsedAAAA = GuardiaWebGuardVpnService.parseDnsQuestion(qAAAA, qAAAA.size)!!
        val respAAAA = GuardiaWebGuardVpnService.buildBlockedDnsResponse(qAAAA, parsedAAAA)!!
        assertEquals(1, respAAAA[7].toInt() and 0xFF)
        for (i in 1..16) {
            assertEquals(0, respAAAA[respAAAA.size - i].toInt())
        }

        // 3. QTYPE=65 (HTTPS/SVCB) -> NXDOMAIN (RCODE=3)
        val qHttps = buildSampleDnsQuery("c1.popads.net", qtype = 65)
        val parsedHttps = GuardiaWebGuardVpnService.parseDnsQuestion(qHttps, qHttps.size)!!
        val respHttps = GuardiaWebGuardVpnService.buildBlockedDnsResponse(qHttps, parsedHttps)!!
        assertEquals(3, respHttps[3].toInt() and 0x0F)

        // 4. Canary domain -> 10.111.222.99
        val qCanary = buildSampleDnsQuery(GuardiaWebGuardVpnService.CANARY_DOMAIN, qtype = 1)
        val parsedCanary = GuardiaWebGuardVpnService.parseDnsQuestion(qCanary, qCanary.size)!!
        val respCanary = GuardiaWebGuardVpnService.buildCanaryResponse(qCanary, parsedCanary)!!
        assertEquals(10, respCanary[respCanary.size - 4].toInt() and 0xFF)
        assertEquals(111, respCanary[respCanary.size - 3].toInt() and 0xFF)
        assertEquals(222, respCanary[respCanary.size - 2].toInt() and 0xFF)
        assertEquals(99, respCanary[respCanary.size - 1].toInt() and 0xFF)
    }

    @Test
    fun vendorAttributionTagsMatchKnownAdAndAutoInstallSources() {
        assertEquals(
            "Digital Turbine Auto-Installer",
            WebGuardRulePacks.resolveVendorTag("ignite.digitalturbine.com", GuardiaWebGuardVpnService.REASON_AUTO_INSTALL)
        )
        assertEquals(
            "Xiaomi MSA / System Ads",
            WebGuardRulePacks.resolveVendorTag("api.ad.intl.xiaomi.com", GuardiaWebGuardVpnService.REASON_AUTO_INSTALL)
        )
        assertEquals(
            "Transsion / Palm Store Push",
            WebGuardRulePacks.resolveVendorTag("cdn.palmstore.com", GuardiaWebGuardVpnService.REASON_AUTO_INSTALL)
        )
        assertEquals(
            "Browser Cryptojacker",
            WebGuardRulePacks.resolveVendorTag("coinhive.com", GuardiaWebGuardVpnService.REASON_MALVERTISING)
        )
        assertEquals(
            "Google Ads / AdMob",
            WebGuardRulePacks.resolveVendorTag("pubads.g.doubleclick.net", GuardiaWebGuardVpnService.REASON_AD_TRACKER)
        )
    }

    @Test
    fun suffixLookupBenchmarkAgainst28kDomainsUnder50MicrosecondsPerQuery() {
        val autoPack = loadPackFile("src/main/assets/web_guard/autoinstall.txt")
        val malPack = loadPackFile("src/main/assets/web_guard/malvertising.txt")
        val adsPack = loadPackFile("src/direct/assets/web_guard/ads_full.txt")

        val cfg = GuardiaWebGuardVpnService.ConfigSnapshot(
            blockAutoInstallPack = true,
            blockMalvertisingPack = true,
            blockAdsTrackersPack = true,
            packBundle = WebGuardRulePacks.PackBundle(autoPack, malPack, adsPack)
        )

        val probes = listOf(
            "pubads.g.doubleclick.net",
            "ignite.digitalturbine.com",
            "c1.popads.net",
            "api.ad.intl.xiaomi.com",
            "gcash.com",
            "www.google.com",
            "sub.deep.unknown-example-domain.org",
            "d.applovin.com",
            "cdn.palmstore.com",
            "news.abs-cbn.com"
        )

        // Warmup JIT
        repeat(2000) { i ->
            GuardiaWebGuardVpnService.evaluateDomainForTest(probes[i % probes.size], cfg)
        }

        val iterations = 10_000
        val startNs = System.nanoTime()
        var blockedHits = 0
        for (i in 0 until iterations) {
            if (GuardiaWebGuardVpnService.evaluateDomainForTest(probes[i % probes.size], cfg) != null) {
                blockedHits++
            }
        }
        val elapsedNs = System.nanoTime() - startNs
        val avgMicros = (elapsedNs / 1000.0) / iterations
        println("Guardia DNS Benchmark: $iterations lookups across ${autoPack.size + malPack.size + adsPack.size} rules -> avg ${"%.2f".format(avgMicros)} us/query (hits=$blockedHits)")
        assertTrue("Expected blocked hits > 0", blockedHits > 0)
        assertTrue("Expected < 50 us/query, got $avgMicros us/query", avgMicros < 50.0)
    }
}
