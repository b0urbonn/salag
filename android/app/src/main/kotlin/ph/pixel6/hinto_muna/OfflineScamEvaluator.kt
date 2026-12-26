package ph.pixel6.hinto_muna

import java.util.Locale
import kotlin.math.ln

data class QuickScanResult(
    val score: Int,
    val level: String, // "high", "medium", "low"
    val topReasons: List<String>
)

/**
 * Lightweight 100% offline Kotlin mirror of Guardia's PH & global scam rules
 * (`assets/rules/scam_rules_ph.json` v2.1.0) so incoming SMS notifications are
 * evaluated instantly (<2ms) even when the Flutter UI is closed.
 */
object OfflineScamEvaluator {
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

    // Distinctive brand tokens (safe for substring checks on de-obfuscated hostnames)
    private val distinctiveBrandKeywords = listOf(
        "gcash", "gc4sh", "paymaya", "coinsph", "bdounibank", "bdopay",
        "bpiexpress", "bpionline", "metrobank", "unionbank", "unionbankph",
        "landbank", "iaccess", "rcbcpulz", "securitybank", "chinabank",
        "eastwest", "eastwestbanker", "psbank", "gotyme", "seabank",
        "cimbbank", "tonik", "tonikbank", "hellomoney", "bankcom",
        "lbcexpress", "jtexpress", "jntexpress", "phlpost", "philpost",
        "flashexpress", "ninjavan", "dhlexpress", "fedex", "shopee",
        "shopeepay", "lazada", "lazpay", "amazon", "pagibig", "pagibigfund",
        "philhealth", "meralco", "maynilad", "manilawater", "globeone",
        "globetelecom", "gigalife", "gigapoints", "pldthome", "convergeict",
        "easytrip", "autosweep", "autosweeprfid", "etravel", "philsys", "pagcor",
        "paypal", "transferwise", "westernunion", "remitly", "binance",
        "coinbase", "bybit", "metamask", "trustwallet", "appleid", "icloud",
        "findmy", "applepay", "googleaccount", "gmailsecurity", "microsoft",
        "office365", "onedrive", "facebook", "instagram", "tiktok",
        "netflix", "spotify"
    )

    // Short or common-word brand tokens checked at label/hyphen boundaries or with affixes
    private val shortBrandTokens = setOf(
        "maya", "bdo", "bpi", "lbc", "jnt", "sss", "lto", "ltms", "bir",
        "pnb", "rcbc", "dswd", "pcso", "pldt", "dito", "cimb", "aub", "nbi",
        "ntc", "dfa", "mmda", "egov", "pnp", "npc",
        "dhl", "ups", "usps", "okx", "wise", "meta", "temu", "amzn",
        "globe", "smart"
    )

