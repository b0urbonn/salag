package ph.pixel6.hinto_muna

import android.content.Context
import android.os.Build
import android.telecom.Call
import android.telecom.CallScreeningService
import android.telecom.TelecomManager
import androidx.annotation.RequiresApi
import org.json.JSONArray
import org.json.JSONObject

/**
 * 100% offline Android CallScreeningService (`ROLE_CALL_SCREENING`, API 29+)
 * powering Guardia CallBlock. Screens incoming calls strictly against the
 * user's local Blocklist, Approved List, and Smart Block rules in <1ms with
 * zero network calls.
 */
@RequiresApi(Build.VERSION_CODES.Q)
class GuardiaCallScreeningService : CallScreeningService() {
    companion object {
        const val PREFS_NAME = "guardia_call_block_prefs"
        const val KEY_BLOCK_LIST_ENABLED = "block_blocklist"
        const val KEY_BLOCK_UNKNOWN = "block_unknown_hidden"
        const val KEY_BLOCK_SCAM_COUNTRIES = "block_scam_countries"
        const val KEY_BLOCK_INTL = "block_international"
        const val KEY_BLOCKED_NUMBERS = "blocked_numbers"
        const val KEY_BLOCKED_PREFIXES = "blocked_prefixes"
        const val KEY_APPROVED_NUMBERS = "approved_numbers"
        const val KEY_BLOCKED_LOGS_JSON = "blocked_logs_json"
        private const val MAX_LOGS = 250
        private val logLock = Any()

        /**
         * High-risk overseas scam-hub & Wangiri callback country codes (sorted longest-first).
         * Matched against both `+<cc>` and `00<cc>` prefixes in <1ms offline.
         */
        val HIGH_RISK_SCAM_COUNTRY_CODES = listOf(
            "855", // Cambodia
            "856", // Laos
            "234", // Nigeria
            "233", // Ghana
            "225", // Ivory Coast
            "252", // Somalia
            "881", // Satellite (GMSS)
            "882", // Satellite (International)
            "675", // Papua New Guinea
            "375", // Belarus
            "216", // Tunisia
            "95"   // Myanmar
        )

        fun normalizeDigits(raw: String): String {
            var digits = raw.replace(Regex("[^0-9]"), "")
            if (digits.startsWith("0063") && (digits.length == 13 || digits.length == 14)) {
                digits = digits.substring(2)
            }
            if (digits.startsWith("63") && (digits.length == 11 || digits.length == 12)) {
                digits = "0${digits.substring(2)}"
            }
            return digits
        }

        fun matchesHighRiskScamCountry(compactRaw: String): Boolean {
            if (compactRaw.startsWith("+")) {
                val afterPlus = compactRaw.substring(1)
                return HIGH_RISK_SCAM_COUNTRY_CODES.any { afterPlus.startsWith(it) }
            }
            if (compactRaw.startsWith("00") && compactRaw.length > 2) {
                val after00 = compactRaw.substring(2)
                return HIGH_RISK_SCAM_COUNTRY_CODES.any { after00.startsWith(it) }
            }
            return false
        }

        fun appendLog(
            context: Context,
            number: String,
            reason: String,
            wasBlocked: Boolean = true,
            callType: String = if (wasBlocked) "blocked" else "incoming"
        ) {
            synchronized(logLock) {
                try {
                    val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    val existing = try {
                        JSONArray(prefs.getString(KEY_BLOCKED_LOGS_JSON, "[]") ?: "[]")
                    } catch (_: Exception) {
                        JSONArray()
                    }
                    val now = System.currentTimeMillis()
                    val next = JSONArray()
                    val entry = JSONObject().apply {
                        put("id", "native_${now}_${(number.hashCode() and 0xFFFF)}")
                        put("number", number.ifBlank { "Unknown / Hidden" })
                        put("reason", reason)
                        put("timestamp", now)
                        put("wasBlocked", wasBlocked)
                        put("callType", callType)
                        put("durationSeconds", 0)
                        put("source", "call_screening")
                    }
                    next.put(entry)
                    val limit = minOf(existing.length(), MAX_LOGS - 1)
                    for (i in 0 until limit) {
                        next.put(existing.get(i))
                    }
                    prefs.edit().putString(KEY_BLOCKED_LOGS_JSON, next.toString()).apply()
                } catch (_: Exception) {
                    // Best-effort local log
                }
            }
        }

        fun loadLogs(context: Context): List<Map<String, Any?>> {
            synchronized(logLock) {
                return try {
                    val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    val raw = prefs.getString(KEY_BLOCKED_LOGS_JSON, "[]") ?: "[]"
                    val arr = JSONArray(raw)
                    val out = mutableListOf<Map<String, Any?>>()
                    for (i in 0 until arr.length()) {
                        val obj = arr.optJSONObject(i) ?: continue
                        val wasBlocked = obj.optBoolean("wasBlocked", true)
                        val callType = obj.optString("callType", "").ifEmpty {
                            if (wasBlocked) "blocked" else "incoming"
                        }
                        val contactName = obj.optString("contactName", "").trim().ifEmpty { null }
                        out.add(
                            mapOf(
                                "id" to obj.optString("id"),
                                "number" to obj.optString("number"),
                                "reason" to obj.optString("reason"),
                                "timestamp" to obj.optLong("timestamp"),
                                "wasBlocked" to wasBlocked,
                                "contactName" to contactName,
                                "callType" to callType,
                                "durationSeconds" to obj.optInt("durationSeconds", 0),
                                "source" to obj.optString("source", "call_screening")
                            )
                        )
                    }
                    out
                } catch (_: Exception) {
                    emptyList()
                }
            }
        }

        fun clearLogs(context: Context): Boolean {
            synchronized(logLock) {
                return try {
                    val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                    prefs.edit()
                        .putString(KEY_BLOCKED_LOGS_JSON, "[]")
                        .apply()
                    true
                } catch (_: Exception) {
                    false
                }
            }
        }
    }

