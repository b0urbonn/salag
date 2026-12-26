package ph.pixel6.hinto_muna

import java.io.BufferedReader
import java.util.Locale

/**
 * Streaming, zero-dependency DNS filterlist parser supporting the most popular
 * public zero-server community filterlists (HaGeZi, AdGuard DNS Filter, OISD,
 * StevenBlack hosts, Peter Lowe, and custom HTTPS lists):
 * - Adblock Plus (ABP) domain rules: `||example.com^`, `||example.com^$important`
 * - ABP exception rules: `@@||example.com^`
 * - Hosts file rules: `0.0.0.0 example.com`, `127.0.0.1 example.com`, `:: example.com`
 * - Wildcard & plain domain lists: `*.example.com`, `.example.com`, `example.com`
 *
 * Strictly ignores cosmetic/element-hiding rules (`##`, `#@#`), path/URL rules
 * (`||example.com/ads.js`), IP literals, `localhost`, `.local`, `.arpa`, and
 * malformed labels.
 */
object WebGuardFilterListParser {
    private val IPV4_REGEX = Regex("""^\d{1,3}(\.\d{1,3}){3}$""")
    private val DNS_LABEL_REGEX = Regex("""^[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?$""")
    private val ALPHA_TLD_REGEX = Regex("""^[a-z]{2,63}$""")
    private val PUNYCODE_TLD_REGEX = Regex("""^xn--[a-z0-9-]{2,59}$""")
    private val HOSTS_PREFIXES = setOf("0.0.0.0", "127.0.0.1", "::", "::1", "0")
    private val WHITESPACE_SPLIT = Regex("""\s+""")

    data class ParsedFilterList(
        val blockedDomains: Set<String>,
        val exceptionDomains: Set<String>,
        val rawLinesParsed: Int,
        val truncated: Boolean
    )

    fun parseFilterStream(
        reader: BufferedReader,
        maxDomains: Int = 300_000
    ): ParsedFilterList {
        val blocked = HashSet<String>(minOf(maxDomains, 32_768))
        val exceptions = HashSet<String>(256)
        var rawLines = 0
        var truncated = false

        var line = reader.readLine()
        while (line != null) {
            rawLines++
            val trimmed = line.trim()
            if (trimmed.isNotEmpty() && !isCommentOrMetadataLine(trimmed)) {
                parseLineInto(trimmed, blocked, exceptions, maxDomains)?.let { hitCap ->
                    if (hitCap) truncated = true
                }
            }
            line = reader.readLine()
        }

        // Subtract any in-list ABP exception overrides
        if (exceptions.isNotEmpty()) {
            blocked.removeAll(exceptions)
        }

        return ParsedFilterList(
            blockedDomains = blocked,
            exceptionDomains = exceptions,
            rawLinesParsed = rawLines,
            truncated = truncated
        )
    }

    private fun isCommentOrMetadataLine(line: String): Boolean {
        val first = line[0]
        if (first == '#' || first == '!' || first == '[' || first == ';') return true
        // Skip cosmetic/HTML/JS ABP rules and regex rules
        if (line.contains("##") || line.contains("#@#") || line.contains("#?#") ||
            line.contains("#$#") || line.startsWith("/")
        ) {
            return true
        }
        return false
    }