    private val compoundBrandAffixes = setOf(
        "ph", "my", "go", "pay", "app", "web", "net", "hub", "online",
        "verify", "login", "secure", "support", "help", "care", "track",
        "express", "portal", "promo", "claim", "reward", "rewards", "bank",
        "banking", "wallet", "account", "update", "unlock", "service",
        "alert", "notice", "official", "cash", "gov", "info", "ayuda",
        "parcel", "points", "redeem", "appeal", "copyright", "customs",
        "billing", "airdrop", "recovery", "security", "rfid", "toll", "passport"
    )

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
        "rfid", "toll", "etravel", "passport"
    )

    // DGA / gibberish domain detector helpers
    private val gibberishSkipLabels = setOf(
        "www", "m", "app", "api", "cdn", "mail", "web", "pay", "gov", "ph", "com"
    )
    private val vowelsWithY = setOf('a', 'e', 'i', 'o', 'u', 'y')
    private val hexLabelRegex = Regex("""^[0-9a-f]{10,}$""")

    // Online gambling / scatter / JILI burner domain tokens
    private val gamblingHostTokens = listOf(
        "jili", "scatter", "phwin", "philwin", "bet88", "win777", "lucky777",
        "slot777", "sabong", "casino", "pogo", "superace", "vip777",
        "bingo777", "jiliko", "colorgame", "okbet", "spin777", "747live",
        "phdream", "phbet", "pinasbet", "panaloko", "pesobet", "swerte88"
    )
    private val gamblingHostPatternRegex = Regex("""(?:ph|win|bet|jili|slot|vip|lucky)\d{2,4}""")

    private val zeroWidthEvasionRegex = Regex("[\u200B-\u200F\u2060\uFEFF\u00AD]")

    private val urlRegex = Regex(
        """(?i)(https?://[^\s<>"]+|\b(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+(?:com\.ph|gov\.ph|org\.ph|net\.ph|ph|com|net|org|gov|edu|io|app|dev|xyz|top|click|buzz|loan|icu|vip|shop|online|site|live|cc|tk|ml|ga|cf|gq|cfd|sbs|work|info|rest|monster|pw|xin|mom|quest|bond|cyou|cam|bar|autos|lat|makeup|pro|store|ru|cn|me|ly|co|at|gd|gy|id|gg|ee|de|us|sh|do|gl|fr|to|dog|group|link|page|ink|gle|in|sg|uk|ai|tv|ws|biz|cloud|be|win|bet|fun|club|life|today|world|space|tech|vc|su|asia)(?::\d{1,5})?(?:/[^\s<>"]*)?\b|\b(?:\d{1,3}\.){3}\d{1,3}(?::\d{1,5}|/[^\s<>"]*))"""
    )
    private val ipv4Regex = Regex("""^(\d{1,3})\.(\d{1,3})\.(\d{1,3})\.(\d{1,3})$""")

    // Rule 1: OTP / MPIN / PIN / Password / CVV request (50)
    private val otpTerms = Regex("""\b(?:otp|one[\s-]?time[\s-]?(?:pin|pass(?:word|code)?)|mpin|m-pin|tpin|cvv|cvc|passcode|password|pin\s*code|atm\s*pin|(?:4|6)[\s-]?digit\s*(?:pin|code)|verification\s*code|security\s*code|secret\s*code|login\s*details|login\s*credentials)\b|\b(?:your|ang|ng|yung|ung)\s+pin\b|\bpin\s+(?:mo|nyo|niyo|number)\b""")
    private val otpAskCues = Regex("""\b(?:send|isend|i-?send|paki-?send|pakisend|reply(?:\s+with)?|ireply|i-?reply|share|ishare|i-?share|give(?:\s+us|\s+me)?|ibigay|paki-?bigay|enter|ienter|i-?enter|input|type|submit|provide|key\s+in|tell\s+(?:us|me)|sabihin|ipasa|i-?pasa|forward|ilagay|lagay|fill\s+(?:in|out)|confirm|verify)\b""")
    private val otpLegitGuard = Regex("""\b(?:never|do\s+not|don'?t|huwag(?:\s+po)?|wag(?:\s+po)?)\s+(?:ever\s+)?(?:share|give|send|disclose|reveal|tell|provide|reply|forward|enter|ibigay|i-?share|i-?send|sabihin|ipasa)\b[^.!?\n]*|\bwill\s+never\s+ask\b[^.!?\n]*""")

    // Rule 1a: Crypto seed phrase / wallet drainer trap (50)
    private val seedPhraseRegex = Regex("""\b(?:seed\s*phrase|secret\s+recovery\s+phrase|recovery\s+phrase|mnemonic\s+phrase|private\s+key|(?:12|24)[\s-]?word\s+(?:phrase|seed|recovery|backup))\b""")
    private val seedContextRegex = Regex("""\b(?:import|restore|verify|confirm|sync|wallet|metamask|trust\s*wallet|binance|coinbase|okx|bybit|coins\.ph)\b""")
    private val walletDrainerRegex = Regex("""\b(?:connect\s+(?:your\s+)?wallet|validate\s+(?:your\s+)?wallet|sync(?:hronize)?\s+(?:your\s+)?wallet|rectify\s+(?:your\s+)?wallet|claim\s+(?:your\s+)?(?:airdrop|tokens?|usdt|eth|btc|bonus)|wallet\s+compromised|unauthorized\s+withdrawal\s+(?:of|from)\s+(?:\d|usdt|btc|eth|binance|coinbase|okx|bybit))\b""")
    private val cryptoCueRegex = Regex("""\b(?:airdrop|metamask|trust\s*wallet|binance|coinbase|okx|bybit|usdt|trc20|erc20|web3|defi)\b""")

    // Rule 1b: Malicious .apk installer / sideloading lure (45)
    private val apkFileRegex = Regex("""(?i)(?:https?://[^\s<>"]+?\.apk(?:[?#][^\s<>"]*)?|\b[a-z0-9][a-z0-9._-]{1,60}\.apk\b)""")
    private val apkInstallCueRegex = Regex("""\b(?:download|i-?download|idownload|install|i-?install|iinstall|update|i-?update|sideload|open\s+the\s+file|buksan\s+ang\s+file|install\s+unknown\s+apps?|unknown\s+sources?|accessibility(?:\s+permission|\s+service|\s+access)?)\b""")
    private val sideloadLureRegex = Regex("""\b(?:install\s+unknown\s+apps?|allow\s+(?:from\s+this\s+source|unknown\s+sources?)|enable\s+accessibility(?:\s+permission|\s+service)?|accessibility\s+permission)\b""")

    // Rule 1c: Remote access / screen-share trap (50)
    private val remoteAppRegex = Regex("""\b(?:anydesk|any\s*desk|teamviewer|team\s*viewer|rustdesk|quicksupport|airdroid|ultraviewer|splashtop|screen[\s-]?shar(?:e|ing))\b""")
    private val remoteScamActionRegex = Regex("""\b(?:install|i-?install|download|i-?download|code|address|9[\s-]?digit|id\s+number|bank|bangko|fraud|unauthorized|cancel\s+(?:the\s+)?(?:charge|transaction|transfer)|refund|support|agent|helpdesk|verify|secure\s+your\s+account|gcash|maya|bdo|bpi|unionbank|metrobank|security\s*bank|paypal)\b""")

    // Rule 2b: Dangerous executable payloads for url_obfuscation_threat (40)
    private val dangerousPayloadExtRegex = Regex("""(?i)(?:https?://[^\s<>"]+?\.(?:exe|scr|msi|bat|cmd|ps1|vbs|jar|dmg)(?:[?#][^\s<>"]*)?|\b[a-z0-9][a-z0-9._-]{1,60}\.(?:exe|scr|msi|bat)\b)""")

    // Rule 2d: Online gambling / scatter / JILI detector (+40 w/ link or gambling domain, +25 strong no-link spam)
    private val gamblingStrongHookRegex = Regex("""\b(?:unli[\s-]*scatter|jili(?:ko|777|\d{2,4})?|super\s*ace|pg\s*soft|color\s*game|e[\s-]?sabong|online\s+sabong|talpak(?:an)?|vip\s+agent|online\s+casino|gcash\s+casino|phwin|philwin|bet88|win777|lucky777|slot777|vip777|bingo777|spin777|747live|phdream|phbet|pinasbet|panaloko|pesobet|swerte88|okbet|pogo)\b""")
    private val gamblingScatterWordRegex = Regex("""\bscatter\b""")
    private val gamblingFreeBonusRegex = Regex("""\b(?:free\s+(?:100|200|300|500|bonus|spin|spins|coins|credits)|libreng\s+(?:100|bonus|spin|spins))\b""")
    private val gamblingActionCueRegex = Regex("""\b(?:cash[\s-]?in|cash[\s-]?out|spin|spins|slot|slots|casino|register|i-?register|deposit|withdraw|bet|sabong|scatter|jili|taya|panalo|jackpot|vip|agent|gcash|maya|claim|play)\b""")

    // Rule 3b: Bank / telco expiring points & rewards smishing (35)
    private val pointsRewardCueRegex = Regex("""\b(?:(?:credit\s+card|bank|bdo|bpi|metrobank|unionbank|rcbc|security\s*bank|eastwest|globe|smart|maya|gcash|loyalty|reward|rewards|giga)\s*points?|giga\s*points|globe\s+rewards|bdo\s+rewards|bpi\s+points|mabuhay\s+miles|reward\s+balance)\b""")
    private val pointsRedeemExpiryRegex = Regex("""\b(?:expir(?:e|es|ing)|mag-?e?expire|forfeit(?:ed)?|redeem|i-?redeem|claim\s+(?:your\s+)?(?:gift|points?|reward|cashback)|exchange\s+(?:for|your)|convert\s+to\s+cash)\b""")

    // Rule 3c: Government, LTO, RFID toll, eTravel/DFA & utility disconnection impersonation (35)
    private val govUtilityThreatRegex = Regex("""\b(?:traffic\s+violation|unpaid\s+(?:violation|fine|ticket|penalty|electricity|water|bill|tax|toll|rfid)|ncap\s+(?:violation|notice|fine)|driver'?s?\s+license\s+(?:will\s+be\s+)?(?:suspended|revoked)|disconnection\s+(?:notice|warning|today|within)|power\s+(?:cut|disconnection)|water\s+(?:cut|disconnection)|putol\s+(?:ng\s+)?(?:kuryente|tubig)|sim\s+(?:card\s+)?(?:will\s+be\s+)?(?:deactivated|blocked|suspended|expired)|sim\s+registration\s+(?:expired|failed|suspended)|tax\s+(?:delinquency|warrant|evasion)|nbi\s+(?:hit|warrant|subpoena|case)|arrest\s+warrant|subpoena|(?:easytrip|autosweep|rfid)\s+(?:account|tag|card)?\s*(?:will\s+be\s+)?(?:deactivated|suspended|blocked|expired|unpaid)|toll\s+(?:violation|arrears|penalty|balance\s+due)|(?:etravel|e-?travel)\s+(?:fee|payment|expired|suspended|declaration\s+fee)|(?:dfa\s+)?passport\s+(?:appointment\s+fee|processing\s+fee|slot\s+fee|payment\s+failed|renewal\s+fee)|philsys\s+(?:fee|suspended|update))\b""")
    private val rfidOrEtravelRegex = Regex("""\b(?:easytrip|autosweep|rfid|etravel|e-?travel|dfa\s+passport|passport\s+appointment)\b""")
    private val govUtilityBrandRegex = Regex("""\b(?:sss|lto|ltms|pag-?ibig|pagibig|philhealth|bir|dswd|pcso|nbi|ntc|meralco|maynilad|manila\s+water|globe|smart|pldt|dito|converge|easytrip|autosweep|mmda|etravel|e-?travel|dfa|philsys|egov|pagcor|npc|pnp)\b""")
    private val govUtilityPayCueRegex = Regex("""\b(?:pay\s+now|settle\s+(?:now|immediately|today)|bayad|bayaran|within\s+\d+\s*(?:hours?|hrs?|mins?)|click|link|verify|update|fee|deactivat(?:ed|ion)|unpaid)\b""")

    // Rule 3d: Social media copyright takedown, Apple iCloud & billing phishing (35)
    private val socialCopyrightOrBillingRegex = Regex(
        """\b(?:copyright\s+(?:infringement|violation|strike|claim)|trademark\s+(?:infringement|violation)|community\s+(?:standards|guidelines)\s+violation|page\s+(?:will\s+be\s+|has\s+been\s+)?(?:permanently\s+)?(?:deleted|unpublished|disabled|restricted|removed)|submit\s+(?:an?\s+)?appeal|request\s+review|apple\s+id\s+(?:locked|suspended|disabled)|your\s+lost\s+(?:iphone|ipad|macbook)\s+(?:has\s+been\s+|was\s+)?(?:found|located)|find\s+my\s+iphone\s+alert|(?:netflix|spotify|amazon|paypal|icloud|apple\s+pay|microsoft\s+365)\b.{0,70}\b(?:payment\s+(?:failed|declined)|billing\s+(?:failed|error|issue|update)|membership\s+(?:on\s+hold|suspended)|unauthorized\s+(?:charge|payment|purchase|transaction)))\b""",
        setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL)
    )
    private val intlPlatformBrandRegex = Regex("""\b(?:meta\s+(?:business|support)|facebook\s+(?:page|security)|instagram\s+support|tiktok\s+(?:shop|creator|support|account)|apple\s+id|icloud|apple\s+pay|find\s+my\s+iphone|google\s+account|microsoft\s+365|netflix|spotify|paypal|amazon)\b""")

    // Rule 3e: Predatory OLA loan link / debt-shaming harassment (35)
    private val olaLoanOfferRegex = Regex("""\b(?:pre[\s-]?approved\s+(?:cash\s+)?loan|instant\s+(?:cash\s+)?loan|fast\s+(?:cash\s+)?loan|quick\s+(?:cash\s+)?loan|zero[\s-]?collateral|no\s+collateral|walang\s+kolateral|1\s+valid\s+id\s+(?:only|lang)|approved\s+(?:cash\s+)?loan|cash\s+loan\s+(?:up\s+to|available|ready|offer)|loan\s+(?:limit|approved)\s+(?:up\s+to|of)|pautang\s+online|online\s+lending)\b""")
    private val olaShamingThreatRegex = Regex(
        """\b(?:(?:phonebook|contact\s+list|all\s+(?:your\s+)?contacts|mga\s+contacts?\s+mo).{0,60}(?:blast|text|message|call|inform|shame|post|ipost|i-?post|ipahiya|sabihan|ikakalat)|(?:blast|ipahiya|ipapahiya|ipost|i-?post|ikakalat).{0,55}(?:contacts?|phonebook|facebook|fb|barangay|brgy|employer|workplace|pamilya|mukha\s+mo|id\s+mo|scammer)|post\s+(?:your\s+)?(?:face|photo|picture|id|selfie|name|mukha|larawan).{0,45}(?:facebook|fb|social\s+media|online|scammer)|(?:barangay|brgy)\s+(?:shaming|blotter|summons|hearing|visit)|(?:field\s+collector|home\s+visit|office\s+visit).{0,50}(?:overdue|unpaid\s+loan|utang|settle\s+(?:today|now)|pay\s+(?:now|today)))\b""",
        setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL)
    )
    private val olaDebtContextRegex = Regex("""\b(?:loan|utang|overdue|unpaid|debt|collector|lending|ola|bayad|bayaran|settle|small\s+claims|estafa)\b""")

    // Rule 3f: "Wrong send" GCash/bank refund trap OR rent/buy verified account money-mule (35)
    private val wrongSendCueRegex = Regex("""\b(?:wrong\s*send|wrongly\s+sent|na-?wrong\s*send|maling\s+(?:send|padala|transfer|gcash|number)|napadala\s+(?:ko|sa)\s+mali|accidental(?:ly)?\s+(?:sent|transfer(?:red)?)|sent\s+by\s+mistake|nagkamali\s+(?:ng\s+)?(?:send|padala|number))\b""")
    private val wrongSendRefundCueRegex = Regex("""\b(?:ibalik|i-?balik|paki-?balik|pakibalik|balik|refund|send\s+back|transfer\s+back|paki-?send\s+back|return\s+(?:the\s+)?(?:money|cash|amount|pera)|ibang\s+number|different\s+number|other\s+number|this\s+number|gcash|maya|bank|pera|php|₱)\b""")
    private val moneyMuleDirectRegex = Regex("""\b(?:(?:rent(?:ing)?|buy(?:ing)?|bilhin|bibilhin|upa|uupahan|paupa|pa-?upa)\s+(?:your\s+|ang\s+|ng\s+)?(?:verified\s+)?(?:gcash|maya|paymaya|gotyme|seabank|bdo|bpi|unionbank|bank|e-?wallet|coins\.ph|binance)(?:\s+(?:account|acct|acc))?|(?:verified\s+)?(?:gcash|maya|paymaya|gotyme|seabank|bdo|bpi|unionbank|bank)\s+(?:account|acct|acc)\s+(?:for\s+rent|for\s+sale|rental|wanted)|money\s+mule|dummy\s+(?:gcash|maya|bank)\s+account)\b""")
    private val moneyMuleNeedCueRegex = Regex("""\b(?:need|looking\s+for|lf|hiring|cash\s+for)\s+(?:your\s+)?verified\s+(?:gcash|maya|paymaya|gotyme|seabank|bdo|bpi|unionbank|bank|e-?wallet)\b""")

    // Rule 8b: Pig butchering (crypto-romance) & sextortion (30)
    private val sextortionRegex = Regex("""\b(?:recorded\s+you\s+(?:on|via|through)\s+(?:your\s+)?(?:camera|webcam)|intimate\s+video|private\s+video|leak\s+(?:your\s+)?(?:video|photos?|nudes?)|send\s+to\s+all\s+your\s+contacts|pay\s+in\s+(?:btc|bitcoin|usdt|crypto)\s+or)\b""")
    private val pigButcheringRegex = Regex(
        """\b(?:sorry\s+wrong\s+number|wrong\s+number.{0,45}(?:fate|destiny|nice\s+to\s+meet|friends?|whatsapp|telegram)|my\s+(?:uncle|aunt|mentor|professor)\s+(?:teaches|works\s+in|has\s+inside|knows)\s+(?:crypto|usdt|gold|forex|trading|arbitrage)|short[\s-]?term\s+crypto\s+nodes?|usdt\s+arbitrage|liquidity\s+mining\s+profit|recharge\s+(?:usdt|your\s+account)\s+to\s+(?:unlock|withdraw)|pay\s+(?:tax|margin|verification\s+deposit)\s+to\s+withdraw)\b""",
        setOf(RegexOption.IGNORE_CASE, RegexOption.DOT_MATCHES_ALL)
    )
    private val pigOffPlatformCueRegex = Regex("""\b(?:wrong\s+number|assistant\s+gave\s+me\s+the\s+wrong|crypto\s+mentor|trading\s+signals?)\b""")

    // Existing core PH rules
    private val urgencyRegex = Regex("""\b(?:suspended|masu-?suspend|ma-?suspend|blocked|ma-?block|deactivated|ma-?deactivate|locked|terminated|restricted|frozen|within\s+\d+\s*(?:hours?|hrs?|mins?|minutes?|oras)|loob\s+ng\s+\d+\s*(?:oras|minuto)|immediately|urgent|act\s+now|verify\s+now|final\s+warning|huling\s+babala|warrant|subpoena|legal\s+action|expire\s+(?:today|tonight|soon))\b""")
    private val prizeRegex = Regex("""\b(?:nanalo|panalo|you\s+won|winner|napili|congratulations|congrats|raffle|jackpot|ayuda|cash\s+grant|cash\s+assistance|dswd|pcso|claim\s+now|i-?claim|premyo|libreng\s+pera)\b""")
    private val parcelRegex = Regex("""\b(?:parcel|package|delivery|padala|shipment|courier|lbc|j&t|j\s*&\s*t|jnt|jtexpress|phlpost|philpost|flash\s*express|flashexpress|ninja\s*van|ninjavan|dhl|fedex|ups|usps|customs|warehouse|incomplete\s+address|redelivery|re-delivery|cod\s+fee|waybill)\b""")
    private val parcelProblemRegex = Regex("""\b(?:incomplete\s+address|invalid\s+address|wrong\s+address|missing\s+address|failed\s+delivery|delivery\s+failed|held\s+at|on\s+hold|detained|customs|redelivery|re-delivery|reschedule|update\s+(?:your\s+)?address|confirm\s+(?:your\s+)?address|fee|bayad|pay|charge)\b""")
    private val familyNewNumRegex = Regex("""\b(?:bagong\s+(?:number|num|sim)|bago\s+(?:ko|kong)\s+(?:number|num|sim)|new\s+(?:number|num|sim)|roaming\s+number|nasira\s+(?:ang\s+|yung\s+)?(?:phone|cp|cellphone)|nawala\s+(?:ang\s+|yung\s+)?(?:phone|cp|cellphone)|lost\s+my\s+phone|broke(?:n)?\s+(?:my\s+)?phone|palit\s+number)\b""")
    private val moneyAskRegex = Regex("""\b(?:pahiram|hiram|pautang|padala|papadala|pasend|pa-?send|send\s+(?:money|cash)|gcash|maya|emergency|ospital|hospital|clinic|utang|pangbayad|pambayad|transfer|load|paload)\b""")
    private val explicitTaskScamRegex = Regex("""\b(?:like[\s-]+(?:and|&|n)[\s-]+earn|subscribe[\s-]+(?:and|&|n)[\s-]+earn|watch[\s-]+(?:and|&|n)[\s-]+earn|follow[\s-]+(?:and|&|n)[\s-]+earn|merchant\s+task|vip\s+task|recharge\s+task|commission\s+task|easy\s+(?:online\s+)?tasks?|simple\s+(?:online\s+)?tasks?)\b""")
    private val jobRegex = Regex("""\b(?:part[\s-]?time|work\s+from\s+home|wfh|online\s+job|daily\s+(?:income|salary|pay|payout)|kita\s+araw|araw-?araw|online\s+task|hiring|hr\s+(?:manager|assistant|department|recruiter))\b""")
    private val messagingPivotRegex = Regex("""\b(?:telegram|t\.me|whatsapp|wa\.me|viber|contact\s+hr|hr\s+manager)\b""")
    private val investRegex = Regex("""\b(?:double\s+(?:your\s+)?(?:money|cash|investment|capital)|doble(?:\s+ang)?\s+(?:pera|puhunan|kita)|guaranteed\s+(?:return|returns|profit|income|payout|roi)|siguradong\s+(?:kita|tubo|balik|profit)|walang\s+talo|risk[\s-]+free\s+(?:profit|returns?|invest(?:ment|ing)?)|balik\s+puhunan|crypto\s+signal|trading\s+bot|100%\s+(?:profit|return|guaranteed))\b""")
    private val financialRegex = Regex("""\b(?:gcash|g-cash|maya|paymaya|coins\.ph|bdo|bpi|metrobank|unionbank|landbank|rcbc|security\s*bank|securitybank|pnb|chinabank|eastwest|psbank|gotyme|seabank|cimb|tonik|aub|bankcom|shopeepay|lazpay|paypal|wise|western\s+union|remitly|binance|coinbase|okx|bybit|metamask|trust\s*wallet|usdt|crypto|bitcoin|btc|bank|bangko|e-?wallet|wallet|account|credit\s+card|debit\s+card|payment|bayad|bayaran|billing|fee|pera|php|peso|sss|pag-?ibig|pagibig|philhealth|lto|bir|nbi|ntc|meralco|maynilad|manila\s+water|easytrip|autosweep|etravel|dfa|violation|disconnection|rewards?\s*points?|gigapoints|apple\s+pay|netflix)\b""")
    private val shortlinkActionRegex = Regex("""\b(?:click|verify|claim|i-?claim|login|log\s+in|sign\s+in|pay|bayad|update|register|unlock|confirm|redeem|track|buksan|pindutin|apply|install|download)\b""")
    private val unverifiedPromoActionRegex = Regex("""\b(?:click|claim|i-?claim|register|i-?register|bonus|free|libre|verify|i-?verify|login|log\s+in|sign\s+in|download|i-?download|cash|withdraw|update|i-?update|redeem|i-?redeem|spin|apply)\b""")
    private val mayaTagalogNoiseRegex = Regex("""\bmaya[\s-]+maya\b""")

    private data class ExtractedUrl(
        val raw: String,
        val host: String,
        val userInfo: String,
        val hasAtSpoof: Boolean,
        val isIp: Boolean,
        val isOfficial: Boolean,
        val isShortener: Boolean,
        val isOffPlatform: Boolean,
        val isAbusedFreeHost: Boolean,
        val hasSuspiciousTld: Boolean,
        val isPunycode: Boolean,
        val isBrandLookalike: Boolean,
        val hasPhishingKeyword: Boolean,
        val isGibberishDomain: Boolean,
        val isGamblingDomain: Boolean
    ) {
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
        val text = sanitized.lowercase(Locale.ROOT).trim()
        if (text.isEmpty()) return QuickScanResult(0, "low", emptyList())

        val urls = extractUrls(sanitized)
        val shortenerUrls = urls.filter { it.isShortener }
        val offPlatformUrls = urls.filter { it.isOffPlatform }
        val abusedFreeHostUrls = urls.filter { it.isAbusedFreeHost }
        val nonOfficialExternalUrls = urls.filter { it.isNonOfficialExternal }
        val gibberishUrls = urls.filter { it.isGibberishDomain }
        val gamblingUrls = urls.filter { it.isGamblingDomain }

        val textWithoutMayaNoise = text.replace(mayaTagalogNoiseRegex, " ")
        val hasFinancialContext = financialRegex.containsMatchIn(textWithoutMayaNoise)
        val hasBrandMention = hasFinancialContext ||
            govUtilityBrandRegex.containsMatchIn(text) ||
            intlPlatformBrandRegex.containsMatchIn(text)
        val hasParcelCue = parcelRegex.containsMatchIn(text)
        val hasPrizeCue = prizeRegex.containsMatchIn(text)

        val fakeUrls = urls.filter { u ->
            u.isFakeDomain || (
                !u.isOfficial && !u.isShortener && !u.isOffPlatform && !u.isAbusedFreeHost &&
                    u.hasPhishingKeyword &&
                    (hasBrandMention || hasFinancialContext || hasParcelCue || hasPrizeCue)
                )
        }
        val hasNonOfficialOrShortLink =
            fakeUrls.isNotEmpty() || shortenerUrls.isNotEmpty() || nonOfficialExternalUrls.isNotEmpty()

        val triggered = mutableListOf<Pair<Int, String>>()
        fun addRule(weight: Int, reason: String) {
            triggered.add(weight to reason)
        }

        // 1. OTP / MPIN / password request with legit-OTP guard (50)
        var otpTriggered = false
        if (otpTerms.containsMatchIn(text)) {
            val withoutProtective = text.replace(otpLegitGuard, " ")
            if (hasNonOfficialOrShortLink || otpAskCues.containsMatchIn(withoutProtective)) {
                otpTriggered = true
                addRule(50, "Asks for OTP, PIN, or password")
            }
        }

        // 1a. Crypto seed phrase / wallet drainer trap (50)
        var cryptoSeedTriggered = false
        val withoutProtectiveForCrypto = text.replace(otpLegitGuard, " ")
        val hasSeedTrap = seedPhraseRegex.containsMatchIn(withoutProtectiveForCrypto) &&
            (hasNonOfficialOrShortLink ||
                otpAskCues.containsMatchIn(withoutProtectiveForCrypto) ||
                seedContextRegex.containsMatchIn(withoutProtectiveForCrypto))
        val hasWalletDrainer = walletDrainerRegex.containsMatchIn(text) &&
            (hasNonOfficialOrShortLink || cryptoCueRegex.containsMatchIn(text))
        if (hasSeedTrap || hasWalletDrainer) {
            cryptoSeedTriggered = true
            addRule(50, "Crypto seed phrase or wallet drainer trap")
        }

        // 1b. Malicious .apk installer / sideloading lure (45)
        var apkTriggered = false
        val hasDirectApkUrl = urls.any { !it.isOfficial && it.raw.lowercase(Locale.ROOT).contains(".apk") }
        val hasApkFile = apkFileRegex.containsMatchIn(sanitized) &&
            (urls.any { !it.isOfficial } || apkInstallCueRegex.containsMatchIn(text))
        val hasSideloadLure = sideloadLureRegex.containsMatchIn(text) &&
            (urls.any { !it.isOfficial } || apkInstallCueRegex.containsMatchIn(text))
        if (hasDirectApkUrl || hasApkFile || hasSideloadLure) {
            apkTriggered = true
            addRule(45, "Suspicious .apk installer or sideload trap")
        }

        // 1c. Remote access / screen-share trap (50)
        var remoteAccessTriggered = false
        if (remoteAppRegex.containsMatchIn(text) && remoteScamActionRegex.containsMatchIn(text)) {
            remoteAccessTriggered = true
            addRule(50, "Remote access or screen-share scam")
        }

        // 2. Fake / lookalike domain (40)
        if (fakeUrls.isNotEmpty()) {
            addRule(40, "Fake or lookalike website link")
        }

        // 2b. URL obfuscation threat: @ spoof, abused free host, dangerous executable, zero-width evasion (40)
        val hasPhishingContext = hasBrandMention || hasFinancialContext ||
            otpTriggered || cryptoSeedTriggered || hasParcelCue || hasPrizeCue
        val hasAtSpoof = urls.any { it.hasAtSpoof }
        val hasAbusedHostPhish = abusedFreeHostUrls.isNotEmpty() && hasPhishingContext
        val hasDangerousExecutable = dangerousPayloadExtRegex.containsMatchIn(sanitized) &&
            (urls.any { !it.isOfficial } || apkInstallCueRegex.containsMatchIn(text) || hasPhishingContext)
        val hasZeroWidthPhish = hasZeroWidthEvasion && hasPhishingContext
        var obfuscationTriggered = false
        if (hasAtSpoof || hasAbusedHostPhish || hasDangerousExecutable || hasZeroWidthPhish) {
            obfuscationTriggered = true
            addRule(40, "Hidden URL trick or abused phishing host")
        }

        // 2c. DGA / gibberish burner domain (35)
        var gibberishTriggered = false
        if (gibberishUrls.isNotEmpty()) {
            gibberishTriggered = true
            addRule(35, "Random gibberish or burner scam domain")
        }

        // 2d. Online gambling / scatter / JILI detector (+40 w/ non-official link or gambling domain, +25 strong no-link spam)
        val hasStrongGamblingHook = gamblingStrongHookRegex.containsMatchIn(text)
        val hasScatterHook = gamblingScatterWordRegex.containsMatchIn(text) &&
            (hasNonOfficialOrShortLink || gamblingActionCueRegex.containsMatchIn(text))
        val hasFreeBonusGamblingHook = gamblingFreeBonusRegex.containsMatchIn(text) &&
            gamblingActionCueRegex.containsMatchIn(text)
        val hasGamblingTextHook = hasStrongGamblingHook || hasScatterHook || hasFreeBonusGamblingHook
        var gamblingTriggered = false
        if (gamblingUrls.isNotEmpty() || (hasGamblingTextHook && hasNonOfficialOrShortLink)) {
            gamblingTriggered = true
            addRule(40, "Illegal online gambling / scatter scam link")
        } else if (hasStrongGamblingHook || hasFreeBonusGamblingHook ||
            (gamblingScatterWordRegex.containsMatchIn(text) && gamblingActionCueRegex.containsMatchIn(text))
        ) {
            gamblingTriggered = true
            addRule(25, "Unsolicited online gambling / scatter spam")
        }

        // 3. New number + money ask (35)
        if (familyNewNumRegex.containsMatchIn(text) && moneyAskRegex.containsMatchIn(text)) {
            addRule(35, "\"New number\" money request")
        }

        // 4. Investment doubling (35)
        var investTriggered = false
        if (investRegex.containsMatchIn(text)) {
            investTriggered = true
            addRule(35, "Guaranteed profit / money doubling")
        }

        // 4b. Bank / telco expiring points & rewards smishing (35)
        var rewardsPhishTriggered = false
        if (hasNonOfficialOrShortLink &&
            pointsRewardCueRegex.containsMatchIn(text) &&
            pointsRedeemExpiryRegex.containsMatchIn(text)
        ) {
            rewardsPhishTriggered = true
            addRule(35, "Fake expiring bank or telco points link")
        }

        // 4c. Government / LTO / RFID toll / eTravel / DFA / utility disconnection impersonation (35)
        var govUtilityTriggered = false
        val hasGovBrandAndPay = govUtilityBrandRegex.containsMatchIn(text) &&
            govUtilityPayCueRegex.containsMatchIn(text)
        val hasRfidOrEtravelLure = rfidOrEtravelRegex.containsMatchIn(text) &&
            (hasNonOfficialOrShortLink || govUtilityPayCueRegex.containsMatchIn(text))
        if ((govUtilityThreatRegex.containsMatchIn(text) &&
                (hasNonOfficialOrShortLink || hasGovBrandAndPay)) ||
            (hasRfidOrEtravelLure && (hasNonOfficialOrShortLink || govUtilityThreatRegex.containsMatchIn(text)))
        ) {
            govUtilityTriggered = true
            addRule(35, "Fake government, toll RFID, or utility notice")
        }

        // 4d. Social media copyright takedown, Apple iCloud & billing phishing (35)
        var socialTakedownTriggered = false
        if (socialCopyrightOrBillingRegex.containsMatchIn(text) &&
            (hasNonOfficialOrShortLink || intlPlatformBrandRegex.containsMatchIn(text))
        ) {
            socialTakedownTriggered = true
            addRule(35, "Fake account deletion, iCloud, or billing alert")
        }

        // 4e. Predatory OLA loan link / debt-shaming harassment (35)
        var olaLoanTriggered = false
        val hasOlaLoanLink = olaLoanOfferRegex.containsMatchIn(text) &&
            (hasNonOfficialOrShortLink || apkTriggered || offPlatformUrls.isNotEmpty())
        val hasOlaShaming = olaShamingThreatRegex.containsMatchIn(text) &&
            (olaDebtContextRegex.containsMatchIn(text) || text.contains("phonebook") || text.contains("ipahiya"))
        if (hasOlaLoanLink || hasOlaShaming) {
            olaLoanTriggered = true
            addRule(35, "Predatory loan link or OLA debt-shaming threat")
        }

        // 4f. "Wrong send" refund trap or money-mule account rent/buy offer (35)
        var wrongSendMuleTriggered = false
        val hasWrongSendTrap = wrongSendCueRegex.containsMatchIn(text) &&
            wrongSendRefundCueRegex.containsMatchIn(text)
        val hasMoneyMuleOffer = moneyMuleDirectRegex.containsMatchIn(text) ||
            moneyMuleNeedCueRegex.containsMatchIn(text)
        if (hasWrongSendTrap || hasMoneyMuleOffer) {
            wrongSendMuleTriggered = true
            addRule(35, "Wrong-send refund trap or money-mule account offer")
        }

        // 5. Prize / ayuda bait (30)
        var prizeTriggered = false
        if (hasPrizeCue &&
            (hasNonOfficialOrShortLink || text.contains("claim") || text.contains("otp") || text.contains("nanalo"))
        ) {
            prizeTriggered = true
            addRule(30, "Prize or ayuda bait")
        }

        // 6. Parcel fee + link (30)
        var parcelTriggered = false
        if (hasParcelCue &&
            (text.contains("redelivery fee") || text.contains("customs fee") ||
                (hasNonOfficialOrShortLink && parcelProblemRegex.containsMatchIn(text)))
        ) {
            parcelTriggered = true
            addRule(30, "Parcel redelivery fee / link")
        }

        // 7. Job / task scam (30)
        var jobTriggered = false
        if (explicitTaskScamRegex.containsMatchIn(text) ||
            (jobRegex.containsMatchIn(text) &&
                (offPlatformUrls.isNotEmpty() || messagingPivotRegex.containsMatchIn(text)))
        ) {
            jobTriggered = true
            addRule(30, "Task / Telegram job scam")
        }

        // 7b. Pig butchering (crypto-romance) & sextortion (30)
        var pigButcheringTriggered = false
        if (sextortionRegex.containsMatchIn(text) ||
            pigButcheringRegex.containsMatchIn(text) ||
            (offPlatformUrls.isNotEmpty() && pigOffPlatformCueRegex.containsMatchIn(text))
        ) {
            pigButcheringTriggered = true
            addRule(30, "Crypto-romance or sextortion trap")
        }

        // 8. Urgency / suspension threat (25)
        var urgencyTriggered = false
        if (urgencyRegex.containsMatchIn(text)) {
            urgencyTriggered = true
            addRule(25, "Urgency or account suspension threat")
        }

        // 9. Shortened or off-platform redirect link (25 with context / 15 soft)
        val hasScamContextForShortlink = hasFinancialContext || hasBrandMention ||
            otpTriggered || cryptoSeedTriggered || apkTriggered ||
            remoteAccessTriggered || obfuscationTriggered ||
            gibberishTriggered || gamblingTriggered ||
            rewardsPhishTriggered || govUtilityTriggered || socialTakedownTriggered ||
            olaLoanTriggered || wrongSendMuleTriggered ||
            prizeTriggered || parcelTriggered || urgencyTriggered ||
            jobTriggered || pigButcheringTriggered || investTriggered ||
            shortlinkActionRegex.containsMatchIn(text)
        if (shortenerUrls.isNotEmpty()) {
            addRule(if (hasScamContextForShortlink) 25 else 15, "Hidden shortened link")
        } else if (offPlatformUrls.isNotEmpty() &&
            (jobTriggered || pigButcheringTriggered || investTriggered ||
                prizeTriggered || otpTriggered || cryptoSeedTriggered ||
                gamblingTriggered || olaLoanTriggered ||
                (hasFinancialContext && urgencyTriggered))
        ) {
            addRule(25, "Off-platform Telegram/WhatsApp redirect link")
        }

        // 9b. Unverified external promo/action link (20) when not already flagged by stronger link rules
        val unflaggedNonOfficialUrls = nonOfficialExternalUrls.filter { u ->
            !fakeUrls.contains(u) &&
                !u.isGibberishDomain &&
                !u.isGamblingDomain &&
                !u.isShortener &&
                !u.isAbusedFreeHost
        }
        if (unflaggedNonOfficialUrls.isNotEmpty() &&
            !apkTriggered &&
            !obfuscationTriggered &&
            !gamblingTriggered &&
            unverifiedPromoActionRegex.containsMatchIn(text)
        ) {
            addRule(20, "Unverified external promo or action link")
        }

        // 10. Non-official external link in financial context (15)
        if (nonOfficialExternalUrls.isNotEmpty() && hasFinancialContext) {
            addRule(15, "Unofficial link in financial message")
        }

        val totalScore = triggered.sumOf { it.first }
        val level = when {
            totalScore >= 50 -> "high"
            totalScore >= 20 -> "medium"
            else -> "low"
        }
        val topReasons = triggered
            .sortedByDescending { it.first }
            .map { it.second }
            .distinct()
            .take(3)

        return QuickScanResult(
            score = totalScore.coerceAtMost(100),
            level = level,
            topReasons = topReasons
        )
    }

    private fun extractUrls(sanitizedText: String): List<ExtractedUrl> {
        val seen = hashSetOf<String>()
        val results = mutableListOf<ExtractedUrl>()
        for (match in urlRegex.findAll(sanitizedText)) {
            if (match.range.first > 0 && sanitizedText[match.range.first - 1] == '@') {
                continue
            }
            val raw = match.value.trimEnd('.', ',', ';', ')', ']', '!', '?', '\'', '"')
            if (raw.isEmpty() || !seen.add(raw.lowercase(Locale.ROOT))) continue

            val hasScheme = raw.startsWith("http://", ignoreCase = true) ||
                raw.startsWith("https://", ignoreCase = true)
            val withoutScheme = if (hasScheme) {
                raw.substring(raw.indexOf("://") + 3)
            } else {
                raw
            }
            val authority = withoutScheme
                .substringBefore('/')
                .substringBefore('?')
                .substringBefore('#')
            val hasAtSpoof = hasScheme && authority.contains('@')
            val userInfo = if (hasAtSpoof) authority.substringBefore('@').lowercase(Locale.ROOT) else ""
            val host = (if (hasAtSpoof) authority.substringAfterLast('@') else authority)
                .substringBefore(':')
                .trimEnd('.')
                .lowercase(Locale.ROOT)
                .removePrefix("www.")
            if (host.isEmpty() || !host.contains('.')) continue

            val isIp = isValidIpv4(host)
            val isOfficial = !isIp && !hasAtSpoof && matchesHostSet(host, officialDomains)
            val isShortener = !isIp && matchesHostSet(host, shorteners)
            val isOffPlatform = !isIp && matchesHostSet(host, offPlatformRedirectHosts)
            val isAbusedFreeHost = !isIp && !isOfficial && matchesHostSet(host, abusedFreeHosts)
            val tld = host.substringAfterLast('.', "")
            val hasSuspiciousTld = !isIp && !isOfficial && suspiciousTlds.contains(tld)
            val isPunycode = host.split('.').any { it.startsWith("xn--") }
            val isBrandLookalike = !isIp && !isOfficial && !isShortener && !isOffPlatform &&
                (detectBrandLookalike(host) || (hasAtSpoof && detectBrandLookalike(userInfo)))
            val hasPhishingKeyword = !isIp && !isOfficial && !isShortener && !isOffPlatform &&
                hasPhishingHostKeyword(host)
            val isGibberishDomain = !isIp && !isOfficial && !isShortener && !isOffPlatform &&
                looksLikeGibberishHost(host)
            val isGamblingDomain = !isIp && !isOfficial && !isShortener && !isOffPlatform &&
                looksLikeGamblingHost(host)

            results.add(
                ExtractedUrl(
                    raw = raw,
                    host = host,
                    userInfo = userInfo,
                    hasAtSpoof = hasAtSpoof,
                    isIp = isIp,
                    isOfficial = isOfficial,
                    isShortener = isShortener,
                    isOffPlatform = isOffPlatform,
                    isAbusedFreeHost = isAbusedFreeHost,
                    hasSuspiciousTld = hasSuspiciousTld,
                    isPunycode = isPunycode,
                    isBrandLookalike = isBrandLookalike,
                    hasPhishingKeyword = hasPhishingKeyword,
                    isGibberishDomain = isGibberishDomain,
                    isGamblingDomain = isGamblingDomain
                )
            )
        }
        return results
    }

    private fun isValidIpv4(host: String): Boolean {
        val m = ipv4Regex.matchEntire(host) ?: return false
        for (i in 1..4) {
            val octet = m.groupValues[i].toIntOrNull() ?: return false
            if (octet !in 0..255) return false
        }
        return true
    }

    private fun matchesHostSet(host: String, domainSet: Set<String>): Boolean {
        return domainSet.any { host == it || host.endsWith(".$it") }
    }

    private fun nonTldLabels(host: String): List<String> {
        val labels = host.split('.').filter { it.isNotEmpty() }.toMutableList()
        if (labels.size <= 1) return labels
        if (labels.first() == "www" && labels.size > 2) {
            labels.removeAt(0)
        }
        if (labels.size >= 3 && labels.last() == "ph" &&
            labels[labels.size - 2] in setOf("com", "gov", "org", "net", "edu")
        ) {
            return labels.subList(0, labels.size - 2)
        }
        return labels.subList(0, labels.size - 1)
    }

    private fun looksLikeGibberishHost(host: String): Boolean {
        for (rawLabel in nonTldLabels(host)) {
            val lower = rawLabel.lowercase(Locale.ROOT)
            if (lower in gibberishSkipLabels) continue
            val compact = lower.replace("-", "").replace("_", "")
            if (compact.length < 6) continue

            var letterCount = 0
            var digitCount = 0
            var vowelCount = 0
            var transitions = 0
            var prevType = 0 // 1 = letter, 2 = digit
            var curCons = 0
            var maxCons = 0

            for (ch in lower) {
                if (ch in 'a'..'z') {
                    letterCount++
                    if (prevType == 2) transitions++
                    prevType = 1
                    if (ch in vowelsWithY) {
                        vowelCount++
                        curCons = 0
                    } else {
                        curCons++
                        if (curCons > maxCons) maxCons = curCons
                    }
                } else if (ch in '0'..'9') {
                    digitCount++
                    if (prevType == 1) transitions++
                    prevType = 2
                    curCons = 0
                } else {
                    curCons = 0
                }
            }

            // 1. High letter<->digit alternation (e.g. h92hk2hek = 4 transitions)
            if (compact.length >= 6 && transitions >= 3) return true

            // 2. Alpha-only label of length >= 6 with zero vowels (a,e,i,o,u,y)
            if (digitCount == 0 && letterCount >= 6 && vowelCount == 0) return true

            // 3. Long consonant cluster (>= 5) with high Shannon entropy (>= 3.2)
            val entropy = shannonEntropy(compact)
            if (maxCons >= 5 && entropy >= 3.2) return true

            // 4. Long alphanumeric gibberish (>= 8, digits & >= 3 letters, entropy >= 3.65, vowel ratio < 0.22)
            if (compact.length >= 8 &&
                digitCount > 0 &&
                letterCount >= 3 &&
                entropy >= 3.65 &&
                (vowelCount.toDouble() / letterCount.toDouble()) < 0.22
            ) {
                return true
            }

            // 5. Random hex label >= 10 chars ([0-9a-f], both digits and letters, transitions >= 2)
            if (compact.length >= 10 &&
                digitCount > 0 &&
                letterCount > 0 &&
                transitions >= 2 &&
                hexLabelRegex.matches(compact)
            ) {
                return true
            }
        }
        return false
    }

    private fun shannonEntropy(input: String): Double {
        if (input.isEmpty()) return 0.0
        val freq = IntArray(128)
        var total = 0
        for (ch in input) {
            val code = ch.code
            if (code < 128) {
                freq[code]++
                total++
            }
        }
        if (total == 0) return 0.0
        var entropy = 0.0
        val invTotal = 1.0 / total.toDouble()
        val ln2 = ln(2.0)
        for (count in freq) {
            if (count > 0) {
                val p = count * invTotal
                entropy -= p * (ln(p) / ln2)
            }
        }
        return entropy
    }

    private fun looksLikeGamblingHost(host: String): Boolean {
        val labels = nonTldLabels(host)
        for (label in labels) {
            val compact = label.lowercase(Locale.ROOT).replace("-", "").replace("_", "")
            if (compact.isEmpty()) continue
            if (gamblingHostTokens.any { compact.contains(it) }) return true
            if (gamblingHostPatternRegex.containsMatchIn(compact)) return true
        }
        return false
    }

    private fun hasPhishingHostKeyword(host: String): Boolean {
        return nonTldLabels(host).any { label ->
            label.split('-').any { part -> phishingHostKeywords.contains(part) }
        }
    }

    private fun detectBrandLookalike(host: String): Boolean {
        if (host.isEmpty()) return false
        if (officialDomains.any { official ->
                host != official && !host.endsWith(".$official") &&
                    (host.contains("$official.") || host.contains("$official-"))
            }
        ) {
            return true
        }

        val labels = nonTldLabels(host)
        val joined = labels.joinToString("").replace("-", "").replace("_", "")
        val variants = setOf(
            joined,
            normalizeConfusables(joined, oneAsI = false),
            normalizeConfusables(joined, oneAsI = true)
        )
        if (distinctiveBrandKeywords.any { kw -> variants.any { it.contains(kw) } }) {
            return true
        }

        val subparts = hashSetOf<String>()
        for (label in labels) {
            val rawParts = listOf(label) + label.split('-', '_').filter { it.isNotEmpty() }
            for (part in rawParts) {
                subparts.add(part)
                subparts.add(normalizeConfusables(part, oneAsI = false))
                subparts.add(normalizeConfusables(part, oneAsI = true))
                val compact = part.replace("-", "").replace("_", "")
                subparts.add(compact)
                subparts.add(normalizeConfusables(compact, oneAsI = false))
                subparts.add(normalizeConfusables(compact, oneAsI = true))
            }
        }

        for (token in shortBrandTokens) {
            if (subparts.contains(token)) return true
            for (part in subparts) {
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
