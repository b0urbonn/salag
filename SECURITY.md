# Security Policy — Guardia

## Reporting a Vulnerability or Detection Bypass

If you discover a security vulnerability, privacy leak, permission regression, crash on malformed SMS/URL/image input, or a high-impact scam detection bypass in **Guardia** *(formerly Salag, package `ph.pixel6.hinto_muna`)*, please report it privately by email instead of opening a public issue:

- **Contact:** `infotech.dale03@gmail.com`

Please include:

- Guardia version and flavor (from Settings or `pubspec.yaml`, e.g., `1.5.0+17 (play)` or `1.5.0+17 (direct)`)
- Android version and device model
- Clear reproduction steps or a minimal proof of concept
- For scam detection bypasses, an **anonymized** sample text (redact all real names, mobile numbers, OTPs, and account numbers)

For routine new Philippine or international scam texts that do not involve an application security bug, use the public [Report a New PH Scam Pattern](.github/ISSUE_TEMPLATE/scam_pattern.md) issue template.

## Offline-First Security Model

Guardia is engineered so core protection operates **100% offline** with **zero Guardia backend servers**, **zero accounts**, **zero ads**, and **zero telemetry**:

- **100% Offline Core Protection:** Text Scam Check (Rules v2.1.0 — 24 weighted rules, 110 official domains, 75 brands), Phone Adware & Auto-Install Cleaner (`OemAdwareScanner.kt`), Link X-Ray, Protected Default SMS (`ROLE_SMS`), Offline CallBlock v2 (`ROLE_CALL_SCREENING`, `<1 ms` local screening, zero fake logs), Video Call Deepfake Guard & opt-in Floating Deepfake & Quick-Scan Bubble (`CallGuardService`, `GuardiaBubbleService`, `GuardiaProjectionConsentActivity`), 10-scenario Emergency Rescue Kit, 20 PH Playbooks / 34 Spotter drills, and Zero-PII Warning Cards never open a network connection.
- **Floating Deepfake & Quick-Scan Bubble Security Boundary (`GuardiaBubbleService` + `GuardiaProjectionConsentActivity`):** Opt-in draggable edge-snapping overlay (`SYSTEM_ALERT_WINDOW` + `FOREGROUND_SERVICE_SPECIAL_USE`, `START_NOT_STICKY`) that stays **OFF by default** and is enabled only after an explicit prominent in-app privacy disclosure (`BubbleDisclosureDialog`) before Android opens "Appear on top" settings. Displays a persistent **`"Guardia Floating Bubble"`** foreground notification with **`Hide bubble` / `Show bubble`** and **`Stop`** actions.
  - **Anti-Tapjacking & Non-Intercepting Overlay:** The bubble is `WRAP_CONTENT` around itself; expanded menus and read-only result cards use `FLAG_NOT_FOCUSABLE | FLAG_NOT_TOUCH_MODAL | FLAG_WATCH_OUTSIDE_TOUCH` (zero full-screen transparent touch blockers, zero tapjacking or focus hijacking, API 24–25 overlay compatibility, and zero window leaks).
  - **Per-Session `MediaProjection` Consent & Clean-Capture Gate:** `"Start detection"` launches translucent `GuardiaProjectionConsentActivity` (without `noHistory` so Android 14–16 partial screen sharing succeeds) which **never bypasses** Android's native per-session `MediaProjection` consent dialog and enforces the synced 10/day free Deepfake quota (`refreshDeepfakeQuota`). The bubble hides temporarily during clean-capture frames so it never obstructs inference crops.
  - **Paste-Only Offline `Scan check`:** Clipboard is read **strictly** on an explicit user `Paste` tap inside `Scan check`, capped at **8,000 characters**, and scored 100% offline via `ScamAnalyzer`. Performs **zero background clipboard reads, zero content reading from other apps, zero `AccessibilityService`, zero ads, zero background capture, and zero network transmission**.
