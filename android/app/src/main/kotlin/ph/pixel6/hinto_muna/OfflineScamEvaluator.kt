package ph.pixel6.hinto_muna

import java.util.Locale

data class QuickScanResult(
    val score: Int,
    val level: String, // "high", "medium", "low"
    val topReasons: List<String>
)

/**
 * Lightweight 100% offline Kotlin mirror of Hinto Muna's PH scam rules so
 * incoming SMS notifications are evaluated instantly (<2ms) even when the
 * Flutter UI is closed.
 */
object OfflineScamEvaluator {
    private val officialDomains = setOf(
        "gcash.com", "maya.ph", "paymaya.com", "bdo.com.ph", "bpi.com.ph",
        "metrobank.com.ph", "landbank.com", "unionbankph.com", "rcbc.com",
        "securitybank.com", "pnb.com.ph", "chinabank.ph", "eastwestbanker.com",
        "psbank.com.ph", "seabank.ph", "gotyme.com.ph", "lbcexpress.com",
        "jtexpress.ph", "phlpost.gov.ph", "flashexpress.ph", "ninjavan.co",
        "shopee.ph", "lazada.com.ph", "globe.com.ph", "smart.com.ph", "dito.ph",
        "pldthome.com", "convergeict.com", "sss.gov.ph", "pagibigfund.gov.ph",
        "philhealth.gov.ph", "lto.gov.ph", "bir.gov.ph", "dswd.gov.ph",
        "pcso.gov.ph", "gov.ph", "sec.gov.ph", "bsp.gov.ph", "ntc.gov.ph",
        "cicc.gov.ph"
    )

    private val shorteners = setOf(
        "bit.ly", "tinyurl.com", "t.co", "rb.gy", "cutt.ly", "shorturl.at",
        "is.gd", "rebrand.ly", "tiny.cc", "ow.ly", "s.id", "gg.gg", "linktr.ee",
        "qrco.de", "t.ly", "v.gd", "clck.ru"
    )

    private val suspiciousTlds = setOf(
        "xyz", "top", "click", "buzz", "loan", "icu", "vip", "shop", "online",
        "site", "live", "cc", "tk", "ml", "ga", "cf", "gq", "cfd", "sbs",
        "work", "info", "rest", "monster", "pw"
    )

    private val brandKeywords = listOf(
        "gcash", "gc4sh", "maya", "paymaya", "bdo", "bpi", "metrobank",
        "unionbank", "landbank", "gotyme", "seabank", "lbc", "phlpost",
        "philpost", "jnt", "shopee", "lazada", "sss", "lto", "pagibig", "dswd"
    )

    private val urlRegex = Regex(
        """(?i)(https?://[^\s<>"]+|\b(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+(?:com\.ph|gov\.ph|org\.ph|net\.ph|ph|com|net|org|xyz|top|click|buzz|loan|icu|vip|shop|online|site|live|cc|tk|ml|ga|cf|gq|cfd|sbs|work|info|me|ly|co|at|gd|id|gg|ee|de|ru)(?:/[^\s<>"]*)?\b)"""
    )
    private val ipv4Regex = Regex("""^\d{1,3}(\.\d{1,3}){3}$""")

    private val otpTerms = Regex("""\b(otp|mpin|one[- ]time\s*(pin|code|password)|pin\s*code|verification\s*code|6[- ]digit|password|cvv)\b""")
    private val otpAskCues = Regex("""\b(send|isend|reply|ibigay|give|enter|ilagay|input|share|ishare|provide|confirm|verify|submit)\b""")
    private val otpLegitGuard = Regex("""\b(never\s+share|do\s+not\s+share|don't\s+share|huwag\s+ibigay|wag\s+ibigay|will\s+never\s+ask)\b""")

    private val urgencyRegex = Regex("""\b(suspended|masu-?suspend|blocked|ma-?block|deactivated|locked|terminated|restricted|frozen|within\s+\d+\s*(hours?|hrs?|oras)|loob\s+ng\s+\d+\s*oras|immediately|urgent|act\s+now|verify\s+now|final\s+warning|huling\s+babala|warrant|legal\s+action|expire\s+today)\b""")
    private val prizeRegex = Regex("""\b(nanalo|you\s+won|winner|napili|congratulations|raffle|jackpot|ayuda|cash\s+grant|dswd|pcso|claim\s+now|i-?claim|premyo|libreng\s+pera)\b""")
    private val parcelRegex = Regex("""\b(parcel|package|delivery|padala|courier|lbc|j&t|jnt|phlpost|philpost|customs|warehouse|incomplete\s+address|redelivery|cod\s+fee)\b""")
    private val familyNewNumRegex = Regex("""\b(bagong\s+number|new\s+number|new\s+sim|bagong\s+sim|nasira\s+phone|nawala\s+phone|palit\s+number)\b""")
    private val moneyAskRegex = Regex("""\b(pahiram|padala|send\s+money|gcash|emergency|ospital|clinic|utang|pangbayad|transfer|load)\b""")
    private val jobRegex = Regex("""\b(like\s+and\s+earn|subscribe\s+and\s+earn|part[- ]?time|work\s+from\s+home|wfh|daily\s+income|kita\s+araw|easy\s+task|online\s+task|hiring)\b""")
    private val messagingPivotRegex = Regex("""\b(telegram|t\.me|whatsapp|wa\.me|viber|contact\s+hr|hr\s+manager)\b""")
    private val investRegex = Regex("""\b(double\s+your\s+money|doble\s+ang\s+pera|doble\s+puhunan|guaranteed\s+(return|profit)|siguradong\s+kita|walang\s+talo|balik\s+puhunan|crypto\s+signal|trading\s+bot)\b""")
    private val financialRegex = Regex("""\b(gcash|maya|paymaya|bdo|bpi|metrobank|unionbank|landbank|gotyme|seabank|bank|account|wallet|payment|bayad|fee|pera|php|peso)\b""")

