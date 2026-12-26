package ph.pixel6.hinto_muna

import java.net.URI
import java.util.Locale
import kotlin.math.ln

data class QuickScanResult(
    val score: Int,
    val level: String, // "high", "medium", "low"
    val topReasons: List<String>
)

/**
 * 100% offline Kotlin exact mirror of Guardia's Dart `ScamAnalyzer` + `UrlInspector`
 * (`assets/rules/scam_rules_ph.json` v2.1.0) so background Android SMS notifications
 * and in-app Inspect verdicts produce identical scores and risk levels.
 *
 * Parity is enforced by `OfflineScamEvaluatorParityTest.kt` and `test/rules_engine_test.dart`
 * against the shared fixture `test/fixtures/scam_parity_cases.json`.
 */
object OfflineScamEvaluator {
    private data class BrandDomainEntry(
        val key: String,
        val officialDomains: List<String>,
        val aliases: List<String>,
        val domainTokens: List<String>,
        val category: String
    ) {
        val isFinancial: Boolean
            get() = category == "ewallet" || category == "bank" || category == "crypto"
    }

    // 110 official & everyday safe domains synced with assets/rules/scam_rules_ph.json v2.1.0
    private val officialDomains = setOf(
        "gcash.com", "maya.ph", "paymaya.com", "bdo.com.ph", "bpi.com.ph",
        "metrobank.com.ph", "landbank.com", "unionbankph.com", "rcbc.com",
        "securitybank.com", "pnb.com.ph", "chinabank.ph", "eastwestbanker.com",
        "psbank.com.ph", "seabank.ph", "gotyme.com.ph", "cimbbank.com.ph",
        "tonikbank.com", "aub.com.ph", "bankcom.com.ph", "coins.ph",
        "lbcexpress.com", "jtexpress.ph", "phlpost.gov.ph", "flashexpress.ph",
        "ninjavan.co", "shopee.ph", "lazada.com.ph", "globe.com.ph",
        "smart.com.ph", "dito.ph", "pldthome.com", "convergeict.com",
        "meralco.com.ph", "mayniladwater.com.ph", "manilawater.com",
        "sss.gov.ph", "pagibigfund.gov.ph", "philhealth.gov.ph", "lto.gov.ph",
        "bir.gov.ph", "dswd.gov.ph", "pcso.gov.ph", "nbi.gov.ph",
        "comelec.gov.ph", "gov.ph", "sec.gov.ph", "bsp.gov.ph", "ntc.gov.ph",
        "cicc.gov.ph", "easytrip.ph", "autosweeprfid.com", "mmda.gov.ph",
        "etravel.gov.ph", "dfa.gov.ph", "passport.gov.ph", "philsys.gov.ph",
        "egov.gov.ph", "pagcor.ph", "npc.gov.ph", "pnp.gov.ph",
        "paypal.com", "wise.com", "westernunion.com",
        "remitly.com", "binance.com", "coinbase.com", "okx.com", "bybit.com",
        "metamask.io", "trustwallet.com", "apple.com", "icloud.com",
        "google.com", "microsoft.com", "live.com", "office.com", "office365.com",
        "facebook.com", "instagram.com", "meta.com", "tiktok.com",
        "netflix.com", "spotify.com", "amazon.com", "temu.com", "dhl.com",
        "fedex.com", "ups.com", "usps.com",
        "youtube.com", "youtu.be", "github.com", "wikipedia.org",
        "reddit.com", "linkedin.com", "x.com", "twitter.com", "zoom.us",
        "viber.com", "whatsapp.com", "messenger.com", "grab.com",
        "foodpanda.ph", "angkas.com", "philippineairlines.com",
        "cebupacificair.com", "airasia.com", "smstore.com", "jollibee.com.ph"
    )

    // 70 PH & global brand definitions synced 1:1 with assets/rules/scam_rules_ph.json v2.1.0
    private val brandDomains: List<BrandDomainEntry> = listOf(
        BrandDomainEntry("gcash", listOf("gcash.com"), listOf("gcash", "g-cash", "g cash"), listOf("gcash"), "ewallet"),
        BrandDomainEntry("maya", listOf("maya.ph", "paymaya.com"), listOf("maya", "paymaya", "pay-maya"), listOf("maya", "paymaya"), "ewallet"),
        BrandDomainEntry("coinsph", listOf("coins.ph"), listOf("coins.ph", "coinsph"), listOf("coinsph"), "ewallet"),
        BrandDomainEntry("bdo", listOf("bdo.com.ph"), listOf("bdo", "bdo unibank", "banco de oro", "bdo pay", "bdo rewards"), listOf("bdo", "bdounibank", "bdopay"), "bank"),
        BrandDomainEntry("bpi", listOf("bpi.com.ph"), listOf("bpi", "bank of the philippine islands", "vybe by bpi"), listOf("bpi", "bpiexpress", "bpionline"), "bank"),
        BrandDomainEntry("metrobank", listOf("metrobank.com.ph"), listOf("metrobank", "metrobank card"), listOf("metrobank"), "bank"),
        BrandDomainEntry("unionbank", listOf("unionbankph.com"), listOf("unionbank", "union bank"), listOf("unionbank", "unionbankph"), "bank"),
        BrandDomainEntry("landbank", listOf("landbank.com"), listOf("landbank", "land bank", "iaccess"), listOf("landbank", "iaccess"), "bank"),
        BrandDomainEntry("rcbc", listOf("rcbc.com"), listOf("rcbc", "rcbc pulz", "rcbc bankard"), listOf("rcbc", "rcbcpulz"), "bank"),
        BrandDomainEntry("securitybank", listOf("securitybank.com"), listOf("security bank", "securitybank"), listOf("securitybank"), "bank"),
        BrandDomainEntry("pnb", listOf("pnb.com.ph"), listOf("pnb", "philippine national bank"), listOf("pnb"), "bank"),
        BrandDomainEntry("chinabank", listOf("chinabank.ph"), listOf("chinabank", "china bank"), listOf("chinabank"), "bank"),
        BrandDomainEntry("eastwest", listOf("eastwestbanker.com"), listOf("eastwest", "eastwest bank", "east west bank", "komo"), listOf("eastwest", "eastwestbanker"), "bank"),
        BrandDomainEntry("psbank", listOf("psbank.com.ph"), listOf("psbank", "ps bank"), listOf("psbank"), "bank"),
        BrandDomainEntry("gotyme", listOf("gotyme.com.ph"), listOf("gotyme", "go tyme", "gotyme bank"), listOf("gotyme"), "bank"),
        BrandDomainEntry("seabank", listOf("seabank.ph"), listOf("seabank", "sea bank"), listOf("seabank"), "bank"),
        BrandDomainEntry("cimb", listOf("cimbbank.com.ph"), listOf("cimb", "cimb bank", "gsave by cimb", "revi credit"), listOf("cimb", "cimbbank"), "bank"),
        BrandDomainEntry("tonik", listOf("tonikbank.com"), listOf("tonik", "tonik bank"), listOf("tonik", "tonikbank"), "bank"),
        BrandDomainEntry("aub", listOf("aub.com.ph"), listOf("aub", "asia united bank", "hellomoney"), listOf("aub", "hellomoney"), "bank"),
        BrandDomainEntry("bankcom", listOf("bankcom.com.ph"), listOf("bankcom", "bank of commerce"), listOf("bankcom"), "bank"),
        BrandDomainEntry("lbc", listOf("lbcexpress.com"), listOf("lbc", "lbc express"), listOf("lbc", "lbcexpress"), "courier"),
        BrandDomainEntry("jnt", listOf("jtexpress.ph"), listOf("j&t", "j & t", "jnt", "jtexpress", "j&t express"), listOf("jnt", "jtexpress", "jntexpress"), "courier"),
        BrandDomainEntry("phlpost", listOf("phlpost.gov.ph"), listOf("phlpost", "phl post"), listOf("phlpost"), "courier"),
        BrandDomainEntry("philpost", listOf("phlpost.gov.ph"), listOf("philpost", "phil post", "philippine postal"), listOf("philpost"), "courier"),
        BrandDomainEntry("flashexpress", listOf("flashexpress.ph"), listOf("flash express", "flashexpress"), listOf("flashexpress"), "courier"),
        BrandDomainEntry("ninjavan", listOf("ninjavan.co"), listOf("ninja van", "ninjavan"), listOf("ninjavan"), "courier"),
        BrandDomainEntry("dhl", listOf("dhl.com"), listOf("dhl", "dhl express"), listOf("dhl", "dhlexpress"), "courier"),
        BrandDomainEntry("fedex", listOf("fedex.com"), listOf("fedex", "fed ex"), listOf("fedex"), "courier"),
        BrandDomainEntry("ups", listOf("ups.com"), listOf("ups delivery", "ups parcel", "ups express", "ups package"), listOf("ups"), "courier"),
        BrandDomainEntry("usps", listOf("usps.com"), listOf("usps", "u.s. postal"), listOf("usps"), "courier"),
        BrandDomainEntry("shopee", listOf("shopee.ph"), listOf("shopee", "shopeepay", "spaylater"), listOf("shopee", "shopeepay"), "ecommerce"),
        BrandDomainEntry("lazada", listOf("lazada.com.ph"), listOf("lazada", "lazpay", "lazwallet", "lazpaylater"), listOf("lazada", "lazpay"), "ecommerce"),
        BrandDomainEntry("amazon", listOf("amazon.com"), listOf("amazon", "amazon prime"), listOf("amazon", "amzn"), "ecommerce"),
        BrandDomainEntry("temu", listOf("temu.com"), listOf("temu"), listOf("temu"), "ecommerce"),
        BrandDomainEntry("sss", listOf("sss.gov.ph"), listOf("sss", "social security system"), listOf("sss"), "government"),
        BrandDomainEntry("lto", listOf("lto.gov.ph"), listOf("lto", "ltms", "land transportation office"), listOf("lto", "ltms"), "government"),
        BrandDomainEntry("pagibig", listOf("pagibigfund.gov.ph"), listOf("pag-ibig", "pagibig", "pag ibig", "hdmf"), listOf("pagibig", "pagibigfund"), "government"),
        BrandDomainEntry("philhealth", listOf("philhealth.gov.ph"), listOf("philhealth"), listOf("philhealth"), "government"),
        BrandDomainEntry("bir", listOf("bir.gov.ph"), listOf("bir", "bureau of internal revenue"), listOf("bir"), "government"),
        BrandDomainEntry("dswd", listOf("dswd.gov.ph"), listOf("dswd"), listOf("dswd"), "government"),
        BrandDomainEntry("pcso", listOf("pcso.gov.ph"), listOf("pcso"), listOf("pcso"), "government"),
        BrandDomainEntry("nbi", listOf("nbi.gov.ph"), listOf("nbi", "nbi clearance", "national bureau of investigation"), listOf("nbi"), "government"),
        BrandDomainEntry("ntc", listOf("ntc.gov.ph"), listOf("ntc", "national telecommunications commission"), listOf("ntc"), "government"),
        BrandDomainEntry("meralco", listOf("meralco.com.ph"), listOf("meralco", "meralco online"), listOf("meralco"), "utility"),
        BrandDomainEntry("maynilad", listOf("mayniladwater.com.ph"), listOf("maynilad", "maynilad water"), listOf("maynilad"), "utility"),
        BrandDomainEntry("manilawater", listOf("manilawater.com"), listOf("manila water", "manilawater"), listOf("manilawater"), "utility"),
        BrandDomainEntry("globe", listOf("globe.com.ph"), listOf("globe", "globe telecom", "globeone", "globe rewards"), listOf("globe", "globeone", "globetelecom"), "telco"),
        BrandDomainEntry(
            "smart",
            listOf("smart.com.ph"),
            listOf(
                "smart communications", "smart telecom", "smart gigalife", "smart postpaid",
                "smart prepaid", "smart sim", "smart rewards", "smart points", "gigapoints"
            ),
            listOf("smart", "gigalife", "gigapoints"),
            "telco"
        ),
        BrandDomainEntry("pldt", listOf("pldthome.com"), listOf("pldt", "pldt home"), listOf("pldt", "pldthome"), "telco"),
        BrandDomainEntry("dito", listOf("dito.ph"), listOf("dito telecommunity", "dito sim", "dito postpaid", "dito prepaid"), listOf("dito"), "telco"),
        BrandDomainEntry("converge", listOf("convergeict.com"), listOf("converge ict", "converge fiberx"), listOf("convergeict"), "telco"),
        BrandDomainEntry("paypal", listOf("paypal.com"), listOf("paypal", "pay pal"), listOf("paypal"), "bank"),
        BrandDomainEntry("wise", listOf("wise.com"), listOf("wise transfer", "transferwise", "wise account", "wise card"), listOf("wise", "transferwise"), "bank"),
        BrandDomainEntry("westernunion", listOf("westernunion.com"), listOf("western union", "westernunion"), listOf("westernunion"), "bank"),
        BrandDomainEntry("remitly", listOf("remitly.com"), listOf("remitly"), listOf("remitly"), "bank"),
        BrandDomainEntry("binance", listOf("binance.com"), listOf("binance", "binance pay", "binance p2p"), listOf("binance"), "crypto"),
        BrandDomainEntry("coinbase", listOf("coinbase.com"), listOf("coinbase"), listOf("coinbase"), "crypto"),
        BrandDomainEntry("okx", listOf("okx.com"), listOf("okx", "okx wallet"), listOf("okx"), "crypto"),
        BrandDomainEntry("bybit", listOf("bybit.com"), listOf("bybit"), listOf("bybit"), "crypto"),
        BrandDomainEntry("metamask", listOf("metamask.io"), listOf("metamask", "meta mask"), listOf("metamask"), "crypto"),
        BrandDomainEntry("trustwallet", listOf("trustwallet.com"), listOf("trust wallet", "trustwallet"), listOf("trustwallet"), "crypto"),
        BrandDomainEntry("apple", listOf("apple.com", "icloud.com"), listOf("apple id", "icloud", "apple pay", "find my iphone", "apple support"), listOf("appleid", "icloud", "findmy", "applepay"), "tech"),
        BrandDomainEntry("google", listOf("google.com"), listOf("google account", "gmail security", "google pay", "google workspace"), listOf("googleaccount", "gmailsecurity"), "tech"),
        BrandDomainEntry("microsoft", listOf("microsoft.com", "live.com", "office.com", "office365.com"), listOf("microsoft 365", "microsoft account", "outlook security", "onedrive"), listOf("microsoft", "office365", "onedrive"), "tech"),
        BrandDomainEntry("meta", listOf("facebook.com", "instagram.com", "meta.com"), listOf("meta business", "meta support", "facebook page", "facebook security", "instagram support"), listOf("facebook", "instagram", "meta"), "social"),
        BrandDomainEntry("tiktok", listOf("tiktok.com"), listOf("tiktok shop", "tiktok creator", "tiktok support", "tiktok account"), listOf("tiktok"), "social"),
        BrandDomainEntry("netflix", listOf("netflix.com"), listOf("netflix"), listOf("netflix"), "subscription"),
        BrandDomainEntry("spotify", listOf("spotify.com"), listOf("spotify"), listOf("spotify"), "subscription"),
        BrandDomainEntry("easytrip", listOf("easytrip.ph"), listOf("easytrip", "easytrip rfid", "mpt drivehub"), listOf("easytrip"), "utility"),
        BrandDomainEntry("autosweep", listOf("autosweeprfid.com"), listOf("autosweep", "autosweep rfid"), listOf("autosweep", "autosweeprfid"), "utility"),
        BrandDomainEntry("mmda", listOf("mmda.gov.ph"), listOf("mmda", "metropolitan manila development authority"), listOf("mmda"), "government"),
        BrandDomainEntry("etravel", listOf("etravel.gov.ph"), listOf("etravel", "e-travel", "etravel ph"), listOf("etravel"), "government"),
        BrandDomainEntry("dfa", listOf("dfa.gov.ph", "passport.gov.ph"), listOf("dfa", "dfa passport", "department of foreign affairs"), listOf("dfa", "dfapassport"), "government"),
        BrandDomainEntry("philsys", listOf("philsys.gov.ph"), listOf("philsys", "national id", "ephilid"), listOf("philsys", "ephilid"), "government"),
        BrandDomainEntry("pagcor", listOf("pagcor.ph"), listOf("pagcor"), listOf("pagcor"), "government")
    )