- **Upgraded Web Guard Local DNS-Only `VpnService` Boundary (`GuardiaWebGuardVpnService` + `WebGuardRulePacks.kt`):** Routes **only** local DNS packets (`10.111.222.2/32`) to an on-device TUN loopback using an `O(labels)` suffix-walk HashSet matcher (`~4.4 µs/query` across up to 28,432 rules), returning `0.0.0.0` / `::` 60s TTL fail-fast sinkhole answers with debounced counter flushes. Supports the **OEM Auto-Installer & Bloatware Shield** (`141` roots), **Pop-Up Adware & Malvertising Shield** (`219` roots), Illegal Gambling & Scatter, Scam & Burner DGA/TLD (all **110 official PH domains & PH payment gateways** always exempt), Focus/Distraction packs, custom domains (`*.domain`), Allowlist, Quick Pause (`5m`/`15m` + notification `Pause 10m`/`Resume`), Live DNS & Android Private DNS bypass Self-Test, and vendor attribution tags + 1-tap `Allow` inside the local Blocked Log. Non-DNS traffic never enters the TUN interface. Operates with **zero remote VPN servers**, **zero traffic logging**, **zero browsing data uploaded**, and **zero `AccessibilityService`** — gated behind a prominent in-app privacy disclosure, Android's system VPN consent prompt, and an ongoing `FOREGROUND_SERVICE_SPECIAL_USE` notification with 1-tap Stop.
- **Dual-Flavor Compile-Time Isolation (`play` vs `direct`):** Guardia enforces strict Gradle flavor boundaries (`flavorDimensions += "distribution"`):
  - **`play` flavor (`app-play-release.aab` / `app-arm64-v8a-play-release.apk`):** Physically excludes `QUERY_ALL_PACKAGES`, `REQUEST_DELETE_PACKAGES`, `READ_CALL_LOG`, `GET_ACCOUNTS`, `ads_full.txt`, and online Web Guard filterlists (`BuildConfig.ENABLE_FULL_ADBLOCK = false`, `BuildConfig.ENABLE_GHOST_APK_SCAN = false`, `BuildConfig.ENABLE_FULL_CALL_LOG = false`; enforced by `android/app/src/play/AndroidManifest.xml` + R8 tree-shaking). Phone Adware & Auto-Install Cleaner uses Play-safe explicit `<queries><package>` entries in `android/app/src/main/AndroidManifest.xml` to inspect ~44 known OEM auto-installers/system ad daemons & common browsers with zero general ad-network blocking and zero broad package enumeration. Includes `com.android.vending.BILLING` for the optional one-time **Guardia Lifetime** in-app purchase (`guardia_lifetime_unlock`).
  - **`direct` flavor (`app-arm64-v8a-direct-release.apk`, GitHub / website APK only):** Adds `android/app/src/direct/assets/web_guard/ads_full.txt` (**28,134** balanced Website & In-App Ad/Tracker roots from MIT StevenBlack/hosts + anudeepND/blacklist), zero-server HTTPS online filterlist subscriptions (SSRF-hardened with manual redirect checks & 16 MB hard cap), and `android/app/src/direct/AndroidManifest.xml` (`QUERY_ALL_PACKAGES` & `REQUEST_DELETE_PACKAGES` for local Deep Ghost APK detection, plus optional `READ_CALL_LOG` for Unified Call History merge). Installed-app metadata, call logs, and DNS queries **never leave the device** in either flavor.
- **Strict HTTPS-Only Optional Network Endpoints:** `android.permission.INTERNET` is declared solely for strictly optional, user-initiated flows:
  1. **Google Play Billing (`com.android.vending.BILLING`, `play` flavor):** Used only when the user purchases or restores the optional one-time **Guardia Lifetime** unlock (`guardia_lifetime_unlock`). Payment details stay solely with Google Play.
  2. **On-Device `.litertlm` Model Downloads (`https://huggingface.co`):** Triggered only when the user manually downloads an open-weight LiteRT-LM brain (Qwen 2.5 1.5B, Gemma 3 1B, Gemma 4 E2B/E4B Vision). Once downloaded, inference executes 100% offline via `com.google.ai.edge.litertlm:litertlm-android:0.21.0` (`GuardiaLlmEngine.kt`) with per-brain resident RAM tracking (`llmGetLoadedModelPath`) and explicit user `Load to RAM` / `Unload from RAM` controls.
  3. **Opt-In BYOK Cloud Gemini AI (`https://generativelanguage.googleapis.com`):** Disabled by default and gated behind **both** a user-supplied Gemini API key and an explicit privacy consent toggle. Requests travel directly from the device to Google's Gemini REST API with zero Guardia proxy in between.
  4. **Direct-Only Web Guard Online Filterlists (`direct` flavor only):** User-enabled HTTPS fetches of community DNS blocklists (HaGeZi, AdGuard DNS, OISD, StevenBlack, or user-added public `https://` URLs) with SSRF/private-IP/redirect validation and a 16 MB download cap.
- **BYOK `x-goog-api-key` Header Hygiene:** In `lib/core/ai/gemini_cloud_client.dart`, the user's Gemini API key is passed exclusively via the `x-goog-api-key` HTTP request header — never in URL query strings, never written to debug logs, and never echoed back in error messages.
- **No Cloud or Device-to-Device Backup Leakage:** `android:allowBackup="false"` and `android:dataExtractionRules="@xml/data_extraction_rules"` disable both Google Drive Auto Backup and Android 12+ device-to-device (D2D) transfers so local SMS scan history, Web Guard lists/blocked log, CallBlock rules, chat history, and optional keys/tokens are never silently backed up or copied off the device.
- **Zero `READ_CALL_LOG` Permission on Google Play:** On `play`, Offline CallBlock v2 uses Android's `CallScreeningService` (`ROLE_CALL_SCREENING`, API 29+) without requesting `READ_CALL_LOG`, `WRITE_CALL_LOG`, or `PROCESS_OUTGOING_CALLS` (physically stripped via `src/play/AndroidManifest.xml`). Only the separate sideloadable `direct` APK declares optional `READ_CALL_LOG` for opt-in local call-history merging.
- **Scoped Zero-PII Warning Card Sharing:** Generated Warning Card PNGs strip raw message text, sender numbers, and contact names, and are shared only through Android `FileProvider` with temporary read URI grants.
- **AI-Generated Content Safeguards:** Every AI assistant bubble shows its exact provenance (`Offline`, `On-Device`, or `Cloud · Gemini`) and includes a Play-compliant in-app **Flag AI** feedback + optional user-initiated email handoff control.
- **Explicit External Browser Handoff:** Actions such as **Check on VirusTotal** or opening official directory links invoke `Intent.ACTION_VIEW` for `https://` URLs only when tapped by the user.

