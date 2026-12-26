# Guardia — Google Play Store Listing & Launch Pack (v1.2.0+12)

| Metadata Field | Verified Value |
| :--- | :--- |
| **Product Name** | **Guardia** *(formerly Salag)* |
| **Version / Build** | `1.2.0` (`versionCode: 11`) |
| **Package ID** | `ph.pixel6.hinto_muna` *(preserved for seamless upgrades)* |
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
- **Primary Category:** Tools *(or Communication — both support Default SMS Apps; Tools reflects Unified Scam Check, Web Guard local URL blocker, AI Engine, SMS Shield, Offline CallBlock v2, and Video Call Deepfake Guard)*
- **Tags:** Security, Privacy, Messaging, Utilities
- **Content Rating (IARC):** Everyone / PEGI 3
- **Pricing:** Free (No ads, No in-app purchases, No subscriptions)

### Full Description & Release Notes

- **Full Description:** Synced 1:1 with [`metadata/android/en-US/full_description.txt`](../metadata/android/en-US/full_description.txt) *(<= 4,000 chars including CRLF)*.
- **Release Notes (`versionCode 11`):** Synced 1:1 with [`metadata/android/en-US/changelogs/11.txt`](../metadata/android/en-US/changelogs/11.txt) *(<= 500 chars including CRLF)*.

> **Play Policy Compliance Note:**
> - **Default SMS Handler (`ROLE_SMS`):** Guardia declares `READ_SMS`, `RECEIVE_SMS`, `SEND_SMS`, and `RECEIVE_MMS`, so the Play Store listing prominently leads with the Protected Default SMS Inbox (including offline Rules v2.1.0 alerts — 24 rules, 110 official domains, 75 brands — & IMSI-catcher spoofed-thread warning guidance) as a core feature.
> - **Web Guard (`VpnService` + `FOREGROUND_SERVICE_SPECIAL_USE`):** Core user-facing local on-device website & URL blocker (Home Screen shortcut) routing ONLY local DNS queries (`10.111.222.2/32`) with zero remote VPN servers, zero traffic logging, zero uploaded browsing history, zero ad manipulation, and zero `AccessibilityService` — with prominent disclosure before start and an ongoing notification with 1-tap Stop. Documented explicitly in `full_description.txt` and `docs/PLAY_STORE_DECLARATIONS.md` (Sections 5B & 6).
> - **Offline CallBlock v2 (`ROLE_CALL_SCREENING`):** Screens incoming calls strictly locally on Android 10+ (API 29+) — with prefix/wildcard blocking (`0917555*`, `+855*`), 1-tap High-Risk Scam Country Codes (`+855`, `+95`, `+856`, `+234`, `+881`/`+882`), Approved override, smarter offline PH carrier/landline/hotline lookup, and 1-tap Clear Blocked Log — with **zero `READ_CALL_LOG` permission** and zero fake logs.
> - **Video Call Deepfake Guard (`mediaProjection` FGS):** Starts only after explicit user consent via Android's `MediaProjection` dialog and shows an ongoing `"Guardia Call Guard active"` notification.
> - **AI-Generated Content Policy & Scam Reporting:** Unified Scam Check renders clean structured Markdown with a **Full Breakdown** link to Link X-Ray/Warning Cards, a 1-tap **Report Scam** sheet (CICC `1326`, NTC `1682`, copy redacted summary) on flagged scams, and clear provenance badges + Play-compliant in-app **Flag AI** feedback and email handoff on every generative On-Device LiteRT-LM or opt-in BYOK Cloud Gemini reply.
> - **Expanded PH Safety Library:** 10 Emergency Rescue panic scenarios (+ NTC `1682` & NBI Cybercrime quick-dial), 20 PH Scam Playbooks (with 1-tap sample scans), 7 Golden Rules, 43 Verified Official PH Institutions, and 34 realistic 2026 Spotter drills (`10 / 15 / All` picker & Missed Questions Review).

---

## 2. Store Graphics & Screenshots Ready for Upload

All assets follow Guardia's Carbon Minimal Black & White visual identity (`#F6F5F2` warm stone, `#121316` matte carbon, `#09090B` OLED dark) with the Crimson Guard Dog mark (`#D91E2A`) and 5-tab bar (`Home`, `Scam Check`, `Deepfake`, `SMS`, `Calls`):

| Asset | File | Spec | Status |
| :--- | :--- | :--- | :--- |
| **App Icon** | `assets/brand/play_store_512.png` | `512×512` 32-bit PNG | Ready |
| **Feature Graphic** | `docs/screenshots/play_store_feature_graphic_1024x500.png` | `1024×500` RGB PNG (no alpha) | Ready |
| **Phone Shot 1** | `docs/screenshots/listing_01_home.png` | `1080×1920` PNG (9:16) — Home Hub | Ready |
| **Phone Shot 2** | `docs/screenshots/listing_02_scam_check_ai.png` | `1080×1920` PNG (9:16) — Unified Scam Check & AI Chat | Ready |
| **Phone Shot 3** | `docs/screenshots/listing_03_link_xray.png` | `1080×1920` PNG (9:16) — Link X-Ray & Rules v2.1.0 | Ready |
| **Phone Shot 4** | `docs/screenshots/listing_04_deepfake_guard.png` | `1080×1920` PNG (9:16) — Video Call Deepfake Guard | Ready |
| **Phone Shot 5** | `docs/screenshots/listing_05_messages.png` | `1080×1920` PNG (9:16) — Protected Default SMS Inbox | Ready |
| **Phone Shot 6** | `docs/screenshots/listing_06_call_block.png` | `1080×1920` PNG (9:16) — Offline CallBlock v2 (`ROLE_CALL_SCREENING`) | Ready |
| **Phone Shot 7** | `docs/screenshots/listing_07_ai_engine_settings.png` | `1080×1920` PNG (9:16) — Guardia AI Engine & Settings | Ready |
| **Promo Video (Optional)** | `docs/video/salag_launch_16x9.mp4` | 16:9 YouTube unlisted/public (legacy archive) | Optional |

---

## 3. Release Build, Signing & Permission Verification Commands

See [`docs/PLAY_STORE_DECLARATIONS.md`](PLAY_STORE_DECLARATIONS.md) for Play Console Data Safety entries, Default SMS & `mediaProjection` demo video scripts, Web Guard `VpnService` + `specialUse` FGS declarations, Offline CallBlock v2 notes, AI-Generated Content compliance, and 2026–2027 release gates.

```bash
# 1. Generate private upload keystore (keep safely backed up; never commit!)
keytool -genkey -v -keystore ~/guardia-upload-keystore.jks \
  -keyalg RSA -keysize 2048 -validity 10000 -alias guardia-upload

# 2. Copy template and enter your private passwords (gitignored)
cp android/key.properties.example android/key.properties

# 3. Run static analysis and unit/widget test suite
flutter analyze && flutter test

# 4. Build signed Google Play App Bundle (.aab)
flutter build appbundle --release
# Output: build/app/outputs/bundle/release/app-release.aab

# 5. Build split release APKs and verify permission allowlist via aapt2
flutter build apk --release --split-per-abi
aapt2 dump permissions build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