    private val brandDomainsByKey: Map<String, BrandDomainEntry> =
        brandDomains.associateBy { it.key }

    private val brandAliasRegexes: List<Pair<BrandDomainEntry, List<Regex>>> =
        brandDomains.map { brand ->
            brand to brand.aliases.map { alias ->
                Regex("(?<![a-z0-9])${Regex.escape(alias)}(?![a-z0-9])", RegexOption.IGNORE_CASE)
            }
        }

    // 32 shorteners synced with assets/rules/scam_rules_ph.json v2.1.0
    private val shorteners = setOf(
        "bit.ly", "tinyurl.com", "t.co", "rb.gy", "cutt.ly", "cutt.us",
        "shorturl.at", "is.gd", "rebrand.ly", "tiny.cc", "ow.ly", "s.id",
        "gg.gg", "linktr.ee", "qrco.de", "t.ly", "v.gd", "clck.ru", "bl.ink",
        "buff.ly", "soo.gd", "u.to", "x.co", "t2m.io", "dub.sh", "bit.do",
        "han.gl", "zurl.co", "urlz.fr", "clk.sh", "wa.link", "short.gy"
    )

    // 10 off-platform private chat redirect hosts synced with scam_rules_ph.json v2.1.0
    private val offPlatformRedirectHosts = setOf(
        "t.me", "wa.me", "telegram.me", "telegram.dog", "chat.whatsapp.com",
        "invite.viber.com", "api.whatsapp.com", "line.me", "discord.gg",
        "signal.group"
    )

    // 18 abused free hosts / tunnels synced with assets/rules/scam_rules_ph.json v2.1.0
    private val abusedFreeHosts = setOf(
        "ngrok.io", "ngrok-free.app", "trycloudflare.com", "workers.dev",
        "pages.dev", "firebaseapp.com", "web.app", "sites.google.com",
        "forms.gle", "blogspot.com", "duckdns.org", "ddns.net", "weebly.com",
        "wixsite.com", "vercel.app", "netlify.app", "github.io", "glitch.me"
    )

    // 38 suspicious TLDs synced with assets/rules/scam_rules_ph.json v2.1.0
    private val suspiciousTlds = setOf(
        "xyz", "top", "click", "buzz", "loan", "icu", "vip", "shop", "online",
        "site", "live", "cc", "tk", "ml", "ga", "cf", "gq", "cfd", "sbs",
        "work", "info", "rest", "monster", "pw", "xin", "mom", "quest",
        "bond", "cyou", "cam", "bar", "autos", "lat", "makeup", "pro",
        "store", "ru", "cn"
    )

    // Synced with UrlInspector._commonBareTlds
    private val commonBareTlds = setOf(
        "com", "net", "org", "ph", "gov", "edu", "co", "io", "app", "dev",
        "me", "ly", "gd", "gy", "at", "id", "gg", "ee", "de", "ru", "to",
        "in", "us", "uk", "sg", "asia", "biz", "pro", "link", "club", "store",
        "tech", "fun", "life", "today", "world", "space", "press", "win",
        "bid", "help", "support", "tv", "ws", "ai", "cloud", "digital",
        "agency", "center", "zone", "page", "gl", "sh", "vc", "su",
        "gle", "do", "ink", "fr", "dog", "group", "be", "bet"
    )

    // Synced with UrlInspector._ambiguousShortTlds
    private val ambiguousShortTlds = setOf(
        "at", "in", "to", "me", "id", "us", "de", "co", "do", "fr", "be"
    )

    // Synced with UrlInspector._shortBrandTokens
    private val shortBrandTokens = setOf(
        "bdo", "bpi", "lbc", "jnt", "sss", "lto", "bir", "pnb", "rcbc",
        "dswd", "pcso", "pldt", "dito", "ltms", "maya", "cimb", "aub", "nbi",
        "ntc", "dhl", "ups", "usps", "okx", "wise", "meta", "temu", "amzn",
        "mmda", "dfa", "etravel"
    )

    // Synced with UrlInspector._compoundBrandAffixes
    private val compoundBrandAffixes = setOf(
        "ph", "my", "go", "pay", "app", "web", "net", "hub", "online",
        "verify", "login", "secure", "support", "help", "care", "track",
        "express", "portal", "promo", "claim", "reward", "rewards", "bank",
        "banking", "wallet", "account", "update", "unlock", "service",
        "alert", "notice", "official", "cash", "gov", "info", "ayuda",
        "parcel", "points", "redeem", "appeal", "copyright", "customs",
        "billing", "airdrop", "recovery", "security", "rfid", "toll",
        "passport", "clearance", "violation", "ticket", "fine"
    )

    // Synced with UrlInspector._phishingHostKeywords (all 65 keywords)
    private val phishingHostKeywords = setOf(
        "verify", "verification", "login", "signin", "secure", "security",
        "unlock", "account", "update", "claim", "reward", "rewards", "ayuda",
        "redelivery", "delivery", "parcel", "track", "tracking", "kyc",
        "support", "helpdesk", "confirm", "wallet", "banking", "refund",
        "promo", "bonus", "cashout", "suspended", "reactivate", "portal",
        "pay", "billing", "violation", "notice", "copyright", "appeal",
        "trademark", "icloud", "findmy", "appleid", "invoice", "customs",
        "airdrop", "walletconnect", "seedphrase", "recovery", "disconnect",
        "disconnection", "simreg", "ncap", "subpoena", "points", "redeem",
        "rfid", "easytrip", "autosweep", "etravel", "passport", "mmda",
        "toll", "scatter", "jili", "casino", "cashin", "loan", "utang", "pagcor"
    )

    // DGA / gibberish domain detector helpers synced with UrlInspector
    private val gibberishSkipLabels = setOf(
        "www", "m", "app", "api", "cdn", "mail", "web", "pay", "gov", "ph", "com"
    )
    private val hexOnlyRegex = Regex("""^[0-9a-f]+$""")

    // Gambling host tokens synced with UrlInspector._gamblingHostTokens (46 tokens)
    private val gamblingHostTokens = setOf(
        "jili", "jiliko", "jilibet", "scatter", "phwin", "philwin",
        "bet88", "bet777", "bet99", "win777", "win888", "win999",
        "lucky777", "lucky888", "slot777", "casino", "sabong", "esabong",
        "talpak", "superace", "vip777", "vip888", "bingo777", "bingoplus",
        "colorgame", "okbet", "spin777", "747live", "phdream", "phlwin",
        "888bet", "999win", "777pub", "777jili", "jili777", "jili88",
        "jili99", "phbet", "pinasbet", "panaloko", "pesobet", "gcashbet",
        "swerte77", "swerte88", "swerte99"
    )
    private val gamblingBoundaryHostTokens = setOf("pwin", "slots", "pogo")
    private val gamblingPrefixDigitsRegex = Regex(
        """\b(?:ph|pinas|peso|lucky|win|bet|vip|slot|jili|spin|mega|super|rich|king|ace)(\d{2,4})\b""",
        RegexOption.IGNORE_CASE
    )
    private val gamblingDigitsSuffixRegex = Regex(
        """\b\d{2,4}(?:ph|win|bet|jili|slot|vip|casino|sabong)\b""",
        RegexOption.IGNORE_CASE
    )
    private val gamblingGluedDigitsSuffixRegex = Regex(
        """(?:^|[^0-9])\d{2,4}(?:ph|win|bet|jili|slot|vip|casino|sabong)$""",
        RegexOption.IGNORE_CASE
    )

