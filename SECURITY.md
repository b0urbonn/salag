# Security Policy — Guardia

## Reporting a Vulnerability or Detection Bypass

If you discover a security vulnerability, privacy leak, permission regression, crash on malformed SMS/URL/image input, or a high-impact scam detection bypass in **Guardia** *(formerly Salag, package `ph.pixel6.hinto_muna`)*, please report it privately by email instead of opening a public issue:

- **Contact:** `infotech.dale03@gmail.com`

Please include:

- Guardia version (from Settings or `pubspec.yaml`, e.g., `1.2.0+11`)
- Android version and device model
- Clear reproduction steps or a minimal proof of concept
- For scam detection bypasses, an **anonymized** sample text (redact all real names, mobile numbers, OTPs, and account numbers)

For routine new Philippine or international scam texts that do not involve an application security bug, use the public [Report a New PH Scam Pattern](.github/ISSUE_TEMPLATE/scam_pattern.md) issue template.

## Offline-First Security Model

Guardia is engineered so core protection operates **100% offline** with **zero Guardia backend servers**, **zero accounts**, **zero ads**, and **zero telemetry**:

- **100% Offline Core Protection:** Text Scam Check (Rules v2.1.0 — 24 weighted rules, 110 official domains, 75 brands), Link X-Ray, Protected Default SMS (`ROLE_SMS`), Offline CallBlock v2 (`ROLE_CALL_SCREENING`, `<1 ms` local screening, zero fake logs), Video Call Deepfake Guard (`CallGuardService`), 10-scenario Emergency Rescue Kit, 20 PH Playbooks / 34 Spotter drills, and Zero-PII Warning Cards never open a network connection.
- **Web Guard Local DNS-Only `VpnService` Boundary (`GuardiaWebGuardVpnService`):** Routes **only** local DNS packets (`10.111.222.2/32`) to an on-device TUN loopback to sinkhole custom domains (`*.domain`), Illegal Gambling & Scatter, Scam & Burner DGA/TLD (110 official PH domains always exempt), and Focus/Distraction packs. Non-DNS traffic never enters the TUN interface. Operates with **zero remote VPN servers**, **zero traffic logging**, **zero browsing data uploaded**, **zero ad manipulation**, and **zero `AccessibilityService`** — gated behind a prominent in-app privacy disclosure, Android's system VPN consent prompt, and an ongoing `FOREGROUND_SERVICE_SPECIAL_USE` notification with 1-tap Stop.
- **Strict HTTPS-Only Optional AI Endpoints:** `android.permission.INTERNET` is declared solely for two strictly optional, user-initiated HTTPS/TLS flows:
  1. **On-Device `.litertlm` Model Downloads (`https://huggingface.co`):** Triggered only when the user manually downloads an open-weight LiteRT-LM brain (Qwen 2.5 1.5B, Gemma 3 1B, Gemma 4 E2B/E4B Vision). Once downloaded, inference executes 100% offline via `com.google.ai.edge.litertlm:litertlm-android:0.21.0`.
  2. **Opt-In BYOK Cloud Gemini AI (`https://generativelanguage.googleapis.com`):** Disabled by default and gated behind **both** a user-supplied Gemini API key and an explicit privacy consent toggle. Requests travel directly from the device to Google's Gemini REST API with zero Guardia proxy in between.
- **BYOK `x-goog-api-key` Header Hygiene:** In `lib/core/ai/gemini_cloud_client.dart`, the user's Gemini API key is passed exclusively via the `x-goog-api-key` HTTP request header — never in URL query strings, never written to debug logs, and never echoed back in error messages.
- **No Cloud or Device-to-Device Backup Leakage:** `android:allowBackup="false"` and `android:dataExtractionRules="@xml/data_extraction_rules"` disable both Google Drive Auto Backup and Android 12+ device-to-device (D2D) transfers so local SMS scan history, Web Guard lists/blocked log, CallBlock rules, chat history, and optional keys/tokens are never silently backed up or copied off the device.
- **Zero `READ_CALL_LOG` Permission:** Offline CallBlock v2 uses Android's `CallScreeningService` (`ROLE_CALL_SCREENING`, API 29+) without requesting `READ_CALL_LOG`, `WRITE_CALL_LOG`, or `PROCESS_OUTGOING_CALLS`.
- **Scoped Zero-PII Warning Card Sharing:** Generated Warning Card PNGs strip raw message text, sender numbers, and contact names, and are shared only through Android `FileProvider` with temporary read URI grants.
- **AI-Generated Content Safeguards:** Every AI assistant bubble shows its exact provenance (`Offline`, `On-Device`, or `Cloud · Gemini`) and includes a Play-compliant in-app **Flag AI** feedback + optional user-initiated email handoff control.
- **Explicit External Browser Handoff:** Actions such as **Check on VirusTotal** or opening official directory links invoke `Intent.ACTION_VIEW` for `https://` URLs only when tapped by the user.

## Independently Auditing the Release APK (Permission Allowlist)

Anyone can inspect the exact merged permissions of a compiled Guardia release APK with Android SDK `aapt2`:

```bash
aapt2 dump permissions build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

Automated **allowlist** verification (exits non-zero if any unauthorized permission — such as `READ_CALL_LOG`, `ACCESS_FINE_LOCATION`, `RECORD_AUDIO`, `CAMERA`, `QUERY_ALL_PACKAGES`, or `AD_ID` — enters the release APK):

```bash
#!/usr/bin/env bash
set -euo pipefail

APK="${1:-build/app/outputs/flutter-apk/app-arm64-v8a-release.apk}"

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
  "ph.pixel6.hinto_muna.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"
)

# Note: BIND_VPN_SERVICE (GuardiaWebGuardVpnService) and BIND_SCREENING_SERVICE
# (GuardiaCallScreeningService) are service-level android:permission attributes
# enforced by Android on system binding — not <uses-permission> declarations.
# BIND_ACCESSIBILITY_SERVICE is NEVER declared.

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
    echo "FAIL: Unauthorized permission found in release APK: $perm"
    unexpected=1
  fi
done <<< "$FOUND"

if [ "$unexpected" -ne 0 ]; then
  exit 1
fi

echo "PASS: Release APK matches Guardia's strict permission allowlist (zero READ_CALL_LOG, location, mic, camera, AccessibilityService, or ad ID)."
```

## Scope & Honest Disclaimer

Guardia is an **automated second opinion**, not a 100% guarantee of safety or legitimacy.

- Novel phishing domains, hijacked legitimate accounts, social-engineering chats without known cues, spoofed caller IDs, or subtle deepfake calls can score **Low Risk** or **Natural** (false negatives).
- Legitimate messages containing shortened links or urgent wording, or low-light/compressed video frames, can occasionally trigger warnings (false positives).
- Generative AI explanations (whether On-Device LiteRT-LM or optional BYOK Cloud Gemini) can make mistakes; use the in-app **Flag / Report** button if an AI response looks wrong.
- Never rely solely on an automated score before sending money, sharing an OTP/MPIN, or entering credentials. Always verify directly inside the official bank, e-wallet, courier, or government app, or call a trusted hotline you already know.

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