## Independently Auditing Release APKs (Permission & Flavor Allowlist)

Anyone can inspect the exact merged permissions and bundled assets of a compiled Guardia release APK with Android SDK `aapt2`:

```bash
# Audit Play flavor APK
aapt2 dump permissions build/app/outputs/flutter-apk/app-arm64-v8a-play-release.apk

# Audit Direct flavor APK
aapt2 dump permissions build/app/outputs/flutter-apk/app-arm64-v8a-direct-release.apk
```

Automated **allowlist** verification for BOTH `play` (default, strict zero `QUERY_ALL_PACKAGES`, zero `REQUEST_DELETE_PACKAGES`, zero `ads_full.txt`) and `direct` (`--direct` flag adds only `QUERY_ALL_PACKAGES` and `REQUEST_DELETE_PACKAGES`):

```bash
#!/usr/bin/env bash
set -euo pipefail

FLAVOR="play"
if [ "${1:-}" = "--direct" ]; then
  FLAVOR="direct"
  shift
fi

DEFAULT_APK="build/app/outputs/flutter-apk/app-arm64-v8a-${FLAVOR}-release.apk"
APK="${1:-$DEFAULT_APK}"

ALLOWED_PERMISSIONS=(
  "android.permission.INTERNET"
  "android.permission.ACCESS_NETWORK_STATE"
  "android.permission.READ_SMS"
  "android.permission.RECEIVE_SMS"
  "android.permission.SEND_SMS"
  "android.permission.RECEIVE_MMS"
  "android.permission.POST_NOTIFICATIONS"
  "android.permission.READ_CONTACTS"
  "android.permission.FOREGROUND_SERVICE"
  "android.permission.FOREGROUND_SERVICE_MEDIA_PROJECTION"
  "android.permission.FOREGROUND_SERVICE_SPECIAL_USE"
  "android.permission.SYSTEM_ALERT_WINDOW"
  "com.android.vending.BILLING"
  "ph.pixel6.hinto_muna.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"
)

if [ "$FLAVOR" = "direct" ]; then
  ALLOWED_PERMISSIONS+=(
    "android.permission.QUERY_ALL_PACKAGES"
    "android.permission.REQUEST_DELETE_PACKAGES"
    "android.permission.READ_CALL_LOG"
  )
fi

# Note: BIND_VPN_SERVICE (GuardiaWebGuardVpnService) and BIND_SCREENING_SERVICE
# (GuardiaCallScreeningService) are service-level android:permission attributes
# enforced by Android on system binding — not <uses-permission> declarations.
# BIND_ACCESSIBILITY_SERVICE is NEVER declared in any flavor.

FOUND="$(aapt2 dump permissions "$APK" | sed -n "s/^uses-permission: name='\([^']*\)'.*/\1/p" | sort -u)"

unexpected=0
while IFS= read -r perm; do
  [ -z "$perm" ] && continue
  allowed=0
  for ok in "${ALLOWED_PERMISSIONS[@]}"; do
    if [ "$perm" = "$ok" ]; then
      allowed=1
      break
    fi
  done
  if [ "$allowed" -eq 0 ]; then
    echo "FAIL: Unauthorized permission found in ${FLAVOR} APK: $perm"
    unexpected=1
  fi
done <<< "$FOUND"

if [ "$FLAVOR" = "play" ]; then
  if unzip -l "$APK" | grep -q "assets/web_guard/ads_full.txt"; then
    echo "FAIL: Direct-only ads_full.txt leaked into play flavor APK!"
    unexpected=1
  fi
fi

if [ "$unexpected" -ne 0 ]; then
  exit 1
fi

echo "PASS: ${FLAVOR} APK matches Guardia v1.5.0 strict permission & asset allowlist (play: zero READ_CALL_LOG, QUERY_ALL_PACKAGES, REQUEST_DELETE_PACKAGES, GET_ACCOUNTS, location, mic, camera, AccessibilityService, or AD_ID)."
```

## Scope & Honest Disclaimer

Guardia is an **automated second opinion**, not a 100% guarantee of safety or legitimacy.

- Novel phishing domains, hijacked legitimate accounts, social-engineering chats without known cues, spoofed caller IDs, or subtle deepfake calls can score **Low Risk** or **Natural** (false negatives).
- Legitimate messages containing shortened links or urgent wording, or low-light/compressed video frames, can occasionally trigger warnings (false positives).
- Generative AI explanations (whether On-Device LiteRT-LM or optional BYOK Cloud Gemini) can make mistakes; use the in-app **Flag AI** button if an AI response looks wrong.
- Never rely solely on an automated score before sending money, sharing an OTP/MPIN, or entering credentials. Always verify directly inside the official bank, e-wallet, courier, or government app, or call a trusted hotline you already know.

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
