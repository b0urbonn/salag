# Guardia — Google Play Store Listing & Launch Pack (v1.5.0+17)

| Metadata Field | Verified Value |
| :--- | :--- |
| **Product Name** | **Guardia** *(formerly Salag)* |
| **Version / Build** | `1.5.0` (`versionCode: 17`, Gradle flavor: **`play`**) |
| **Package ID** | `ph.pixel6.hinto_muna` *(preserved for seamless upgrades)* |
| **SDK Targets** | `targetSdk 36`, `minSdk 24` |
| **Live Website** | `https://salag.vercel.app` |
| **Privacy Policy URL** | `https://salag.vercel.app/privacy` |
| **Terms URL** | `https://salag.vercel.app/terms` |
| **Support URL** | `https://salag.vercel.app/support` |
| **Data Deletion URL** | `https://salag.vercel.app/delete-data` |
| **Closed Testers URL** | `https://salag.vercel.app/testers` |
| **Changelog URL** | `https://salag.vercel.app/changelog` |
| **Open-Source Repo** | `https://github.com/b0urbonn/salag` |
| **Contact Email** | `infotech.dale03@gmail.com` |

---

## 1. Store Listing Copy (Audited Against Google Play Limits)

- **App Name (max 30 chars):** `Guardia: Scam, SMS & Call AI` *(28 chars)*
- **Short Description (max 80 chars):**
  `Offline SMS shield, Web Guard URL blocker, CallBlock, AI & deepfake guard.` *(74 chars)*
- **Primary Category:** Tools *(or Communication — both support Default SMS Apps; Tools reflects Unified Scam Check, Web Guard local DNS URL shield, Phone Adware & Auto-Install Cleaner, Conversational AI Engine, SMS Shield, Offline CallBlock v2, and Video Call Deepfake Guard)*
- **Tags:** Security, Privacy, Messaging, Utilities
- **Content Rating (IARC):** Everyone / PEGI 3 *(Digital purchases = Yes)*
- **Pricing:** Free *(Contains optional one-time in-app purchase: Guardia Lifetime `guardia_lifetime_unlock` at ₱499 PH / localized Google Play pricing; zero ads, zero subscriptions)*

### Full Description & Release Notes

- **Full Description:** Synced 1:1 with [`metadata/android/en-US/full_description.txt`](../metadata/android/en-US/full_description.txt) *(<= 4,000 chars including CRLF)*.
- **Release Notes (`versionCode 17`):** Synced 1:1 with [`metadata/android/en-US/changelogs/17.txt`](../metadata/android/en-US/changelogs/17.txt) *(<= 500 chars including CRLF, Play-only features)*.

