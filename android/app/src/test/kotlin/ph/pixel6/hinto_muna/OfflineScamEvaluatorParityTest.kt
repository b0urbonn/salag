package ph.pixel6.hinto_muna

import org.junit.Assert.assertEquals
import org.junit.Assert.assertTrue
import org.junit.Test
import java.io.File

/**
 * Cross-engine golden parity verification ensuring Kotlin `OfflineScamEvaluator`
 * matches Dart `ScamAnalyzer` (`test/rules_engine_test.dart`) on every score and
 * risk tier so Android SMS notifications and in-app Inspect results never disagree.
 */
class OfflineScamEvaluatorParityTest {

    private data class ParityCase(
        val id: String,
        val text: String,
        val expectedScore: Int,
        val expectedLevel: String
    )

    private fun resolveFixtureFile(): File {
        val candidates = listOf(
            File("test/fixtures/scam_parity_cases.json"),
            File("../test/fixtures/scam_parity_cases.json"),
            File("../../test/fixtures/scam_parity_cases.json"),
            File("../../../test/fixtures/scam_parity_cases.json")
        )
        return candidates.firstOrNull { it.exists() && it.isFile }
            ?: error("Could not locate test/fixtures/scam_parity_cases.json from cwd=${File(".").absolutePath}")
    }

    /**
     * Pure-Kotlin JSON parser for the parity fixture (avoids Android `org.json`
     * stub RuntimeExceptions in local JVM unit tests).
     */
    private fun parseParityFixture(raw: String): List<ParityCase> {
        val cases = mutableListOf<ParityCase>()
        val objRegex = Regex("""\{([^{}]*)\}""")
        for (match in objRegex.findAll(raw)) {
            val body = match.groupValues[1]
            val id = extractJsonString(body, "id") ?: continue
            val text = extractJsonString(body, "text") ?: continue
            val expectedScore = extractJsonInt(body, "expectedScore")
                ?: error("Missing expectedScore for $id")
            val expectedLevel = extractJsonString(body, "expectedLevel")
                ?: error("Missing expectedLevel for $id")
            cases.add(ParityCase(id, text, expectedScore, expectedLevel))
        }
        return cases
    }

    private fun extractJsonString(objBody: String, key: String): String? {
        val keyToken = "\"$key\""
        val keyIdx = objBody.indexOf(keyToken)
        if (keyIdx < 0) return null
        val colonIdx = objBody.indexOf(':', keyIdx + keyToken.length)
        if (colonIdx < 0) return null
        val openQuote = objBody.indexOf('"', colonIdx + 1)
        if (openQuote < 0) return null
        val sb = StringBuilder()
        var i = openQuote + 1
        while (i < objBody.length) {
            val ch = objBody[i]
            if (ch == '\\' && i + 1 < objBody.length) {
                val next = objBody[i + 1]
                when (next) {
                    '"' -> { sb.append('"'); i += 2 }
                    '\\' -> { sb.append('\\'); i += 2 }
                    '/' -> { sb.append('/'); i += 2 }
                    'n' -> { sb.append('\n'); i += 2 }
                    'r' -> { sb.append('\r'); i += 2 }
                    't' -> { sb.append('\t'); i += 2 }
                    'u' -> {
                        if (i + 5 < objBody.length) {
                            val code = objBody.substring(i + 2, i + 6).toInt(16)
                            sb.append(code.toChar())
                            i += 6
                        } else {
                            sb.append(next); i += 2
                        }
                    }
                    else -> { sb.append(next); i += 2 }
                }
            } else if (ch == '"') {
                return sb.toString()
            } else {
                sb.append(ch)
                i++
            }
        }
        return null
    }

    private fun extractJsonInt(objBody: String, key: String): Int? {
        val m = Regex(""""${Regex.escape(key)}"\s*:\s*(-?\d+)""").find(objBody) ?: return null
        return m.groupValues[1].toIntOrNull()
    }

    @Test
    fun allParityCasesProduceExpectedScoresAndLevels() {
        val fixture = resolveFixtureFile()
        val raw = fixture.readText()
        val cases = parseParityFixture(raw)
        val idTokenCount = Regex(""""id"\s*:""").findAll(raw).count()
        assertEquals("No parity cases may be silently skipped by parser", idTokenCount, cases.size)
        assertTrue("Expected at least 50 parity cases, found ${cases.size}", cases.size >= 50)

        val mismatches = mutableListOf<String>()
        for (item in cases) {
            val result = OfflineScamEvaluator.evaluate(item.text)
            if (result.score != item.expectedScore || result.level != item.expectedLevel) {
                mismatches.add(
                    "[${item.id}] expected=${item.expectedScore}/${item.expectedLevel}, " +
                        "actual=${result.score}/${result.level} reasons=${result.topReasons} text=\"${item.text}\""
                )
            }
            if (result.score >= 20) {
                assertTrue("Expected topReasons non-empty for flagged case ${item.id}", result.topReasons.isNotEmpty())
            } else if (result.score == 0) {
                assertTrue("Expected topReasons empty for zero-score case ${item.id}", result.topReasons.isEmpty())
            }
        }
        assertEquals(
            "Kotlin OfflineScamEvaluator diverged from Dart ScamAnalyzer:\n${mismatches.joinToString("\n")}",
            emptyList<String>(),
            mismatches
        )
    }

    @Test
    fun emptyAndWhitespaceInputScoresZeroWithNoReasons() {
        for (sample in listOf("", "   ", "\n\t  ")) {
            val res = OfflineScamEvaluator.evaluate(sample)
            assertEquals(0, res.score)
            assertEquals("low", res.level)
            assertTrue(res.topReasons.isEmpty())
        }
    }
}