    private val zeroWidthEvasionRegex = Regex("[\u200B-\u200F\u2060\uFEFF\u00AD]")

    // 3-pass URL extraction patterns synced with UrlInspector
    private val schemeOrWwwRegex = Regex(
        """(?:https?://|www\.)[^\s<>()"'\[\]{}]+""",
        RegexOption.IGNORE_CASE
    )
    private val bareIpRegex = Regex(
        """(?<![\w.@])(?:\d{1,3}\.){3}\d{1,3}(?::\d{1,5})?(?:/[^\s<>()"'\[\]{}]*)?(?![\w])""",
        RegexOption.IGNORE_CASE
    )
    private val bareDomainRegex = Regex(
        """(?<![\w@/.])(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+([a-z]{2,15})(?::\d{1,5})?(?:/[^\s<>()"'\[\]{}]*)?""",
        RegexOption.IGNORE_CASE
    )
    private val ipv4HostRegex = Regex("""^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$""")
    private val trailingPunctuationRegex = Regex("""[.,!?;:)\]}'"]+$""")
    private val schemePrefixRegex = Regex("""^https?://""", RegexOption.IGNORE_CASE)
    private val authoritySplitRegex = Regex("""[/?#]""")
    private val directApkUrlRegex = Regex("""\.apk(?:[?#]|$)""", RegexOption.IGNORE_CASE)