> **Play Policy Compliance Note (`play` Flavor — v1.5.0+17):**
> - **Default SMS Handler (`ROLE_SMS`):** Guardia declares `READ_SMS`, `RECEIVE_SMS`, `SEND_SMS`, and `RECEIVE_MMS`, so the Play Store listing prominently leads with the Protected Default SMS Inbox (including offline Rules v2.1.0 alerts — 24 rules, 110 official domains, 75 brands — & IMSI-catcher spoofed-thread warning guidance) as a core feature.
> - **Upgraded Web Guard (`VpnService` + `FOREGROUND_SERVICE_SPECIAL_USE`):** Core user-facing local on-device DNS-only URL shield (Home Screen shortcut) routing ONLY local DNS queries (`10.111.222.2/32`) with an `O(labels)` suffix-walk lookup engine, `0.0.0.0` / `::` 60s TTL fail-fast sinkhole responses, and debounced counter flushes. Includes the Play-safe **OEM Auto-Installer & Bloatware Shield** (`141` roots: Digital Turbine, ironSource AppCloud/Aura, Transsion Palm Store/Aha Games/HiOS/XOS, Xiaomi MSA/Analytics, Oppo/Realme HeyTap, Vivo push), **Pop-Up Adware & Malvertising Shield** (`219` roots: pop-unders, scam redirectors, fake-virus push spam, cryptojackers), Illegal Gambling & Scatter Pack, Scam & Burner DGA/TLD Shield (**110 official PH domains & PH payment gateways always exempt**), Focus Pack, Custom domains (`*.domain`) + Allowlist, **Quick Pause (`5m`/`15m` + notification `Pause 10m`/`Resume`)**, **Live DNS & Android Private DNS bypass Self-Test**, vendor attribution tags & **1-tap `Allow`** inside the local Blocked Log, and optional 30s Anti-Impulse Focus Lock. Contains **zero general ad-network blocking**, **zero remote VPN servers**, **zero traffic logging**, **zero uploaded browsing history**, **zero ad manipulation**, and **zero `AccessibilityService`** — with prominent disclosure before start and an ongoing notification with 1-tap Stop. Documented explicitly in `full_description.txt` and `docs/PLAY_STORE_DECLARATIONS.md` (Sections 5B & 6).
> - **NEW Opt-In Floating Deepfake & Quick-Scan Bubble (`GuardiaBubbleService` — `SYSTEM_ALERT_WINDOW` + `FOREGROUND_SERVICE_SPECIAL_USE`):** Strictly **OFF by default**, enabled only from the redesigned Deepfake tab (`Floating Bubble` card) or `Settings → Configure Protection → Floating Bubble (Deepfake)` after an explicit prominent in-app privacy disclosure (`BubbleDisclosureDialog`) before Android opens overlay settings. Uses `WRAP_CONTENT` around the bubble and `FLAG_NOT_FOCUSABLE | FLAG_NOT_TOUCH_MODAL | FLAG_WATCH_OUTSIDE_TOUCH` on expanded menus (no full-screen transparent touch-blocker, zero tapjacking/focus hijack, API 24–25 compatible), hides temporarily during clean-capture frames so it never obstructs inference crops, displays a persistent `"Guardia Floating Bubble"` notification with `Hide bubble`/`Show bubble` & `Stop`, starts Call Guard via transparent `GuardiaProjectionConsentActivity` (which STILL presents Android's native per-session `MediaProjection` consent dialog and enforces the synced 10/day free quota), and runs offline pasted-text `Scan check` (clipboard read ONLY on explicit `Paste` tap, capped at 8,000 chars, scored locally via `ScamAnalyzer`). Zero content reading from other apps, zero `AccessibilityService`, zero ads, zero background capture. Documented explicitly in `full_description.txt` and `docs/PLAY_STORE_DECLARATIONS.md` (Sections 5A & 5C).
> - **Phone Adware & Auto-Install Cleaner (`<queries><package>`):** Uses Play-safe explicit `<queries><package>` entries in `AndroidManifest.xml` to detect **~44 known OEM auto-installers & system ad daemons** with 1-tap App Info shortcuts, paired with a 3-step **Pop-up (`Display over other apps`) / `Install unknown apps` / Browser Notification Spam** audit and brand-tailored EN/Taglish guides (Xiaomi/Redmi/POCO, Tecno/Infinix/itel, Samsung, Oppo/Realme, Vivo, Generic) + optional no-root ADB reference commands. Physically excludes `QUERY_ALL_PACKAGES` and `REQUEST_DELETE_PACKAGES` from the `play` flavor.
> - **Conversational AI, Per-Brain RAM Controls & Scam Reporting:** Natural human conversation with intent-aware turns (`smallTalk`, `followUp`, `scamScan`, `generalQuestion`), automatic Taglish/English mirroring, de-templated alternating history hygiene, live SSE token streaming, fast Gemini 2.5 config (`thinkingBudget: 0` on chat / `256` on scans), clean structured Markdown, **Full Breakdown** (Link X-Ray/Warning Cards), 1-tap **Report Scam** sheet (CICC `1326`, NTC `1682`, copy redacted summary), per-brain On-Device AI RAM controls (`In RAM` indicator, `Load to RAM` / `Unload from RAM`, swap confirmation dialog), and clear provenance badges + Play-compliant in-app **Flag AI** feedback and email handoff on every generative On-Device LiteRT-LM or opt-in BYOK Cloud Gemini reply.
> - **Offline CallBlock v2 (`ROLE_CALL_SCREENING`):** Screens incoming calls strictly locally on Android 10+ (API 29+) — with prefix/wildcard blocking (`0917555*`, `+855*`), 1-tap High-Risk Scam Country Codes (`+855`, `+95`, `+856`, `+234`, `+881`/`+882`), Approved override, offline PH carrier/landline/hotline lookup, and 1-tap Clear Blocked Log — with **zero `READ_CALL_LOG` permission** and zero fake logs.
> - **Video Call Deepfake Guard (`mediaProjection` FGS):** Redesigned single-tone canvas (`CallGuardScreen` + `FaceRegionOverlay`) with animated sonar-pulse `Start Call Guard` orb, ambient portrait viewfinder, single bold `%` score header, and non-truncating `Face Swap` / `AI Video` / `Latency` metrics. Starts only after explicit user consent via Android's native `MediaProjection` dialog (in-app or via `GuardiaProjectionConsentActivity` from the Floating Bubble) and shows an ongoing `"Guardia Call Guard active"` notification.
> - **Streamlined Settings & Expanded PH Safety Library:** Unified theme canvas Settings (`Offline-first · Rules 2.1.0 · v1.5.0`) with reactive **`Configure Protection`** sheet, refreshed `Guardia Lifetime` card, and `Get in touch` sheet, plus 10 Emergency Rescue panic scenarios (+ NTC `1682` & NBI Cybercrime quick-dial), 20 PH Scam Playbooks (with 1-tap sample scans), 7 Golden Rules, 43 Verified Official PH Institutions, and 34 realistic 2026 Spotter drills (`10 / 15 / All` picker & Missed Questions Review).

---

## 2. Store Graphics & Screenshots Ready for Upload

All assets follow Guardia's Carbon Minimal Black & White visual identity (`#F6F5F2` warm stone, `#121316` matte carbon, `#09090B` OLED dark) with the Crimson Guard Dog mark (`#D91E2A`) and 5-tab bar (`Home`, `Scam Check`, `Deepfake`, `SMS`, `Calls`):

| Asset | File | Spec | Status |
| :--- | :--- | :--- | :--- |
| **App Icon** | `assets/brand/play_store_512.png` | `512×512` 32-bit PNG | Ready |
| **Feature Graphic** | `docs/screenshots/play_store_feature_graphic_1024x500.png` | `1024×500` RGB PNG (no alpha) | Ready |
| **Phone Shot 1** | `docs/screenshots/listing_01_home.png` | `1080×1920` PNG (9:16) — Home Hub | Ready |
| **Phone Shot 2** | `docs/screenshots/listing_02_scam_check_ai.png` | `1080×1920` PNG (9:16) — Conversational Scam Check & AI Chat | Ready |
| **Phone Shot 3** | `docs/screenshots/listing_03_link_xray.png` | `1080×1920` PNG (9:16) — Link X-Ray & Rules v2.1.0 | Ready |
| **Phone Shot 4** | `docs/screenshots/listing_04_deepfake_guard.png` | `1080×1920` PNG (9:16) — Video Call Deepfake Guard | Ready |
| **Phone Shot 5** | `docs/screenshots/listing_05_messages.png` | `1080×1920` PNG (9:16) — Protected Default SMS Inbox | Ready |
| **Phone Shot 6** | `docs/screenshots/listing_06_call_block.png` | `1080×1920` PNG (9:16) — Offline CallBlock v2 (`ROLE_CALL_SCREENING`) | Ready |
| **Phone Shot 7** | `docs/screenshots/listing_07_ai_engine_settings.png` | `1080×1920` PNG (9:16) — Guardia AI Engine & Settings | Ready |
| **Phone Shot 8** | `docs/screenshots/listing_08_web_guard.png` | `1080×1920` PNG (9:16) — Web Guard Local DNS Shield | Ready |
| **Promo Video (Optional)** | `docs/video/salag_launch_16x9.mp4` | 16:9 YouTube unlisted/public (legacy archive) | Optional |

---

## 3. Release Build, Signing & Permission Verification Commands (`play` Flavor)

See [`docs/PLAY_STORE_DECLARATIONS.md`](PLAY_STORE_DECLARATIONS.md) for Play Console Data Safety entries, Default SMS & `mediaProjection` demo video scripts, Web Guard `VpnService` + `specialUse` FGS declarations, Floating Deepfake & Quick-Scan Bubble `specialUse` FGS declarations (Sections 5A, 5B, 5C & 6), Phone Adware Cleaner `<queries>` compliance, Offline CallBlock v2 notes, AI-Generated Content compliance, and 2026–2027 release gates.

```bash
# 1. Generate private upload keystore (keep safely backed up; never commit!)
keytool -genkey -v -keystore ~/guardia-upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias guardia-upload

# 2. Copy template and enter your private passwords (gitignored)
cp android/key.properties.example android/key.properties

# 3. Run static analysis and unit/widget test suite
flutter analyze && flutter test

# 4. Build signed Google Play App Bundle (.aab) — ALWAYS use `--flavor play`
flutter build appbundle --release --flavor play
# Output: build/app/outputs/bundle/playRelease/app-play-release.aab

# 5. Build Play-flavor split release APKs and verify permission allowlist via aapt2
#    (Must contain ZERO QUERY_ALL_PACKAGES, ZERO REQUEST_DELETE_PACKAGES, ZERO READ_CALL_LOG)
flutter build apk --release --flavor play --split-per-abi
aapt2 dump permissions build/app/outputs/flutter-apk/app-arm64-v8a-play-release.apk
```

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