    override fun onScreenCall(callDetails: Call.Details) {
        val rawNumber = callDetails.handle?.schemeSpecificPart?.trim().orEmpty()

        // Log outgoing calls for unified CallBlock history — NEVER block or silence them.
        if (callDetails.callDirection == Call.Details.DIRECTION_OUTGOING) {
            appendLog(
                context = applicationContext,
                number = rawNumber,
                reason = "Outgoing call",
                wasBlocked = false,
                callType = "outgoing"
            )
            respondToCall(callDetails, CallResponse.Builder().build())
            return
        }

        if (callDetails.callDirection != Call.Details.DIRECTION_INCOMING) {
            respondToCall(callDetails, CallResponse.Builder().build())
            return
        }

        val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
        val isPresentationAllowed =
            callDetails.handlePresentation == TelecomManager.PRESENTATION_ALLOWED
        val loggedNumber = if (isPresentationAllowed) rawNumber else ""
        val rawDigits = if (isPresentationAllowed) rawNumber.replace(Regex("[^0-9]"), "") else ""
        val rawDigitsNo00 = if (rawDigits.startsWith("00") && rawDigits.length > 2) {
            rawDigits.substring(2)
        } else {
            rawDigits
        }
        val normalized = if (isPresentationAllowed) normalizeDigits(rawNumber) else ""
        val phAs63 = if (normalized.startsWith("0") && normalized.length >= 9) {
            "63${normalized.substring(1)}"
        } else {
            ""
        }
        val isHiddenOrUnknown = !isPresentationAllowed || normalized.isEmpty()

        // Approved List ALWAYS overrides every block rule — NEVER block or silence.
        val approved = prefs.getStringSet(KEY_APPROVED_NUMBERS, emptySet()).orEmpty()
        if (!isHiddenOrUnknown && approved.contains(normalized)) {
            appendLog(
                context = applicationContext,
                number = loggedNumber,
                reason = "Allowed · Approved list",
                wasBlocked = false,
                callType = "incoming"
            )
            respondToCall(callDetails, CallResponse.Builder().build())
            return
        }

        val blockBlocklist = prefs.getBoolean(KEY_BLOCK_LIST_ENABLED, true)
        val blockUnknown = prefs.getBoolean(KEY_BLOCK_UNKNOWN, false)
        val blockScamCountries = prefs.getBoolean(KEY_BLOCK_SCAM_COUNTRIES, false)
        val blockIntl = prefs.getBoolean(KEY_BLOCK_INTL, false)
        val blocked = prefs.getStringSet(KEY_BLOCKED_NUMBERS, emptySet()).orEmpty()
        val blockedPrefixes = prefs.getStringSet(KEY_BLOCKED_PREFIXES, emptySet()).orEmpty()

        val compactRaw = rawNumber.replace(Regex("[\\s\\-()]"), "")
        val isScamCountry = !isHiddenOrUnknown && matchesHighRiskScamCountry(compactRaw)
        val isInternational = !isHiddenOrUnknown && (
            (compactRaw.startsWith("+") && !compactRaw.startsWith("+63")) ||
                (compactRaw.startsWith("00") && !compactRaw.startsWith("0063") && compactRaw.length > 2)
            )

        val matchedPrefix = if (blockBlocklist && !isHiddenOrUnknown && blockedPrefixes.isNotEmpty()) {
            blockedPrefixes.firstOrNull { prefix ->
                prefix.isNotEmpty() && (
                    normalized.startsWith(prefix) ||
                        rawDigits.startsWith(prefix) ||
                        rawDigitsNo00.startsWith(prefix) ||
                        (phAs63.isNotEmpty() && phAs63.startsWith(prefix))
                    )
            }
        } else {
            null
        }

        var shouldBlock = false
        var reason = ""

        if (blockBlocklist && !isHiddenOrUnknown && blocked.contains(normalized)) {
            shouldBlock = true
            reason = "Matched your Blocklist"
        } else if (matchedPrefix != null) {
            shouldBlock = true
            reason = "Matched blocked prefix ${matchedPrefix}*"
        } else if (blockUnknown && isHiddenOrUnknown) {
            shouldBlock = true
            reason = "Hidden or unknown caller ID"
        } else if (blockScamCountries && isScamCountry) {
            shouldBlock = true
            reason = "High-risk scam country prefix"
        } else if (blockIntl && isInternational) {
            shouldBlock = true
            reason = "International prefix blocked"
        }

        if (shouldBlock) {
            appendLog(
                context = applicationContext,
                number = loggedNumber,
                reason = reason,
                wasBlocked = true,
                callType = "blocked"
            )
            val response = CallResponse.Builder()
                .setDisallowCall(true)
                .setRejectCall(true)
                .setSilenceCall(true)
                .setSkipCallLog(false)
                .setSkipNotification(true)
                .build()
            respondToCall(callDetails, response)
        } else {
            appendLog(
                context = applicationContext,
                number = loggedNumber,
                reason = "Allowed · Screened",
                wasBlocked = false,
                callType = "incoming"
            )
            respondToCall(callDetails, CallResponse.Builder().build())
        }
    }
}