    fun evaluate(rawText: String): QuickScanResult {
        val text = rawText.lowercase(Locale.ROOT).trim()
        if (text.isEmpty()) return QuickScanResult(0, "low", emptyList())

        val hosts = extractHosts(text)
        val nonOfficialHosts = hosts.filterNot { isOfficialHost(it) }
        val hasShortener = hosts.any { h -> shorteners.any { h == it || h.endsWith(".$it") } }

        var score = 0
        val reasons = mutableListOf<String>()

        // 1. Fake / lookalike domain (40)
        val hasFakeDomain = nonOfficialHosts.any { host ->
            if (ipv4Regex.matches(host)) return@any true
            val tld = host.substringAfterLast('.', "")
            if (suspiciousTlds.contains(tld)) return@any true
            val compact = host.replace("-", "").replace("_", "")
            brandKeywords.any { compact.contains(it) }
        }
        if (hasFakeDomain) {
            score += 40
            reasons.add("Fake or lookalike website link")
        }

        // 2. OTP / MPIN / password request with legit-OTP guard (50)
        if (otpTerms.containsMatchIn(text)) {
            val isLegitSelfProtect = otpLegitGuard.containsMatchIn(text) && nonOfficialHosts.isEmpty() && !otpAskCues.containsMatchIn(text.replace(otpLegitGuard, ""))
            if (!isLegitSelfProtect && (otpAskCues.containsMatchIn(text) || nonOfficialHosts.isNotEmpty())) {
                score += 50
                reasons.add("Asks for OTP, PIN, or password")
            }
        }

        // 3. New number + money ask (35)
        if (familyNewNumRegex.containsMatchIn(text) && moneyAskRegex.containsMatchIn(text)) {
            score += 35
            reasons.add("\"New number\" money request")
        }

        // 4. Investment doubling (35)
        if (investRegex.containsMatchIn(text)) {
            score += 35
            reasons.add("Guaranteed profit / money doubling")
        }

        // 5. Prize / ayuda bait (30)
        if (prizeRegex.containsMatchIn(text) && (nonOfficialHosts.isNotEmpty() || hasShortener || text.contains("claim") || text.contains("otp") || text.contains("nanalo"))) {
            score += 30
            reasons.add("Prize or ayuda bait")
        }

        // 6. Parcel fee + link (30)
        if (parcelRegex.containsMatchIn(text) && (nonOfficialHosts.isNotEmpty() || text.contains("fee") || text.contains("bayad") || text.contains("pay"))) {
            score += 30
            reasons.add("Parcel redelivery fee / link")
        }

        // 7. Job / task scam (30)
        if (jobRegex.containsMatchIn(text) && messagingPivotRegex.containsMatchIn(text)) {
            score += 30
            reasons.add("Task / Telegram job scam")
        }

        // 8. Urgency / suspension threat (25)
        if (urgencyRegex.containsMatchIn(text)) {
            score += 25
            reasons.add("Urgency or account suspension threat")
        }

        // 9. Shortened link + action context (25)
        if (hasShortener && (financialRegex.containsMatchIn(text) || prizeRegex.containsMatchIn(text) || parcelRegex.containsMatchIn(text) || urgencyRegex.containsMatchIn(text))) {
            score += 25
            reasons.add("Hidden shortened link")
        }

        // 10. Non-official link in financial context (15)
        if (nonOfficialHosts.isNotEmpty() && financialRegex.containsMatchIn(text)) {
            score += 15
            reasons.add("Unofficial link in financial message")
        }

        val level = when {
            score >= 50 -> "high"
            score >= 20 -> "medium"
            else -> "low"
        }
        return QuickScanResult(
            score = score.coerceAtMost(100),
            level = level,
            topReasons = reasons.take(3)
        )
    }

    private fun extractHosts(text: String): List<String> {
        return urlRegex.findAll(text).mapNotNull { match ->
            var token = match.value.trimEnd('.', ',', ';', ')', ']', '!', '?')
            if (!token.startsWith("http://") && !token.startsWith("https://")) {
                token = "https://$token"
            }
            val host = try {
                android.net.Uri.parse(token).host?.lowercase(Locale.ROOT)
            } catch (_: Exception) {
                null
            } ?: return@mapNotNull null
            host.removePrefix("www.").takeIf { it.contains('.') }
        }.distinct().toList()
    }

    private fun isOfficialHost(host: String): Boolean {
        return officialDomains.any { host == it || host.endsWith(".$it") }
    }
}