    /** Returns `true` if the maxDomains cap was hit on this line. */
    private fun parseLineInto(
        line: String,
        blocked: MutableSet<String>,
        exceptions: MutableSet<String>,
        maxDomains: Int
    ): Boolean? {
        // 1. ABP exception rule: @@||example.com^ (optional $modifiers without path)
        if (line.startsWith("@@||")) {
            val domain = extractAbpDomain(line.substring(4)) ?: return null
            if (exceptions.size < 50_000) {
                exceptions.add(domain)
            }
            return false
        }

        // 2. ABP block rule: ||example.com^ (skip path rules like ||example.com/ad.js)
        if (line.startsWith("||")) {
            val domain = extractAbpDomain(line.substring(2)) ?: return null
            if (blocked.size >= maxDomains) return true
            blocked.add(domain)
            return false
        }

        // Skip other ABP exception syntax we can't safely map to DNS
        if (line.startsWith("@@")) return null

        // 3. Strip inline `#` or `!` comments for hosts / plain formats
        val withoutComment = stripInlineComment(line)
        if (withoutComment.isEmpty()) return null

        val parts = WHITESPACE_SPLIT.split(withoutComment)
        if (parts.isEmpty()) return null

        // 4. Hosts format: `0.0.0.0 domain1.com domain2.com`
        if (parts.size >= 2 && parts[0] in HOSTS_PREFIXES) {
            for (i in 1 until parts.size) {
                val domain = validateAndNormalizeDomain(parts[i]) ?: continue
                if (blocked.size >= maxDomains) return true
                blocked.add(domain)
            }
            return false
        }

        // 5. Wildcard or plain single-domain line (`*.example.com`, `.example.com`, `example.com`)
        if (parts.size == 1) {
            val domain = validateAndNormalizeDomain(parts[0]) ?: return null
            if (blocked.size >= maxDomains) return true
            blocked.add(domain)
            return false
        }

        return null
    }

    private fun extractAbpDomain(rest: String): String? {
        // Must end with `^` or contain `^$` (no path `/` before `^`)
        val caretIdx = rest.indexOf('^')
        if (caretIdx <= 0) return null
        val hostCandidate = rest.substring(0, caretIdx)
        // Reject path/query/port/wildcard-in-middle rules that don't represent a pure DNS domain
        if (hostCandidate.contains('/') || hostCandidate.contains('*') ||
            hostCandidate.contains(':') || hostCandidate.contains('?')
        ) {
            return null
        }
        // Check modifiers after `^` (if any)
        if (caretIdx + 1 < rest.length) {
            val tail = rest.substring(caretIdx + 1)
            if (!tail.startsWith("$")) return null
            val modifiers = tail.substring(1).lowercase(Locale.ROOT)
            // Skip domain-scoped, badfilter, or non-DNS modifiers (`domain=`, `denyallow=`, `badfilter`, `csp=`, `redirect=`)
            if (modifiers.contains("badfilter") ||
                modifiers.contains("domain=") ||
                modifiers.contains("denyallow=") ||
                modifiers.contains("csp=") ||
                modifiers.contains("redirect") ||
                modifiers.contains("removeparam") ||
                modifiers.contains("replace=") ||
                modifiers.contains("dnstype=")
            ) {
                return null
            }
        }
        return validateAndNormalizeDomain(hostCandidate)
    }

    private fun stripInlineComment(line: String): String {
        var end = line.length
        val hashIdx = line.indexOf('#')
        if (hashIdx >= 0 && hashIdx < end) end = hashIdx
        val bangIdx = line.indexOf('!')
        if (bangIdx >= 0 && bangIdx < end) end = bangIdx
        return line.substring(0, end).trim()
    }

    fun validateAndNormalizeDomain(raw: String): String? {
        var host = raw.trim().lowercase(Locale.ROOT)
        if (host.isEmpty() || host.length > 253) return null
        while (host.startsWith("*.")) {
            host = host.substring(2)
        }
        host = host.trim('.')
        if (host.length < 4 || host.length > 253 || !host.contains('.') || host.contains("..")) {
            return null
        }
        if (host == "localhost" ||
            host.endsWith(".localhost") ||
            host.endsWith(".local") ||
            host.endsWith(".localdomain") ||
            host.endsWith(".arpa") ||
            host.endsWith(".lan") ||
            host == "broadcasthost" ||
            host.contains(':') ||
            IPV4_REGEX.matches(host)
        ) {
            return null
        }
        val labels = host.split('.')
        if (labels.size < 2) return null
        for (label in labels) {
            if (label.isEmpty() || label.length > 63 || !DNS_LABEL_REGEX.matches(label)) {
                return null
            }
        }
        val tld = labels.last()
        if (!ALPHA_TLD_REGEX.matches(tld) && !PUNYCODE_TLD_REGEX.matches(tld)) {
            return null
        }
        return host
    }
}