    private val ignoreCase = setOf(RegexOption.IGNORE_CASE)
    private val ignoreCaseDotAll = setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL)

    // Rule 1: OTP / MPIN / PIN / Password / CVV request (50)
    private val otpTerms = Regex(
        """\b(?:otp|one[\s-]?time[\s-]?(?:pin|pass(?:word|code)?)|mpin|m-pin|tpin|cvv|cvc|passcode|password|pin\s*code|atm\s*pin|(?:4|6)[\s-]?digit\s*(?:pin|code)|verification\s*code|security\s*code|secret\s*code|login\s*details|login\s*credentials)\b|\b(?:your|ang|ng|yung|ung)\s+pin\b|\bpin\s+(?:mo|nyo|niyo|number)\b""",
        ignoreCase
    )
    private val otpLegitGuard = Regex(
        """\b(?:never|do\s+not|don'?t|huwag(?:\s+po)?|wag(?:\s+po)?)\s+(?:ever\s+)?(?:share|give|send|disclose|reveal|tell|provide|reply|forward|enter|ibigay|i-?share|i-?send|sabihin|ipasa)\b[^.!?\n]*|\bwill\s+never\s+ask\b[^.!?\n]*""",
        ignoreCase
    )
    private val otpAskCues = Regex(
        """\b(?:send|isend|i-?send|paki-?send|pakisend|reply(?:\s+with)?|ireply|i-?reply|paki-?reply|share|ishare|i-?share|give(?:\s+us|\s+me)?|ibigay|paki-?bigay|pakibigay|enter|ienter|i-?enter|input|type|i-?type|submit|provide|key\s+in|tell\s+(?:us|me)|sabihin|ipasa|i-?pasa|forward|i-?forward|ilagay|lagay|fill\s+(?:in|out)|kailangan\s+(?:ang|ng|namin)\s+(?:otp|pin|mpin|password|code|cvv)|need\s+(?:your|the)\s+(?:otp|pin|mpin|password|code|cvv)|(?:confirm|verify)\s+(?:your|the)\s+(?:otp|pin|mpin|password|code|cvv))\b""",
        ignoreCase
    )

    // Rule 1a: Crypto seed phrase / wallet drainer trap (50)
    private val seedPhraseRegex = Regex(
        """\b(?:seed\s*phrase|secret\s+recovery\s+phrase|recovery\s+phrase|mnemonic\s+phrase|private\s+key|(?:12|24)[\s-]?word\s+(?:phrase|seed|recovery|backup))\b""",
        ignoreCase
    )
    private val seedContextRegex = Regex(
        """\b(?:import|restore|verify|confirm|sync|wallet|metamask|trust\s*wallet|binance|coinbase|okx|bybit|coins\.ph)\b""",
        ignoreCase
    )
    private val walletDrainerRegex = Regex(
        """\b(?:connect\s+(?:your\s+)?wallet|validate\s+(?:your\s+)?wallet|sync(?:hronize)?\s+(?:your\s+)?wallet|rectify\s+(?:your\s+)?wallet|claim\s+(?:your\s+)?(?:airdrop|tokens?|usdt|eth|btc|bonus)|wallet\s+compromised|unauthorized\s+withdrawal\s+(?:of|from)\s+(?:\d|usdt|btc|eth|binance|coinbase|okx|bybit))\b""",
        ignoreCase
    )
    private val cryptoCueRegex = Regex(
        """\b(?:airdrop|metamask|trust\s*wallet|binance|coinbase|okx|bybit|usdt|trc20|erc20|web3|defi)\b""",
        ignoreCase
    )

    // Rule 1b: Malicious .apk installer / sideloading lure (45)
    private val apkFileRegex = Regex(
        """(?:https?://[^\s<>"]+?\.apk(?:[?#][^\s<>"]*)?|\b[a-z0-9][a-z0-9._-]{1,60}\.apk\b)""",
        ignoreCase
    )
    private val apkInstallCueRegex = Regex(
        """\b(?:download|i-?download|idownload|install|i-?install|iinstall|update|i-?update|sideload|open\s+the\s+file|buksan\s+ang\s+file|allow\s+unknown|install\s+unknown\s+apps?|unknown\s+sources?|accessibility(?:\s+permission|\s+service|\s+access)?)\b""",
        ignoreCase
    )
    private val sideloadLureRegex = Regex(
        """\b(?:install\s+unknown\s+apps?|allow\s+(?:from\s+this\s+source|unknown\s+sources?)|enable\s+accessibility(?:\s+permission|\s+service)?|accessibility\s+permission)\b""",
        ignoreCase
    )

    // Rule 1c: Remote access / screen-share trap (50)
    private val remoteAppRegex = Regex(
        """\b(?:anydesk|any\s*desk|teamviewer|team\s*viewer|rustdesk|quicksupport|airdroid|ultraviewer|splashtop|screen[\s-]?shar(?:e|ing))\b""",
        ignoreCase
    )
    private val remoteScamActionRegex = Regex(
        """\b(?:install|i-?install|download|i-?download|code|address|9[\s-]?digit|id\s+number|bank|bangko|fraud|unauthorized|cancel\s+(?:the\s+)?(?:charge|transaction|transfer)|refund|support|agent|helpdesk|verify|secure\s+your\s+account|gcash|maya|bdo|bpi|unionbank|metrobank|security\s*bank|paypal)\b""",
        ignoreCase
    )

    // Rule 2b: Dangerous executable payloads for url_obfuscation_threat (40)
    private val dangerousPayloadExtRegex = Regex(
        """(?:https?://[^\s<>"]+?\.(?:exe|scr|msi|bat|cmd|ps1|vbs|jar|dmg)(?:[?#][^\s<>"]*)?|\b[a-z0-9][a-z0-9._-]{1,60}\.(?:exe|scr|msi|bat)\b)""",
        ignoreCase
    )

    // Rule 2c: Online gambling / scatter / JILI detector (+40 full / +25 soft)
    private val gamblingStrongBrandOrCueRegex = Regex(
        """\b(?:jili|jiliko|jilibet|pg\s*soft|super\s*ace|golden\s*empire|fortune\s*gems|unli[\s-]?scatter|scatter(?:\s+(?:game|slot|slots|bonus|promo|win|dito|na|now))?|online\s*casino|live\s*casino|e[\s-]?sabong|online\s*sabong|talpak(?:an)?|color\s*game|tongits\s*(?:cash|online|bet)|slot\s*machine|jili\s*slots?|online\s*slots?|pogo|vip\s+agent|casino\s+agent|panaloko|phwin|philwin|phlwin|phdream|okbet|747\s*live|bingo\s*plus|bingoplus)\b""",
        ignoreCase
    )
    private val gamblingGeneralCueRegex = Regex(
        """\b(?:scatter|slots?|casino|sabong|talpak|roulette|baccarat|betting|taya\s+na|bet\s+now)\b""",
        ignoreCase
    )
    private val gamblingPromoHookRegex = Regex(
        """\b(?:free\s*(?:p|php|₱)?\s*(?:50|88|100|128|150|188|200|288|300|500|777|888|1000|bonus|credit|credits|spin|spins|coins?)|unli[\s-]?(?:scatter|cash[\s-]?out|withdrawal|bonus|panalo|spin)|first\s+deposit\s+bonus|welcome\s+bonus|rebate|cash[\s-]?in|cash[\s-]?out|withdraw\s+(?:via|thru|through|sa)\s+(?:gcash|maya)|gcash\s+(?:cash[\s-]?in|cash[\s-]?out|deposit|payout)|auto\s*cash[\s-]?out|register\s+(?:now|here|na|dito)|claim\s+(?:free|bonus|now)|vip\s+(?:agent|bonus|member|slot|code)|malambot\s+(?:ang\s+)?(?:slot|scatter|jili)|paldo|taya\s+na|bet\s+now|mag[\s-]?deposit|min(?:imum)?\s*deposit)\b""",
        ignoreCase
    )

    // Rule 2e: Predatory OLA loan link / debt-shaming harassment (35)
    private val unsolicitedLoanOfferRegex = Regex(
        """\b(?:pre[\s-]?approved\s+(?:cash\s+)?loan|instant\s+(?:cash\s+)?loan|fast\s+cash\s+loan|zero[\s-]?collateral|no[\s-]?collateral|walang\s+kolateral|approved\s+loan\s+limit|loan\s+limit\s+(?:of|up\s+to)|mabilis\s+na\s+pautang|pautang\s+online|cash\s+loan\s+(?:approved|ready|up\s+to)|online\s+(?:cash\s+)?loan.{0,40}(?:valid\s+id|5\s*mins?|instant|fast|no\s+collateral|zero\s+collateral)|withdraw\s+your\s+(?:approved\s+)?loan|loan\s+disbursement\s+ready)\b""",
        ignoreCaseDotAll
    )
    private val loanActionCueRegex = Regex(
        """\b(?:apply\s+now|claim\s+now|withdraw\s+now|download|install|click|register|pindutin|buksan|valid\s+id\s+lang|5\s*mins?\s+approval|instant\s+approval)\b""",
        ignoreCase
    )
    private val olaHarassmentShamingRegex = Regex(
        """\b(?:(?:contact|text|message|call|i-?te-?text|itetext|ititext|i-?text|itext|tawagan)\s+(?:all\s+)?(?:your\s+|ang\s+lahat\s+ng\s+|lahat\s+ng\s+)?(?:contacts?|phonebook|contact\s+list|employer|co[\s-]?workers?|katrabaho|family)|(?:post|i-?post|ipost)\s+(?:your\s+|namin\s+ang\s+)?(?:id|selfie|photo|picture|face|mukha|pangalan|name)\b.{0,45}\b(?:fb|facebook|social\s+media|group|page|online|scammer)|(?:fb|facebook)\s+shaming|barangay\s+shaming|ipapa-?barangay|ipapahiya|ipahiya|wanted\s+poster|scammer\s+post|(?:overdue|unpaid|ola)\s+(?:loan|utang|debt|balance)\b.{0,65}\b(?:phonebook|contact\s+list|contacts?|facebook|fb|barangay|estafa|small\s+claims|warrant|pulis|police|shame|ipapahiya|post\s+your)|(?:estafa|small\s+claims)\b.{0,55}\b(?:loan|utang|overdue|unpaid|debt|bayad|pay\s+today|settle\s+today))\b""",
        ignoreCaseDotAll
    )

    // Rule 2f: Wrong-send refund trap & money mule recruitment (35)
    private val wrongSendCueRegex = Regex(
        """\b(?:na[\s-]?wrong\s*send|wrong\s*send|maling\s+(?:send|padala|transfer|number)|nagkamali\s+(?:ng\s+)?(?:send|padala|transfer)|accidentally\s+(?:sent|transferred)|sent\s+(?:money|cash|funds|gcash|maya|(?:p|php|₱)\s*\d[\d,]*)\b.{0,35}\b(?:by\s+mistake|accidentally|wrong\s+number|wrong\s+account))\b""",
        ignoreCaseDotAll
    )
    private val wrongSendRefundCueRegex = Regex(
        """\b(?:paki-?balik|pakibalik|ibalik|i-?balik|balik\s+(?:mo|po|nyo|niyo|lang|naman)|refund|send\s+(?:it\s+)?back|return\s+(?:the\s+)?(?:money|cash|funds|amount)|paki-?send\s+(?:sa|dito|back)|ibang\s+number|different\s+number|another\s+number|isa\s+kong\s+number|gcash|maya|bank|transfer|pera)\b|(?:p|php|₱)\s*\d[\d,]*""",
        ignoreCase
    )
    private val moneyMuleOfferRegex = Regex(
        """\b(?:(?:rent(?:ing)?|buy(?:ing)?|bilhin|bibilhin|upa(?:han)?|pa-?upa|hiram(?:in)?|looking\s+for|need(?:ed)?|paying\s+(?:p|php|₱)?\s*\d[\d,]*)\b.{0,50}\b(?:verified\s+)?(?:gcash|g-cash|maya|paymaya|gotyme|seabank|bdo|bpi|unionbank|bank|e-?wallet|crypto|binance)\s+accounts?|(?:verified\s+)?(?:gcash|g-cash|maya|paymaya|gotyme|seabank|bank|e-?wallet)\s+accounts?\b.{0,45}\b(?:for\s+rent|rent(?:ing)?|for\s+sale|buy(?:ing)?|bilhin|upahan|pa-?upa|weekly|daily|monthly|passive\s+income|commission|we\s+pay)|(?:use|gamitin)\s+(?:your|ang)\s+(?:gcash|maya|bank)\s+account\s+(?:to\s+receive|para\s+tumanggap|for\s+payouts|for\s+commission)|money\s+mule|account\s+rental|gcash\s+rental|bank\s+account\s+rental|rent\s+(?:your|a)\s+(?:verified\s+)?(?:gcash|maya|bank))\b""",
        ignoreCaseDotAll
    )

    // Rule 3: Prize / Raffle / Ayuda Bait (30)
    private val strongPrizeRegex = Regex(
        """\b(?:congratulations|congrats|binabati\s+ka)\b.{0,90}\b(?:nanalo|panalo|won|winner|napili|selected|premyo|prize|raffle|ayuda|cash|jackpot|reward|bonus)\b|\b(?:nanalo|panalo)\s+(?:ka|po\s+kayo|ang\s+number|ang\s+sim|ng\s+(?:p|php|₱)?\s*\d)|\b(?:napili|selected|chosen)\s+(?:ang\s+)?(?:number|sim|mobile|cellphone|account)\b""",
        ignoreCaseDotAll
    )
    private val prizeWordRegex = Regex(
        """\b(?:ayuda|cash\s+grant|cash\s+assistance|cash\s+prize|grand\s+prize|raffle|jackpot|sweepstakes|premyo|giveaway|unclaimed\s+(?:prize|reward|bonus)|lucky\s+winner|relief\s+payout|pcso\s+(?:draw|winner|prize|raffle)|dswd\s+(?:ayuda|grant|payout|cash)|loyalty\s+points?\s+(?:expir|redeem|claim))\b""",
        ignoreCase
    )
    private val prizeBaitActionRegex = Regex(
        """\b(?:claim|i-?claim|iclaim|redeem|i-?redeem|winner|nanalo|napili|processing\s+fee|clearance\s+fee|tax\s+fee|delivery\s+fee|bayad|otp|register\s+now|p\s*\d[\d,]*|php\s*\d[\d,]*|₱\s*\d[\d,]*)\b""",
        ignoreCase
    )

    // Rule 3b: Bank / telco expiring points & rewards smishing (35)
    private val pointsRewardCueRegex = Regex(
        """\b(?:(?:credit\s+card|bank|bdo|bpi|metrobank|unionbank|rcbc|security\s*bank|eastwest|globe|smart|maya|gcash|loyalty|reward|rewards|giga)\s*points?|giga\s*points|globe\s+rewards|bdo\s+rewards|bpi\s+points|mabuhay\s+miles|reward\s+balance)\b""",
        ignoreCase
    )
    private val pointsRedeemExpiryRegex = Regex(
        """\b(?:expir(?:e|es|ing)|mag-?e?expire|forfeit(?:ed)?|redeem|i-?redeem|claim\s+(?:your\s+)?(?:gift|points?|reward|cashback)|exchange\s+(?:for|your)|convert\s+to\s+cash)\b""",
        ignoreCase
    )

    // Rule 3c: Government, LTO/MMDA, RFID toll, eTravel/DFA & utility disconnection impersonation (35)
    private val govUtilityThreatRegex = Regex(
        """\b(?:traffic\s+violation|unpaid\s+(?:(?:p|php|₱)\s*\d[\d,.]*\s+)?(?:violation|fine|ticket|penalty|toll(?:\s+(?:fee|balance))?|rfid(?:\s+balance)?|electricity|water|bill|tax)|ncap\s+(?:violation|notice|fine)|mmda\s+(?:violation|ticket|fine|notice|ncap|no[\s-]?contact)|driver'?s?\s+license\s+(?:will\s+be\s+)?(?:suspended|revoked)|disconnection\s+(?:notice|warning|today|within)|power\s+(?:cut|disconnection)|water\s+(?:cut|disconnection)|putol\s+(?:ng\s+)?(?:kuryente|tubig)|sim\s+(?:card\s+)?(?:will\s+be\s+)?(?:deactivated|blocked|suspended|expired)|sim\s+registration\s+(?:expired|failed|suspended)|tax\s+(?:delinquency|warrant|evasion)|nbi\s+(?:hit|warrant|subpoena|case)|arrest\s+warrant|subpoena|(?:easytrip|autosweep|rfid|toll)(?:\s+(?:account|tag|sticker|card|balance))?\s+(?:will\s+be\s+|has\s+been\s+|is\s+)?(?:deactivated|suspended|blocked|expired|disabled|negative|unpaid|overdue)|(?:deactivate|deactivation|suspend|block)\s+(?:of\s+)?(?:your\s+)?(?:easytrip|autosweep|rfid)|rfid\s+deactivation|toll\s+(?:fee|balance|violation|penalty|bill)\s+(?:due|overdue|unpaid|notice|warning)|(?:etravel|e-travel)\s+(?:fee|payment|registration\s+fee|qr\s+fee|charge|processing\s+fee|expired)|(?:pay|bayad|bayaran|settle)\s+(?:for\s+)?(?:your\s+)?(?:etravel|e-travel|dfa\s+passport|passport\s+appointment|national\s+id|philsys)|(?:dfa|passport)\s+(?:appointment|application|renewal|processing|release|delivery)\s+(?:(?:is|was|has\s+been|will\s+be)\s+)?(?:fee|payment|expired|cancelled|canceled|on\s+hold|suspended)|(?:dfa|passport)\b.{0,45}\b(?:processing\s+fee|appointment\s+fee|renewal\s+fee|delivery\s+fee)|passport\s+(?:will\s+be\s+|has\s+been\s+)?(?:cancelled|canceled|suspended|revoked|invalidated))\b""",
        ignoreCaseDotAll
    )
    private val govUtilityPayCueRegex = Regex(
        """\b(?:pay\s+now|settle\s+(?:now|immediately|today)|bayad|bayaran|within\s+\d+\s*(?:hours?|hrs?|mins?)|click|link|verify)\b""",
        ignoreCase
    )

    // Rule 3d: Social media copyright takedown, Apple iCloud & billing phishing (35)
    private val socialCopyrightOrBillingRegex = Regex(
        """\b(?:copyright\s+(?:infringement|violation|strike|claim)|trademark\s+(?:infringement|violation)|community\s+(?:standards|guidelines)\s+violation|page\s+(?:will\s+be\s+|has\s+been\s+)?(?:permanently\s+)?(?:deleted|unpublished|disabled|restricted|removed)|submit\s+(?:an?\s+)?appeal|request\s+review|apple\s+id\s+(?:locked|suspended|disabled)|your\s+lost\s+(?:iphone|ipad|macbook)\s+(?:has\s+been\s+|was\s+)?(?:found|located)|find\s+my\s+iphone\s+alert|(?:netflix|spotify|amazon|paypal|icloud|apple\s+pay|microsoft\s+365)\b.{0,70}\b(?:payment\s+(?:failed|declined)|billing\s+(?:failed|error|issue|update)|membership\s+(?:on\s+hold|suspended)|unauthorized\s+(?:charge|payment|purchase|transaction)))\b""",
        ignoreCaseDotAll
    )

    // Rule 4: Parcel / delivery fee link (30)
    private val parcelCueRegex = Regex(
        """\b(?:parcel|package|delivery|padala|shipment|courier|phlpost|philpost|jnt|jtexpress|lbc|flash\s*express|ninja\s*van|ninjavan|dhl|fedex|ups\b|usps|aramex|customs|sorting\s+hub|warehouse|redelivery|re-delivery|waybill)\b|j\s*&\s*t""",
        ignoreCase
    )
    private val parcelProblemOrActionRegex = Regex(
        """\b(?:incomplete\s+address|invalid\s+address|wrong\s+address|missing\s+address|unable\s+to\s+deliver|cannot\s+be\s+delivered|failed\s+delivery|delivery\s+failed|held\s+at|on\s+hold|detained|customs|redelivery|re-delivery|reschedule|update\s+(?:your\s+)?address|confirm\s+(?:your\s+)?address|verify\s+(?:your\s+)?address|bayad|pay\b|fee\b|charge\b|returned\s+to\s+sender)\b""",
        ignoreCase
    )
    private val parcelFeeDemandRegex = Regex(
        """\b(?:redelivery\s+fee|re-delivery\s+fee|customs\s+fee|clearance\s+fee|handling\s+fee|storage\s+fee|pay\s+(?:p|php|₱)\s*\d|bayaran\s+ang)\b""",
        ignoreCase
    )

    // Rule 5: New number + money ask (35)
    private val newNumberCueRegex = Regex(
        """\b(?:bagong\s+(?:number|num|sim)|bago\s+(?:ko|kong)\s+(?:number|num|sim)|new\s+(?:number|num|sim)|roaming\s+number|ibang\s+number|nasira\s+(?:ang\s+|yung\s+)?(?:phone|cp|cellphone)|nawala\s+(?:ang\s+|yung\s+)?(?:phone|cp|cellphone)|lost\s+my\s+phone|broke(?:n)?\s+(?:my\s+)?phone|phone\s+(?:is\s+)?broken|save\s+(?:mo\s+to|my\s+new)|paki-?save\s+(?:ang\s+)?(?:bagong|new)|(?:anak|ate|kuya|tita|tito|pamangkin|pinsan)\s+mo\s+(?:to|ito))\b""",
        ignoreCase
    )
    private val moneyHelpCueRegex = Regex(
        """\b(?:pahiram|hiram|pautang|utang|padala|papadala|pasend|pa-?send|send\s+(?:money|cash|ka|muna)|paload|pa-?load|gcash|maya|bank\s+transfer|transfer|bayaran\s+ko|ibalik\s+ko|balik\s+ko|need\s+(?:money|cash)|kailangan\s+(?:ng\s+)?pera|kulang\s+(?:pera|pambayad)|pambayad|pambili|pang-?hospital|emergency|ospital|hospital|na-?ospital|naaksidente|accident)\b|(?:p|php|₱)\s*\d[\d,]*|\b\d{1,3},\d{3}\b""",
        ignoreCase
    )

    // Rule 6: Urgency / threat / panic pressure (25)
    private val urgencyThreatRegex = Regex(
        """\b(?:account\s+(?:will\s+be\s+|has\s+been\s+|is\s+)?(?:suspended|blocked|deactivated|frozen|locked|terminated|restricted|closed|disabled|banned|on\s+hold)|(?:will\s+be\s+|has\s+been\s+|permanently\s+)?(?:suspended|deactivated|blocked|frozen|terminated|locked)|ma-?suspend|masususpend|ma-?block|mablock|ma-?deactivate|ma-?freeze|ma-?lock|within\s+\d+\s*(?:hours?|hrs?|mins?|minutes?)|in\s+\d+\s*(?:hours?|hrs?)|loob\s+ng\s+\d+\s*(?:oras|minuto|hours?)|expir(?:e|es|ing)\s+(?:today|tonight|soon|in\s+\d+|within)|mag-?e?expire\s+(?:ngayon|mamaya|bukas)|verify\s+(?:now|immediately|asap|today)|act\s+(?:now|immediately|fast)|(?:i-?)?claim\s+(?:now|immediately|today)|update\s+(?:now|immediately)|pay\s+(?:now|immediately)|urgent\s+(?:notice|action|alert|warning|update)|immediate\s+action|final\s+(?:warning|notice|reminder)|last\s+(?:warning|notice|chance)|huling\s+babala|agarang\s+aksyon|limited\s+slots?|last\s+slots?|ubusan\s+ng\s+slot|ngayon\s+din|agad-?agad|legal\s+action|warrant\s+of\s+arrest|arrest\s+warrant|subpoena|kakasuhan|may\s+kaso|demand\s+letter|court\s+order|file\s+a\s+case|estafa\s+case)\b""",
        ignoreCase
    )
    private val emotionalEmergencyRegex = Regex(
        """\b(?:emergency\s+(?:lang|po|need|agad|pambili|pang-?gamot|pang-?ospital|gamot|para\s+sa)|nasa\s+(?:ospital|hospital)|na-?ospital|naaksidente|hospital\s+emergency)\b""",
        ignoreCase
    )

    // Rule 8: Job / Like-and-Earn Task Scam (30)
    private val explicitTaskScamRegex = Regex(
        """\b(?:like[\s-]+(?:and|&|n)[\s-]+earn|subscribe[\s-]+(?:and|&|n)[\s-]+earn|watch[\s-]+(?:and|&|n)[\s-]+earn|follow[\s-]+(?:and|&|n)[\s-]+earn|pag-?like\s+ng\s+(?:video|videos|post|posts|page|tiktok|youtube)|easy\s+(?:online\s+)?tasks?|simple\s+(?:online\s+)?tasks?|merchant\s+task|vip\s+task|recharge\s+task|commission\s+task|grab\s+order\s+task|app\s+review\s+task)\b""",
        ignoreCase
    )
    private val jobOfferRegex = Regex(
        """\b(?:hiring|part[\s-]?time|wfh|work\s+from\s+home|online\s+job|home[\s-]?based\s+job|sideline|extra\s+income|daily\s+(?:income|salary|pay|wage|payout)|kumita\s+ng|araw-?araw|per\s+day|hr\s+(?:manager|assistant|department|recruiter)|receptionist)\b""",
        ignoreCase
    )
    private val chatRecruitRegex = Regex(
        """\b(?:telegram|whatsapp|viber)\b|t\.me/|wa\.me/""",
        ignoreCase
    )
    private val dailyIncomeRangeRegex = Regex(
        """(?:p|php|₱)\s*[1-9]\d{2,3}(?:,\d{3})?\s*(?:-|–|to)\s*(?:p|php|₱)?\s*\d[\d,]*\s*(?:daily|per\s+day|a\s+day|araw-?araw)?""",
        ignoreCase
    )

    // Rule 8b: Pig butchering (crypto-romance) & sextortion (30)
    private val sextortionRegex = Regex(
        """\b(?:recorded\s+you\s+(?:on|via|through)\s+(?:your\s+)?(?:camera|webcam)|intimate\s+video|private\s+video|leak\s+(?:your\s+)?(?:video|photos?|nudes?)|send\s+to\s+all\s+your\s+contacts|pay\s+in\s+(?:btc|bitcoin|usdt|crypto)\s+or)\b""",
        ignoreCase
    )
    private val pigButcheringRegex = Regex(
        """\b(?:sorry\s+wrong\s+number|wrong\s+number.{0,45}(?:fate|destiny|nice\s+to\s+meet|friends?|whatsapp|telegram)|my\s+(?:uncle|aunt|mentor|professor)\s+(?:teaches|works\s+in|has\s+inside|knows)\s+(?:crypto|usdt|gold|forex|trading|arbitrage)|short[\s-]?term\s+crypto\s+nodes?|usdt\s+arbitrage|liquidity\s+mining\s+profit|recharge\s+(?:usdt|your\s+account)\s+to\s+(?:unlock|withdraw)|pay\s+(?:tax|margin|verification\s+deposit)\s+to\s+withdraw)\b""",
        ignoreCaseDotAll
    )
    private val pigOffPlatformCueRegex = Regex(
        """\b(?:wrong\s+number|assistant\s+gave\s+me\s+the\s+wrong|crypto\s+mentor|trading\s+signals?)\b""",
        ignoreCase
    )

    // Rule 9: Investment doubling / guaranteed profit (35)
    private val investmentDoublingRegex = Regex(
        """\b(?:double\s+(?:your\s+)?(?:money|cash|investment|capital|income|funds)|doble(?:\s+ang)?\s+(?:pera|puhunan|kita|balik|income)|triple\s+(?:your\s+)?money|guaranteed\s+(?:profit|returns?|income|payout|roi|earnings)|siguradong\s+(?:kita|tubo|balik|payout|profit)|sure\s+(?:profit|kita|income|return|payout)|walang\s+talo|risk[\s-]+free\s+(?:profit|returns?|invest(?:ment|ing)?|income|trading)|zero[\s-]+risk\s+(?:profit|returns?|invest(?:ment|ing)?|income|trading)|100%\s+(?:profit|return|guaranteed)|fixed\s+daily\s+(?:profit|return|roi))\b|\b(?:x[2-9]|[2-9]x)\b.{0,45}\b(?:money|pera|puhunan|profit|kita|return|balik|payout|invest|hours?|oras|days?|araw)\b|\b(?:invest|puhunan)\s+(?:p|php|₱)?\s*\d[\d,]*.{0,35}\b(?:balik|get|return|earn|profit|payout|receive|tubo)\s+(?:p|php|₱)?\s*\d[\d,]*|\b(?:50|100|200|300|500)%\s*(?:profit|return|roi|kita|interest)\b.{0,40}\b(?:hours?|hrs?|oras|days?|araw|week|linggo|daily|instant)\b""",
        ignoreCaseDotAll
    )
    private val fastPayoutRegex = Regex(
        """\b(?:fast\s+payout|instant\s+payout|gcash\s+payout\s+agad|daily\s+payout|auto\s+payout)\b""",
        ignoreCase
    )
    private val investmentContextRegex = Regex(
        """\b(?:invest|investment|puhunan|paluwagan|slots?|crypto|bitcoin|btc|usdt|forex|trading|roi|capital|profit|kita|tubo)\b""",
        ignoreCase
    )

    // Rule 11 & Shortlink / Promo Helpers
    private val financialContextRegex = Regex(
        """\b(?:gcash|g-cash|maya|paymaya|coins\.ph|bdo|bpi|metrobank|unionbank|landbank|rcbc|security\s*bank|securitybank|gotyme|seabank|cimb|tonik|aub|bankcom|pnb|chinabank|eastwest|psbank|shopeepay|lazpay|paypal|wise|western\s+union|remitly|binance|coinbase|okx|bybit|metamask|trust\s*wallet|usdt|crypto|bitcoin|btc|bank|bangko|e-?wallet|wallet|account|credit\s+card|debit\s+card|atm\s*card|payment|bayad|bayaran|pay\b|billing|bill\b|loan|utang|balance|balanse|fund|funds|transfer|transaction|refund|cash[\s-]?out|cash[\s-]?in|payroll|tax|sss|pag-?ibig|pagibig|philhealth|lto|mmda|bir|nbi|ntc|dfa|etravel|e-travel|philsys|pagcor|easytrip|autosweep|rfid|toll|meralco|maynilad|manila\s+water|penalty|violation|fine|unpaid|disconnection|rewards?\s*points?|gigapoints|apple\s+pay|netflix)\b""",
        ignoreCase
    )
    private val shortlinkActionRegex = Regex(
        """\b(?:click|verify|claim|i-?claim|login|log\s+in|sign\s+in|pay|bayad|update|register|unlock|confirm|redeem|track|buksan|pindutin|apply|install|download)\b""",
        ignoreCase
    )
    private val promoActionLinkRegex = Regex(
        """\b(?:click|claim|i-?claim|iclaim|register|mag-?register|bonus|free|verify|i-?verify|login|log\s+in|sign\s+in|download|i-?download|cash|withdraw|update|redeem|i-?redeem|spin|apply|buksan|pindutin)\b""",
        ignoreCase
    )
    private val mayaTagalogNoiseRegex = Regex("""\bmaya[\s-]+maya\b""", ignoreCase)
    private val globeWorldNoiseRegex = Regex("""\b(?:around|across|over|the)\s+globe\b""", ignoreCase)
    private val smartSenderPrefixRegex = Regex("""(?:^|\n)\s*smart\s*:""", ignoreCase)

    private data class RawSpan(val start: Int, val end: Int, val raw: String)

    private data class ExtractedUrl(
        val raw: String,
        val host: String,
        val isOfficial: Boolean,
        val isShortener: Boolean,
        val isOffPlatform: Boolean,
        val isIp: Boolean,
        val hasSuspiciousTld: Boolean,
        val isPunycode: Boolean,
        val hasPhishingKeyword: Boolean,
        val hasAtSpoof: Boolean,
        val isAbusedFreeHost: Boolean,
        val isGibberishDomain: Boolean,
        val isGamblingDomain: Boolean,
        val impersonatedBrandKey: String?
    ) {
        val isBrandLookalike: Boolean
            get() = !isOfficial && impersonatedBrandKey != null

        val isFakeDomain: Boolean
            get() = !isOfficial && !isShortener && !isOffPlatform &&
                (isIp || hasSuspiciousTld || isBrandLookalike || isPunycode || hasAtSpoof)

        val isNonOfficialExternal: Boolean
            get() = !isOfficial && !isOffPlatform
    }

    fun evaluate(rawText: String): QuickScanResult {
        if (rawText.isBlank()) return QuickScanResult(0, "low", emptyList())

        val hasZeroWidthEvasion = zeroWidthEvasionRegex.containsMatchIn(rawText)
        val sanitized = if (hasZeroWidthEvasion) {
            rawText.replace(zeroWidthEvasionRegex, "")
        } else {
            rawText
        }
        val trimmed = sanitized.trim()
        if (trimmed.isEmpty()) return QuickScanResult(0, "low", emptyList())

        val urls = extractAndInspect(trimmed)
        val brandInfo = detectPrimaryBrand(trimmed, urls)

        val fakeUrls = urls.filter { it.isFakeDomain }
        val gibberishUrls = urls.filter { it.isGibberishDomain }
        val gamblingUrls = urls.filter { it.isGamblingDomain }
        val shortenerUrls = urls.filter { it.isShortener }
        val offPlatformUrls = urls.filter { it.isOffPlatform }
        val abusedFreeHostUrls = urls.filter { it.isAbusedFreeHost }
        val nonOfficialExternalUrls = urls.filter { it.isNonOfficialExternal }

        val hasFinancialContext = hasFinancialContext(trimmed, brandInfo)
        val hasParcelCue = parcelCueRegex.containsMatchIn(trimmed)
        val hasPrizeWord = strongPrizeRegex.containsMatchIn(trimmed) ||
            prizeWordRegex.containsMatchIn(trimmed)

        val contextualPhishingUrls = urls.filter { u ->
            !u.isFakeDomain &&
                !u.isOfficial &&
                !u.isShortener &&
                !u.isOffPlatform &&
                !u.isAbusedFreeHost &&
                !u.isGamblingDomain &&
                !u.isGibberishDomain &&
                u.hasPhishingKeyword &&
                (brandInfo != null || hasFinancialContext || hasParcelCue || hasPrizeWord)
        }

        val allFakeUrls = fakeUrls + contextualPhishingUrls
        val hasNonOfficialOrShortLink =
            allFakeUrls.isNotEmpty() || shortenerUrls.isNotEmpty() || nonOfficialExternalUrls.isNotEmpty()

        val triggeredIds = hashSetOf<String>()
        val triggered = mutableListOf<Pair<Int, String>>()
        fun addRule(ruleId: String, weight: Int, reason: String) {
            triggeredIds.add(ruleId)
            triggered.add(weight to reason)
        }

        // 1. otp_request (50)
        var otpTriggered = false
        if (otpTerms.containsMatchIn(trimmed)) {
            if (hasNonOfficialOrShortLink) {
                otpTriggered = true
            } else {
                val withoutProtective = trimmed.replace(otpLegitGuard, " ")
                if (otpAskCues.containsMatchIn(withoutProtective)) {
                    otpTriggered = true
                }
            }
            if (otpTriggered) {
                addRule("otp_request", 50, "Asks for OTP, PIN, or password")
            }
        }

        // 1a. crypto_wallet_seed (50)
        var cryptoSeedTriggered = false
        val withoutProtectiveForCrypto = trimmed.replace(otpLegitGuard, " ")
        val hasSeedTrap = seedPhraseRegex.containsMatchIn(withoutProtectiveForCrypto) &&
            (hasNonOfficialOrShortLink ||
                otpAskCues.containsMatchIn(withoutProtectiveForCrypto) ||
                seedContextRegex.containsMatchIn(withoutProtectiveForCrypto))
        val hasWalletDrainer = walletDrainerRegex.containsMatchIn(trimmed) &&
            (hasNonOfficialOrShortLink || cryptoCueRegex.containsMatchIn(trimmed))
        if (hasSeedTrap || hasWalletDrainer) {
            cryptoSeedTriggered = true
            addRule("crypto_wallet_seed", 50, "Crypto seed phrase or wallet drainer trap")
        }

        // 1b. malicious_apk_link (45)
        var apkTriggered = false
        val hasDirectApkUrl = urls.any { !it.isOfficial && directApkUrlRegex.containsMatchIn(it.raw) }
        val hasApkFile = apkFileRegex.containsMatchIn(trimmed) &&
            (urls.any { !it.isOfficial } || apkInstallCueRegex.containsMatchIn(trimmed))
        val hasSideloadLure = sideloadLureRegex.containsMatchIn(trimmed) &&
            (apkInstallCueRegex.containsMatchIn(trimmed) || urls.any { !it.isOfficial })
        if (hasDirectApkUrl || hasApkFile || hasSideloadLure) {
            apkTriggered = true
            addRule("malicious_apk_link", 45, "Suspicious .apk installer or sideload trap")
        }

        // 1c. remote_access_scam (50)
        var remoteAccessTriggered = false
        if (remoteAppRegex.containsMatchIn(trimmed) && remoteScamActionRegex.containsMatchIn(trimmed)) {
            remoteAccessTriggered = true
            addRule("remote_access_scam", 50, "Remote access or screen-share scam")
        }

        // 2. fake_domain (40)
        if (allFakeUrls.isNotEmpty()) {
            addRule("fake_domain", 40, "Fake or lookalike website link")
        }

        // 2b. url_obfuscation_threat (40)
        val hasPhishingContext = brandInfo != null ||
            hasFinancialContext ||
            otpTriggered ||
            cryptoSeedTriggered ||
            hasParcelCue ||
            hasPrizeWord
        val hasAtSpoof = urls.any { it.hasAtSpoof }
        val hasAbusedHostPhish = abusedFreeHostUrls.isNotEmpty() && hasPhishingContext
        val hasDangerousExecutable = dangerousPayloadExtRegex.containsMatchIn(trimmed) &&
            (urls.any { !it.isOfficial } || apkInstallCueRegex.containsMatchIn(trimmed) || hasPhishingContext)
        val hasZeroWidthPhish = hasZeroWidthEvasion && hasPhishingContext
        var obfuscationTriggered = false
        if (hasAtSpoof || hasAbusedHostPhish || hasDangerousExecutable || hasZeroWidthPhish) {
            obfuscationTriggered = true
            addRule("url_obfuscation_threat", 40, "Hidden URL trick or abused phishing host")
        }

        // 2c. online_gambling_spam (40 full / 25 soft)
        val hasGamblingLink = hasNonOfficialOrShortLink || offPlatformUrls.isNotEmpty()
        var gamblingTriggered = false
        if (gamblingUrls.isNotEmpty()) {
            gamblingTriggered = true
            addRule("online_gambling_spam", 40, "Illegal online gambling / scatter scam link")
        } else {
            val hasStrongCue = gamblingStrongBrandOrCueRegex.containsMatchIn(trimmed)
            val hasPromo = gamblingPromoHookRegex.containsMatchIn(trimmed)
            if (hasGamblingLink && (hasStrongCue || (gamblingGeneralCueRegex.containsMatchIn(trimmed) && hasPromo))) {
                gamblingTriggered = true
                addRule("online_gambling_spam", 40, "Illegal online gambling / scatter scam link")
            } else if (hasStrongCue && hasPromo) {
                gamblingTriggered = true
                addRule("online_gambling_spam", 25, "Unsolicited online gambling / scatter spam")
            }
        }

        // 2d. dga_gibberish_domain (35)
        val gibberishTriggered = gibberishUrls.isNotEmpty()
        if (gibberishTriggered) {
            addRule("dga_gibberish_domain", 35, "Random gibberish or burner scam domain")
        }

        // 2e. ola_loan_harassment (35)
        var olaLoanTriggered = false
        val hasOlaLink = hasNonOfficialOrShortLink || offPlatformUrls.isNotEmpty() || apkTriggered
        if (olaHarassmentShamingRegex.containsMatchIn(trimmed) ||
            (unsolicitedLoanOfferRegex.containsMatchIn(trimmed) &&
                (hasOlaLink || loanActionCueRegex.containsMatchIn(trimmed)))
        ) {
            olaLoanTriggered = true
            addRule("ola_loan_harassment", 35, "Predatory loan link or OLA debt-shaming threat")
        }

        // 2f. wrong_send_money_mule (35)
        var wrongSendMuleTriggered = false
        if (moneyMuleOfferRegex.containsMatchIn(trimmed) ||
            (wrongSendCueRegex.containsMatchIn(trimmed) && wrongSendRefundCueRegex.containsMatchIn(trimmed))
        ) {
            wrongSendMuleTriggered = true
            addRule("wrong_send_money_mule", 35, "Wrong-send refund trap or money-mule account offer")
        }

        // 3. prize_bait (30)
        var prizeTriggered = false
        if (strongPrizeRegex.containsMatchIn(trimmed) ||
            (prizeWordRegex.containsMatchIn(trimmed) &&
                (hasNonOfficialOrShortLink || prizeBaitActionRegex.containsMatchIn(trimmed)))
        ) {
            prizeTriggered = true
            addRule("prize_bait", 30, "Prize or ayuda bait")
        }

        // 3b. bank_points_rewards_phish (35)
        var rewardsPhishTriggered = false
        if (hasNonOfficialOrShortLink &&
            pointsRewardCueRegex.containsMatchIn(trimmed) &&
            pointsRedeemExpiryRegex.containsMatchIn(trimmed)
        ) {
            rewardsPhishTriggered = true
            addRule("bank_points_rewards_phish", 35, "Fake expiring bank or telco points link")
        }

        // 3c. gov_utility_impersonation (35)
        var govUtilityTriggered = false
        if (govUtilityThreatRegex.containsMatchIn(trimmed)) {
            val isGovUtilityTelco = brandInfo != null &&
                (brandInfo.category == "government" ||
                    brandInfo.category == "utility" ||
                    brandInfo.category == "telco")
            if (hasNonOfficialOrShortLink ||
                (isGovUtilityTelco && govUtilityPayCueRegex.containsMatchIn(trimmed))
            ) {
                govUtilityTriggered = true
                addRule("gov_utility_impersonation", 35, "Fake government, toll RFID, or utility notice")
            }
        }

        // 3d. social_account_takedown (35)
        var socialTakedownTriggered = false
        if (socialCopyrightOrBillingRegex.containsMatchIn(trimmed)) {
            val isIntlPlatform = brandInfo != null &&
                (brandInfo.category == "social" ||
                    brandInfo.category == "tech" ||
                    brandInfo.category == "subscription" ||
                    brandInfo.key == "paypal" ||
                    brandInfo.key == "amazon")
            if (hasNonOfficialOrShortLink || isIntlPlatform) {
                socialTakedownTriggered = true
                addRule("social_account_takedown", 35, "Fake account deletion, iCloud, or billing alert")
            }
        }

        // 4. parcel_fee_link (30)
        var parcelTriggered = false
        if (hasParcelCue &&
            (parcelFeeDemandRegex.containsMatchIn(trimmed) ||
                (hasNonOfficialOrShortLink && parcelProblemOrActionRegex.containsMatchIn(trimmed)))
        ) {
            parcelTriggered = true
            addRule("parcel_fee_link", 30, "Parcel redelivery fee / link")
        }

        // 5. new_number_money (35)
        var newNumberTriggered = false
        if (newNumberCueRegex.containsMatchIn(trimmed) && moneyHelpCueRegex.containsMatchIn(trimmed)) {
            newNumberTriggered = true
            addRule("new_number_money", 35, "\"New number\" money request")
        }

        // 6. urgency_threat (25)
        var urgencyTriggered = false
        val hasMoneyOrFamilyContext = newNumberTriggered || wrongSendMuleTriggered || hasFinancialContext
        if (urgencyThreatRegex.containsMatchIn(trimmed) ||
            (hasMoneyOrFamilyContext && emotionalEmergencyRegex.containsMatchIn(trimmed))
        ) {
            urgencyTriggered = true
            addRule("urgency_threat", 25, "Urgency or account suspension threat")
        }

        // 8. job_task_scam (30)
        var jobTriggered = false
        if (explicitTaskScamRegex.containsMatchIn(trimmed) ||
            (jobOfferRegex.containsMatchIn(trimmed) &&
                (offPlatformUrls.isNotEmpty() ||
                    chatRecruitRegex.containsMatchIn(trimmed) ||
                    dailyIncomeRangeRegex.containsMatchIn(trimmed)))
        ) {
            jobTriggered = true
            addRule("job_task_scam", 30, "Task / Telegram job scam")
        }

        // 8b. pig_butchering_romance (30)
        var pigButcheringTriggered = false
        if (sextortionRegex.containsMatchIn(trimmed) ||
            pigButcheringRegex.containsMatchIn(trimmed) ||
            (offPlatformUrls.isNotEmpty() && pigOffPlatformCueRegex.containsMatchIn(trimmed))
        ) {
            pigButcheringTriggered = true
            addRule("pig_butchering_romance", 30, "Crypto-romance or sextortion trap")
        }

        // 9. investment_doubling (35)
        var investTriggered = false
        if (investmentDoublingRegex.containsMatchIn(trimmed) ||
            (fastPayoutRegex.containsMatchIn(trimmed) && investmentContextRegex.containsMatchIn(trimmed))
        ) {
            investTriggered = true
            addRule("investment_doubling", 35, "Guaranteed profit / money doubling")
        }

        // 7. shortened_link (25, or soft_weight 15 when zero scam context)
        val hasScamContextForShortlink = hasFinancialContext ||
            brandInfo != null ||
            otpTriggered ||
            cryptoSeedTriggered ||
            apkTriggered ||
            remoteAccessTriggered ||
            obfuscationTriggered ||
            gamblingTriggered ||
            gibberishTriggered ||
            olaLoanTriggered ||
            wrongSendMuleTriggered ||
            rewardsPhishTriggered ||
            govUtilityTriggered ||
            socialTakedownTriggered ||
            prizeTriggered ||
            parcelTriggered ||
            urgencyTriggered ||
            jobTriggered ||
            pigButcheringTriggered ||
            investTriggered ||
            shortlinkActionRegex.containsMatchIn(trimmed)

        if (shortenerUrls.isNotEmpty()) {
            addRule("shortened_link", if (hasScamContextForShortlink) 25 else 15, "Hidden shortened link")
        } else if (offPlatformUrls.isNotEmpty() &&
            (jobTriggered ||
                pigButcheringTriggered ||
                investTriggered ||
                gamblingTriggered ||
                olaLoanTriggered ||
                wrongSendMuleTriggered ||
                prizeTriggered ||
                otpTriggered ||
                cryptoSeedTriggered ||
                (hasFinancialContext && urgencyTriggered))
        ) {
            addRule("shortened_link", 25, "Off-platform Telegram/WhatsApp redirect link")
        }

        // 10b. unverified_promo_link (20) — only when no stronger link rule fired
        val hasStrongerLinkFlag =
            "fake_domain" in triggeredIds ||
                "dga_gibberish_domain" in triggeredIds ||
                "online_gambling_spam" in triggeredIds ||
                "shortened_link" in triggeredIds ||
                "malicious_apk_link" in triggeredIds ||
                "url_obfuscation_threat" in triggeredIds
        if (nonOfficialExternalUrls.isNotEmpty() &&
            !hasStrongerLinkFlag &&
            promoActionLinkRegex.containsMatchIn(trimmed)
        ) {
            addRule("unverified_promo_link", 20, "Unverified external promo or action link")
        }

        // 11. financial_link_context (15)
        if (nonOfficialExternalUrls.isNotEmpty() && hasFinancialContext) {
            addRule("financial_link_context", 15, "Unofficial link in financial message")
        }

        val rawScore = triggered.sumOf { it.first }
        val level = when {
            rawScore >= 50 -> "high"
            rawScore >= 20 -> "medium"
            else -> "low"
        }
        val topReasons = triggered
            .sortedByDescending { it.first }
            .map { it.second }
            .distinct()
            .take(3)

        return QuickScanResult(
            score = rawScore.coerceIn(0, 100),
            level = level,
            topReasons = topReasons
        )
    }

    private fun detectPrimaryBrand(
        text: String,
        urls: List<ExtractedUrl>
    ): BrandDomainEntry? {
        for (url in urls) {
            val key = url.impersonatedBrandKey
            if (key != null && brandDomainsByKey.containsKey(key)) {
                return brandDomainsByKey[key]
            }
        }
        if (text.isEmpty()) return null

        val cleaned = text
            .replace(mayaTagalogNoiseRegex, " ")
            .replace(globeWorldNoiseRegex, " ")

        var earliestBrand: BrandDomainEntry? = null
        var earliestIndex = Int.MAX_VALUE

        for ((brand, regexes) in brandAliasRegexes) {
            for (regex in regexes) {
                val match = regex.find(cleaned)
                if (match != null && match.range.first < earliestIndex) {
                    earliestIndex = match.range.first
                    earliestBrand = brand
                }
            }
        }

        val smartSenderMatch = smartSenderPrefixRegex.find(text)
        if (smartSenderMatch != null && smartSenderMatch.range.first < earliestIndex) {
            brandDomainsByKey["smart"]?.let { earliestBrand = it }
        }

        return earliestBrand
    }

    private fun hasFinancialContext(text: String, brand: BrandDomainEntry?): Boolean {
        if (brand != null && (brand.isFinancial || brand.category == "government")) {
            return true
        }
        val cleaned = text.replace(mayaTagalogNoiseRegex, " ")
        return financialContextRegex.containsMatchIn(cleaned)
    }

    private fun extractAndInspect(text: String): List<ExtractedUrl> {
        if (text.isBlank()) return emptyList()

        val matches = mutableListOf<RawSpan>()

        fun addIfNotOverlapping(start: Int, end: Int, raw: String) {
            for (existing in matches) {
                if (start < existing.end && end > existing.start) return
            }
            matches.add(RawSpan(start, end, raw))
        }

        // 1. Full URLs with scheme or www.
        for (m in schemeOrWwwRegex.findAll(text)) {
            val cleaned = stripTrailingPunctuation(m.value)
            if (cleaned.isEmpty()) continue
            if (isPrecededByEmailAt(text, m.range.first)) continue
            addIfNotOverlapping(m.range.first, m.range.first + cleaned.length, cleaned)
        }

        // 2. Bare IPv4 URLs with /path or :port
        for (m in bareIpRegex.findAll(text)) {
            val cleaned = stripTrailingPunctuation(m.value)
            if (cleaned.isEmpty()) continue
            if (isPrecededByEmailAt(text, m.range.first)) continue
            val hasPathOrPort = cleaned.contains('/') || cleaned.contains(':')
            val host = extractHost(cleaned)
            if (host != null && isValidIpv4(host) && hasPathOrPort) {
                addIfNotOverlapping(m.range.first, m.range.first + cleaned.length, cleaned)
            }
        }

        // 3. Bare domains
        for (m in bareDomainRegex.findAll(text)) {
            val cleaned = stripTrailingPunctuation(m.value)
            if (cleaned.isEmpty()) continue
            if (isPrecededByEmailAt(text, m.range.first)) continue

            val tldRaw = m.groupValues[1]
            val tldLower = tldRaw.lowercase(Locale.ROOT)
            val isAllowedTld = commonBareTlds.contains(tldLower) || suspiciousTlds.contains(tldLower)
            if (!isAllowedTld) continue

            val host = extractHost(cleaned)
            if (host.isNullOrEmpty()) continue

            if (looksLikeMissingSpaceAfterPeriod(cleaned, tldRaw)) continue

            if (ambiguousShortTlds.contains(tldLower) &&
                !matchesHostSet(host, shorteners) &&
                !matchesHostSet(host, offPlatformRedirectHosts) &&
                !matchesHostSet(host, abusedFreeHosts) &&
                !matchesHostSet(host, officialDomains)
            ) {
                val hasPath = cleaned.contains('/')
                val hasHyphen = host.contains('-')
                val labelCount = host.split('.').size
                if (!hasPath && !hasHyphen && labelCount < 3) continue
            }

            addIfNotOverlapping(m.range.first, m.range.first + cleaned.length, cleaned)
        }

        matches.sortBy { it.start }

        val seen = hashSetOf<String>()
        val results = mutableListOf<ExtractedUrl>()
        for (span in matches) {
            if (!seen.add(span.raw.lowercase(Locale.ROOT))) continue
            inspectRawUrl(span.raw)?.let { results.add(it) }
        }
        return results
    }

    private fun inspectRawUrl(raw: String): ExtractedUrl? {
        val host = extractHost(raw)
        if (host.isNullOrEmpty()) return null

        val hasAtSpoof = hasAtSymbolAuthoritySpoof(raw)
        val isIp = isValidIpv4(host)
        val isOfficial = !isIp && !hasAtSpoof && matchesHostSet(host, officialDomains)
        val isShortener = !isIp && matchesHostSet(host, shorteners)
        val isOffPlatform = !isIp && matchesHostSet(host, offPlatformRedirectHosts)
        val isAbusedFreeHost = !isIp && !isOfficial && matchesHostSet(host, abusedFreeHosts)
        val hasSuspiciousTld = !isIp && !isOfficial && suspiciousTlds.any { host.endsWith(".$it") }
        val isPunycode = host.split('.').any { it.startsWith("xn--") }

        val impersonatedBrandKey =
            if (!isIp && !isOfficial && !isShortener && !isOffPlatform) {
                detectImpersonatedBrand(host)
                    ?: if (hasAtSpoof) detectImpersonatedBrand(extractUserInfoPart(raw)) else null
            } else {
                null
            }

        val hasPhishingKeyword =
            !isIp && !isOfficial && !isShortener && !isOffPlatform && hasPhishingHostKeyword(host)

        val isGibberishDomain =
            !isIp && !isOfficial && !isShortener && !isOffPlatform && looksLikeGibberishHost(host)

        val isGamblingDomain =
            !isIp && !isOfficial && !isShortener && !isOffPlatform && looksLikeGamblingHost(host)

        return ExtractedUrl(
            raw = raw,
            host = host,
            isOfficial = isOfficial,
            isShortener = isShortener,
            isOffPlatform = isOffPlatform,
            isIp = isIp,
            hasSuspiciousTld = hasSuspiciousTld,
            isPunycode = isPunycode,
            hasPhishingKeyword = hasPhishingKeyword,
            hasAtSpoof = hasAtSpoof,
            isAbusedFreeHost = isAbusedFreeHost,
            isGibberishDomain = isGibberishDomain,
            isGamblingDomain = isGamblingDomain,
            impersonatedBrandKey = impersonatedBrandKey
        )
    }

    private fun hasAtSymbolAuthoritySpoof(raw: String): Boolean {
        val withoutScheme = raw.trim().replaceFirst(schemePrefixRegex, "")
        val authority = withoutScheme.split(authoritySplitRegex, limit = 2).first()
        return authority.contains('@')
    }

    private fun extractUserInfoPart(raw: String): String {
        val withoutScheme = raw.trim().replaceFirst(schemePrefixRegex, "")
        val authority = withoutScheme.split(authoritySplitRegex, limit = 2).first()
        if (!authority.contains('@')) return ""
        return authority.substringBefore('@').lowercase(Locale.ROOT)
    }

    private fun isPrecededByEmailAt(text: String, start: Int): Boolean {
        return start > 0 && text[start - 1] == '@'
    }

    private fun stripTrailingPunctuation(input: String): String {
        return input.replace(trailingPunctuationRegex, "")
    }

    private fun looksLikeMissingSpaceAfterPeriod(raw: String, tldRaw: String): Boolean {
        if (raw.contains('/')) return false
        val hostPart = raw.substringBefore(':')
        val lastDot = hostPart.lastIndexOf('.')
        if (lastDot <= 0) return false
        val beforeDot = hostPart.substring(0, lastDot)
        val isBeforeAllLower = beforeDot == beforeDot.lowercase(Locale.ROOT)
        val isTldTitleCase = tldRaw.length >= 2 &&
            tldRaw[0].toString() == tldRaw[0].toString().uppercase(Locale.ROOT) &&
            tldRaw[0].toString() != tldRaw[0].toString().lowercase(Locale.ROOT) &&
            tldRaw.substring(1) == tldRaw.substring(1).lowercase(Locale.ROOT)
        return isBeforeAllLower && isTldTitleCase
    }

    private fun extractHost(raw: String): String? {
        var candidate = raw.trim()
        if (candidate.isEmpty()) return null
        if (!schemePrefixRegex.containsMatchIn(candidate)) {
            candidate = "https://$candidate"
        }
        try {
            val uri = URI(candidate)
            val parsedHost = uri.host
            if (!parsedHost.isNullOrEmpty()) {
                return parsedHost.lowercase(Locale.ROOT).trimEnd('.')
            }
        } catch (_: Exception) {
            // Fallback below
        }

        val withoutScheme = raw.trim().replaceFirst(schemePrefixRegex, "")
        val authority = withoutScheme.split(authoritySplitRegex, limit = 2).first()
        val hostPort = if (authority.contains('@')) authority.substringAfterLast('@') else authority
        val host = hostPort.substringBefore(':').lowercase(Locale.ROOT).trimEnd('.')
        return host.ifEmpty { null }
    }

    private fun isValidIpv4(host: String): Boolean {
        val m = ipv4HostRegex.matchEntire(host) ?: return false
        for (i in 1..4) {
            val octet = m.groupValues[i].toIntOrNull() ?: return false
            if (octet !in 0..255) return false
        }
        return true
    }

    private fun matchesHostSet(host: String, domainSet: Set<String>): Boolean {
        if (domainSet.contains(host)) return true
        for (domain in domainSet) {
            if (host.endsWith(".$domain")) return true
        }
        return false
    }

    private fun nonTldLabels(host: String): List<String> {
        val labels = host.split('.').filter { it.isNotEmpty() }.toMutableList()
        if (labels.size <= 1) return labels
        if (labels.first() == "www" && labels.size > 2) {
            labels.removeAt(0)
        }
        if (labels.size >= 3 &&
            labels.last() == "ph" &&
            labels[labels.size - 2] in setOf("com", "gov", "org", "net", "edu")
        ) {
            return labels.subList(0, labels.size - 2)
        }
        return labels.subList(0, labels.size - 1)
    }

    private fun looksLikeGibberishHost(host: String): Boolean {
        val normalizedHost = host.trim().lowercase(Locale.ROOT)
        if (normalizedHost.isEmpty()) return false
        for (label in nonTldLabels(normalizedHost)) {
            if (label in gibberishSkipLabels) continue
            if (label.startsWith("xn--")) continue
            if (looksLikeGibberishLabel(label)) return true
        }
        return false
    }

    private fun looksLikeGibberishLabel(label: String): Boolean {
        val clean = label.replace("-", "")
        if (clean.length < 6) return false

        var transitions = 0
        var prevType = 0 // 1 = letter, 2 = digit
        var digitCount = 0
        var vowelCount = 0
        var alphaLength = 0

        for (ch in clean) {
            val code = ch.code
            val isLetter = code in 97..122
            val isDigit = code in 48..57
            if (isLetter) {
                alphaLength++
                if (isVowelCode(code)) vowelCount++
                if (prevType == 2) transitions++
                prevType = 1
            } else if (isDigit) {
                digitCount++
                if (prevType == 1) transitions++
                prevType = 2
            } else {
                prevType = 0
            }
        }

        // Check 1: Alternating letter<->digit gibberish
        if (clean.length >= 6 && transitions >= 3) return true

        // Check 2: Zero-vowel consonant dump
        if (alphaLength >= 6 && vowelCount == 0) return true

        var maxConsonants = 0
        var currentConsonants = 0
        for (ch in label) {
            val code = ch.code
            val isLetter = code in 97..122
            if (isLetter && !isVowelCode(code)) {
                currentConsonants++
                if (currentConsonants > maxConsonants) maxConsonants = currentConsonants
            } else {
                currentConsonants = 0
            }
        }

        val entropy = shannonEntropy(clean)
        val vowelRatio = if (alphaLength == 0) 0.0 else vowelCount.toDouble() / alphaLength.toDouble()

        // Check 3: Extreme consonant cluster + entropy
        if ((maxConsonants >= 5 && entropy >= 3.2) ||
            (maxConsonants >= 6 && entropy >= 2.95 && vowelRatio < 0.20)
        ) {
            return true
        }

        // Check 4: High entropy + low vowel ratio + mixed digits
        if (clean.length >= 8 &&
            digitCount >= 1 &&
            alphaLength >= 3 &&
            entropy >= 3.65 &&
            vowelRatio < 0.22
        ) {
            return true
        }

        // Check 5: Random hex / burner token label
        if (clean.length >= 10 &&
            digitCount >= 1 &&
            alphaLength > 0 &&
            transitions >= 2 &&
            hexOnlyRegex.matches(clean)
        ) {
            return true
        }

        return false
    }

    private fun isVowelCode(code: Int): Boolean {
        return code == 97 || code == 101 || code == 105 || code == 111 || code == 117 || code == 121
    }

    private fun shannonEntropy(input: String): Double {
        if (input.isEmpty()) return 0.0
        val counts = HashMap<Int, Int>()
        for (ch in input) {
            val code = ch.code
            counts[code] = (counts[code] ?: 0) + 1
        }
        val len = input.length.toDouble()
        val ln2 = ln(2.0)
        var entropy = 0.0
        for (count in counts.values) {
            val p = count / len
            entropy -= p * (ln(p) / ln2)
        }
        return entropy
    }

    private fun looksLikeGamblingHost(host: String): Boolean {
        val normalizedHost = host.trim().lowercase(Locale.ROOT)
        if (normalizedHost.isEmpty()) return false
        for (label in nonTldLabels(normalizedHost)) {
            val compact = label.replace("-", "")
            val parts = label.split('-').filter { it.isNotEmpty() }

            for (token in gamblingHostTokens) {
                if (compact.contains(token)) return true
            }
            for (part in parts) {
                if (part in gamblingBoundaryHostTokens) return true
                if (part.endsWith("slots") && part != "timeslots") return true
            }

            val candidates = linkedSetOf(label).apply { addAll(parts) }
            for (candidate in candidates) {
                val prefixMatch = gamblingPrefixDigitsRegex.find(candidate)
                if (prefixMatch != null) {
                    val full = prefixMatch.value.lowercase(Locale.ROOT)
                    val digits = prefixMatch.groupValues[1]
                    val isWindowsVersion = full == "win10" || full == "win11"
                    val isCalendarYear = digits.length == 4 &&
                        (digits.startsWith("202") || digits.startsWith("203"))
                    if (!isWindowsVersion && !isCalendarYear) return true
                }
                if (gamblingDigitsSuffixRegex.containsMatchIn(candidate) ||
                    gamblingGluedDigitsSuffixRegex.containsMatchIn(candidate)
                ) {
                    return true
                }
            }
        }
        return false
    }

    private fun hasPhishingHostKeyword(host: String): Boolean {
        return nonTldLabels(host).any { label ->
            label.split('-').any { part -> phishingHostKeywords.contains(part) }
        }
    }

    private fun detectImpersonatedBrand(host: String): String? {
        if (host.isEmpty()) return null

        // 1. Subdomain / embedded official domain spoof (brand_domains only, matching Dart)
        for (brand in brandDomains) {
            for (official in brand.officialDomains) {
                if (host != official &&
                    !host.endsWith(".$official") &&
                    (host.contains("$official.") || host.contains("$official-"))
                ) {
                    return brand.key
                }
            }
        }

        // 2. Normalized / de-obfuscated brand token checks across non-TLD labels
        val labels = nonTldLabels(host)
        val rawSubparts = linkedSetOf<String>()
        for (label in labels) {
            rawSubparts.add(label)
            rawSubparts.addAll(label.split('-').filter { it.isNotEmpty() })
        }

        val joinedNoHyphens = labels.joinToString("").replace("-", "")
        val variants = linkedSetOf(
            joinedNoHyphens,
            normalizeConfusables(joinedNoHyphens, oneAsI = false),
            normalizeConfusables(joinedNoHyphens, oneAsI = true)
        )

        val normalizedSubparts = linkedSetOf<String>()
        for (part in rawSubparts) {
            normalizedSubparts.add(part)
            normalizedSubparts.add(normalizeConfusables(part, oneAsI = false))
            normalizedSubparts.add(normalizeConfusables(part, oneAsI = true))
            val noDash = part.replace("-", "")
            normalizedSubparts.add(noDash)
            normalizedSubparts.add(normalizeConfusables(noDash, oneAsI = false))
            normalizedSubparts.add(normalizeConfusables(noDash, oneAsI = true))
        }

        for (brand in brandDomains) {
            for (token in brand.domainTokens) {
                if (token.isEmpty()) continue
                if (shortBrandTokens.contains(token) || token == "globe" || token == "smart") {
                    if (normalizedSubparts.contains(token) ||
                        matchesCompoundShortToken(normalizedSubparts, token)
                    ) {
                        return brand.key
                    }
                } else {
                    for (variant in variants) {
                        if (variant.contains(token)) return brand.key
                    }
                }
            }
        }
        return null
    }

    private fun matchesCompoundShortToken(parts: Set<String>, token: String): Boolean {
        for (part in parts) {
            if (part.length <= token.length) continue
            if (part.startsWith(token)) {
                val rest = part.substring(token.length)
                if (compoundBrandAffixes.contains(rest) ||
                    compoundBrandAffixes.any { it.length >= 4 && rest.startsWith(it) }
                ) {
                    return true
                }
            }
            if (part.endsWith(token)) {
                val prefix = part.substring(0, part.length - token.length)
                if (compoundBrandAffixes.contains(prefix) ||
                    compoundBrandAffixes.any { it.length >= 4 && prefix.endsWith(it) }
                ) {
                    return true
                }
            }
        }
        return false
    }

    private fun normalizeConfusables(input: String, oneAsI: Boolean): String {
        val sb = StringBuilder(input.length)
        for (ch in input) {
            when (ch) {
                '0', '\u043E' -> sb.append('o')
                '1' -> sb.append(if (oneAsI) 'i' else 'l')
                '3', '\u0435' -> sb.append('e')
                '4', '@', '\u0430' -> sb.append('a')
                '5', '$' -> sb.append('s')
                '7' -> sb.append('t')
                '8' -> sb.append('b')
                '\u0440' -> sb.append('p')
                '\u0441' -> sb.append('c')
                '\u0445' -> sb.append('x')
                '\u0456' -> sb.append('i')
                else -> sb.append(ch)
            }
        }
        return sb.toString()
    }
}
