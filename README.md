# Guardia

> **Deflect scams before they land.** *(Formerly Salag)*
> *Salagin ang scam bago mag-click, bago magbayad.*

![Guardia — Offline-First Android Scam Shield, AI Checker, Default SMS, CallBlock & Video Call Deepfake Guard](docs/screenshots/guardia_showcase_banner.png)

Open-source, offline-first Android security suite built in Flutter and Kotlin: **Unified Scam Check & AI Engine (Rules v2.1.0)**, **NEW Web Guard Local DNS-Only URL Blocker (`VpnService`)**, **Protected Default SMS Shield (`ROLE_SMS`)**, **Offline CallBlock v2 (`ROLE_CALL_SCREENING`)**, and **Live Video Call Deepfake Guard**. Designed with a Carbon Minimal Black & White visual system (`#F6F5F2` warm stone, `#121316` matte carbon, `#09090B` OLED dark) and Crimson Guard Dog mark (`#D91E2A`).

Core protection runs **100% locally on-device** with **zero Guardia servers, zero remote VPN servers, zero user accounts, zero ads, and zero telemetry**.

- **Official Website:** [salag.vercel.app](https://salag.vercel.app)
- **Privacy Policy:** [salag.vercel.app/privacy](https://salag.vercel.app/privacy)
- **Changelog:** [salag.vercel.app/changelog](https://salag.vercel.app/changelog)
- **Closed Testing (Philippines):** [salag.vercel.app/testers](https://salag.vercel.app/testers)
- **Source Code (MIT):** [github.com/b0urbonn/salag](https://github.com/b0urbonn/salag)

*(Guardia v1.2.0+12 preserves its legacy Android `applicationId` `ph.pixel6.hinto_muna` so existing Salag installs upgrade seamlessly without uninstall conflicts.)*

## Closed Testing on Google Play (Philippines)

Guardia is in **Closed Testing on Google Play (Philippines)**. Google Play requires at least 12 opted-in testers keeping the app installed for 14 days before public release.

1. **Join the Google Group first** (using the Gmail signed in to Google Play on your Android phone): [groups.google.com/g/salag-testers](https://groups.google.com/g/salag-testers)
2. **Opt in and install Guardia:** [play.google.com/apps/testing/ph.pixel6.hinto_muna](https://play.google.com/apps/testing/ph.pixel6.hinto_muna)
3. Try the offline scam scanner, Link X-Ray, CallBlock, Deepfake Guard, and optional Default SMS shield — and keep Guardia installed for at least 14 days.
4. Send feedback or bug reports to `infotech.dale03@gmail.com` or open an issue on [github.com/b0urbonn/salag](https://github.com/b0urbonn/salag/issues).

*(If the opt-in link says "app not available", join the Google Group first with the same Play Store Gmail, wait a few minutes, and retry. Philippines only.)*

## Features (v1.2.0)

Built around a crisp 5-tab navigation bar: **`Home`** · **`Scam Check`** · **`Deepfake`** · **`SMS`** · **`Calls`**, plus a 1-tap **Web Guard** shortcut right on the Home screen.

- **Home Hub**: Central protection status for **Web Guard**, Default SMS Shield, Offline CallBlock v2, Video Call Deepfake Guard, and AI Engine, with quick jump-ins to Scam Check, 10-scenario Emergency Rescue, Learn/Spotter, and Unified History.
- **NEW — Web Guard (On-Device Website & URL Blocker + Home Shortcut)**: Local Android `VpnService` DNS-only sinkhole (`GuardiaWebGuardVpnService`) routing **only** local DNS queries (`10.111.222.2/32`) on-device to block:
  - **Custom domains & subdomains (`*.domain`)** plus an **Allowlist (Exceptions)** for trusted sites.
  - **Illegal Gambling & Scatter Pack** (online casinos, scatter, JILI, e-sabong).
  - **Scam & Burner DGA/TLD Domain Shield** (all **110 official PH domains** always exempt).
  - **Focus / Distraction Pack** (Facebook, TikTok, Instagram, X/Twitter, Reddit, YouTube).
  - Optional **30-second Anti-Impulse Focus Lock** cooldown before turning off or unblocking, **Local Blocked Log** with 1-tap Clear, and an honest **Chrome Secure DNS (DoH) Tip**.
  - **Zero remote VPN server**, zero traffic logging, zero browsing data uploaded, zero `AccessibilityService`, prominent in-app privacy disclosure before first VPN start, and an ongoing foreground notification (`FOREGROUND_SERVICE_SPECIAL_USE`) with 1-tap Stop.
- **Unified Scam Check & Guardia AI Engine (Rules v2.1.0)**: Paste suspicious texts, links, or screenshots — or forward them from Android's Share sheet (`text/plain` or `image/*`) — for instant offline risk scoring in English or Taglish rendered in **clean structured Markdown** (proper headings, bold emphasis, bullet lists, inline defanged domains — zero raw asterisks). Includes context-smart actions: **Full Breakdown** link to Link X-Ray/Warning Card, **1-tap Report Scam** sheet (CICC `1326`, NTC `1682`, copy redacted summary) on flagged scams, and three transparent AI modes:
  1. **Offline Rules (default, zero network):** Deterministic Rules v2.1.0 engine with **24 weighted rules**, **110 official allowlisted domains**, and **75 brand entries** (catching illegal gambling/scatter/JILI/e-sabong spam, offline DGA gibberish burner domains like `h92hk2hek.com` on any TLD, Easytrip/Autosweep RFID & fake eTravel/DFA smishing, predatory OLA cash-loan & debt-shaming blasts, wrong-send/money-mule traps under AFASA RA 12010, and unverified promo/action links).
  2. **On-Device AI (LiteRT-LM):** Optionally download open-weight `.litertlm` brains from Hugging Face (**Gemma 3 1B**, **Qwen 2.5 1.5B**, **Gemma 4 E2B Vision**, **Gemma 4 E4B Vision**) and run private chat + screenshot analysis completely offline.
  3. **Cloud Gemini (optional BYOK):** Bring your own Google Gemini API key (`x-goog-api-key` header only) gated behind an explicit privacy consent toggle.
  Every generative On-Device or Cloud AI reply shows a clear source badge and a Play-compliant in-app **Flag AI** feedback + email handoff control.
- **Video Call Deepfake Guard (`Deepfake` tab)**: On-device deepfake inspection during Messenger, WhatsApp, Viber, or Zoom calls via Android's `MediaProjection` single-app/screen picker, bundled ML Kit Face Detection (`16.1.7`), and a local LiteRT FP16 model (`litertlm-android:0.21.0` / `litert-ynnpack:2.5.0`). Displays an ongoing `"Guardia Call Guard active"` notification, optional draggable floating HUD pill, annotated face-region boxes, and a one-shot screenshot/photo scanner.
- **Protected Default SMS (`SMS` tab)**: Optional full Android Default SMS App (`ROLE_SMS`) with prominent in-app privacy disclosure and immediate cessation when revoked. Includes `<2 ms` offline `SMS_DELIVER` scam warnings (including `.apk` sideloading lures, gambling/scatter blasts, DGA burner domains, and **IMSI-catcher spoofed-thread warning guidance**), two-way texting, multi-select & Select All bulk Delete and Mark Read, safe 1-tap Copy OTP on verified-clean texts, unified `+63`/`09xx` threads, optional local contact name lookup, and unread/scam filters.
- **Offline CallBlock v2 (`Calls` tab)**: Optional Android 10+ Call Screening (`ROLE_CALL_SCREENING`) powered by `GuardiaCallScreeningService`. Screens incoming calls locally in `<1 ms` with Blocklist, **Prefix/Wildcard blocking** (e.g. `0917555*`, `+855*`), Approved List (always overrides), **1-tap High-Risk Scam Country Codes** Smart Block toggle (`+855`, `+95`, `+856`, `+234`, `+881`/`+882` Wangiri & overseas scam hubs), Smart Block (unknown/hidden & international callers), **smarter offline PH caller lookup** (Globe/TM, Smart/TNT, Sun, DITO carriers, `02`/provincial landlines, verified PH hotlines & scam country warnings), and **1-tap Clear Blocked Log** — with **zero `READ_CALL_LOG` permission** and zero fake logs.
- **Expanded Emergency Rescue Kit (10 PH Panic Scenarios)**: Calm step-by-step checklists covering 10 real emergencies — Clicked Link, Shared OTP, Sent Money, Installed APK, **Gave Remote Access (AnyDesk/TeamViewer/Screen-Share)**, **Shared Valid ID/Selfie/KYC**, **Facebook/Messenger Hacked**, **OLA Debt-Shaming / Sextortion**, **Received "Wrong Send" GCash/Bank Money (AFASA RA 12010)**, and **Crypto Wallet Drained / Seed Phrase Compromised** — paired with quick-dial verified PH hotlines (**CICC `1326`**, **NTC `1682`**, **PNP-ACG**, **NBI Cybercrime**, **GCash `2882`**, **Maya**) and copyable incident report templates.
- **Expanded Learn Hub & Scam Spotter**: **20 PH Scam Playbooks** (including IMSI-Catcher Spoofed Threads, AnyDesk Bank Traps, Crypto Drainers, AI Deepfake Calls, FB Marketplace Fake Buyer/Rider, and Fake eTravel/DFA Portals — all with 1-tap sample scans), **7 Golden Rules**, **43 Verified Official PH Institutions** (banks, digital banks, e-commerce, gov portals), and **34 realistic 2026 Real-vs-Scam Spotter drills** with a **Round Length Picker (`10 / 15 / All`)** and **Missed Questions Review**.
- **Zero-PII Warning Cards & Senior Accessibility**: Locally rendered `1080×1350` PNG cards stripping raw message text, sender numbers, and contact names before sharing via scoped `FileProvider`. Includes Big-Text Mode (`Aa+`), 200% font scaling, English/Taglish switching, and 4 Carbon Minimal themes (Light, Warm, OLED Dark, High Contrast).

## Bundled Rules v2.1.0 Coverage

`assets/rules/scam_rules_ph.json` ships offline inside every build:

| Ruleset Section | Count | Coverage |
| :--- | :---: | :--- |
| `official_domains` | **110** | Verified PH banks, e-wallets, telcos, couriers, utilities, government, tollways, and everyday safe allowlist (always exempt in Web Guard Scam Shield) |
| `brand_domains` | **75** | Brand aliases, domain tokens, and official domain mappings (adding Easytrip, Autosweep, MMDA, eTravel, DFA, PhilSys, PAGCOR) |
| `shorteners` | **32** | Common URL shorteners flagged in suspicious contexts |
| `offplatform_redirect_hosts` | **10** | Chat/task-scam redirect hosts (`t.me`, `wa.me`, `invite.viber.com`, etc.) |
| `abused_free_hosts` | **18** | Abused static/tunnel/form hosts (`ngrok.io`, `trycloudflare.com`, `pages.dev`, `workers.dev`, etc.) |
| `suspicious_tlds` | **38** | High-abuse phishing TLDs (`.xyz`, `.top`, `.click`, etc.) |
| `rules` | **24** | Weighted rules including `online_gambling_spam` (illegal online gambling / scatter / JILI / e-sabong SMS spam), `dga_gibberish_domain` (offline DGA heuristics catching `h92hk2hek.com`-style random alphanumeric burner hostnames on ANY TLD including `.com`/`.net` without false-flagging legit sites), Easytrip & Autosweep RFID + fake eTravel/DFA smishing, predatory OLA cash-loan blasts & debt-shaming harassment, GCash/bank "wrong send" refund & money-mule recruitment traps (AFASA RA 12010), unverified promo/action links, IMSI-catcher spoofed-thread warning guidance, `.apk` sideloading lures, AnyDesk/TeamViewer traps, crypto seed drainers, pig butchering, and URL obfuscation |

## Offline-First Privacy & Permissions

Core protection runs 100% offline with zero Guardia servers, zero accounts, zero ads, and zero telemetry.

| Permission / Role | Scope | Purpose |
| :--- | :--- | :--- |
| `android.permission.INTERNET` | Optional AI only | Used **strictly** when you download an optional `.litertlm` brain from Hugging Face (`huggingface.co`) or explicitly opt into BYOK Cloud Gemini (`generativelanguage.googleapis.com`). Never used by SMS, CallBlock, Deepfake Guard, Link X-Ray, or Offline Rules. |
| `READ_SMS`, `RECEIVE_SMS`, `SEND_SMS`, `RECEIVE_MMS` | Default SMS only (`ROLE_SMS`) | Powers the optional Protected Default SMS inbox strictly while Guardia is your active Default SMS App. SMS content never leaves your device. |
| `ROLE_CALL_SCREENING` (`BIND_SCREENING_SERVICE`) | Optional (Android 10+) | Runs `GuardiaCallScreeningService` locally in `<1 ms` for Offline CallBlock v2 (prefix/wildcard rules, High-Risk Scam Country Codes, PH carrier lookup) with **zero `READ_CALL_LOG` permission**. |
| `BIND_VPN_SERVICE` & `FOREGROUND_SERVICE_SPECIAL_USE` | Optional (Web Guard) | Runs `GuardiaWebGuardVpnService` as a local DNS-only sinkhole (`10.111.222.2/32`) for Web Guard with an ongoing notification & 1-tap Stop. Zero remote VPN server, zero traffic logging, zero `AccessibilityService`. |
| `android.permission.POST_NOTIFICATIONS` | Android 13+ alerts | Displays incoming SMS notifications, offline scam alerts, and ongoing Web Guard / `"Guardia Call Guard active"` indicators. |
| `android.permission.READ_CONTACTS` | Optional | Resolves local contact names in SMS conversations strictly on-device. |
| `FOREGROUND_SERVICE` & `FOREGROUND_SERVICE_MEDIA_PROJECTION` | Video Call Guard | Runs `CallGuardService` only while you actively enable Video Call Deepfake Guard. Frames stay in-memory and are never recorded or uploaded. |
| `android.permission.SYSTEM_ALERT_WINDOW` | Optional (Call Guard) | Displays the draggable floating deepfake HUD pill over video calls. AccessibilityService is never used. |

### Binary Hardening & 16 KB ELF Page-Size Guarantee

- `android:allowBackup="false"` and `android:dataExtractionRules="@xml/data_extraction_rules"` disable both Google Drive cloud backup and Android 12+ device-to-device (D2D) transfers.
- `com.google.ai.edge.litertlm:litertlm-android:0.21.0` (transitively shipping `litert-ynnpack:2.5.0` for `DeepfakeDetector.kt`) and `com.google.mlkit:face-detection:16.1.7` ship 16 KB ELF page-aligned 64-bit native libraries (`arm64-v8a` / `x86_64`) compatible with Android 15/16 and Google Play requirements.
- Audit any compiled release APK directly with Android SDK `aapt2` (see [SECURITY.md](SECURITY.md) for the automated permission allowlist check):

```bash
aapt2 dump permissions build/app/outputs/flutter-apk/app-arm64-v8a-release.apk
```

## Build & Test

### Prerequisites

- Flutter stable channel (Dart SDK `^3.11.0`)
- JDK 17 (Temurin or equivalent)
- Android SDK (`compileSdk 36`, `targetSdk 36`, `minSdk 24`)

### Commands

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

### Signed Google Play App Bundle (`.aab`)

```bash
# 1. Configure your local upload keystore (gitignored; never commit key.properties or *.jks)
cp android/key.properties.example android/key.properties

# 2. Build signed release App Bundle
flutter build appbundle --release
# Output: build/app/outputs/bundle/release/app-release.aab
```

## Architecture

```text
salag/ (Guardia v1.2.0+12)
├── assets/
│   ├── brand/                        # Crimson Guard Dog mark, squircle, Play 512 icon & adaptive vectors
│   ├── icons/                        # Local SVG icon set
│   └── rules/
│       └── scam_rules_ph.json        # Bundled Rules v2.1.0 (110 official domains, 75 brands, 24 weighted rules)
├── lib/
│   ├── app.dart                      # App shell, Carbon Minimal 5-tab bar, Share (text/image) & sms: routing
│   ├── core/
│   │   ├── ai/                       # guardia_ai_models, guardia_chat_engine, local_model_manager, gemini_cloud_client
│   │   ├── card/                     # Zero-PII PNG Warning Card renderer
│   │   ├── data/                     # 43 PH official directory, 20 scam playbooks, 7 Golden Rules, 10 rescue kits, 34 Spotter drills, changelog
│   │   ├── l10n/                     # English and Taglish localization strings
│   │   ├── models/                   # Immutable scam, rule, web-guard, call-block, call-guard & settings models
│   │   ├── platform/                 # Android MethodChannel & EventChannel bridge (SMS, Web Guard VPN, CallBlock, Call Guard, LiteRT-LM)
│   │   ├── rules/                    # Dart rule engine (scam_analyzer, url_inspector, link_xray, rule_config)
│   │   └── storage/                  # Local SharedPreferences history, Web Guard, CallBlock & settings persistence
│   ├── screens/                      # Home, Web Guard, Scam Check/AI Chat, AI Engine, Deepfake Call Guard, SMS, CallBlock, Result, History, Learn, Spotter, Emergency Rescue, Settings
│   ├── theme/                        # Carbon Minimal design tokens & 4-theme live palette engine
│   └── widgets/                      # 5-tab floating nav, EngineSelector, ProminentDisclosureDialog, FaceRegionOverlay, Link X-Ray card, risk meter
├── android/app/src/main/
│   ├── AndroidManifest.xml           # ROLE_SMS, ROLE_CALL_SCREENING, Web Guard VpnService + specialUse FGS, MediaProjection FGS, optional INTERNET, allowBackup=false
│   ├── res/xml/
│   │   ├── data_extraction_rules.xml # Disables cloud backup & Android 12+ D2D transfers
│   │   └── file_paths.xml            # Scoped FileProvider paths for Zero-PII Warning Cards
│   ├── assets/models/
│   │   └── scrollshield_stage1_detector_fp16.tflite # Uncompressed on-device LiteRT FP16 deepfake detector
│   └── kotlin/ph/pixel6/hinto_muna/
│       ├── MainActivity.kt           # Platform bridge, Default SMS gated Telephony/Contacts, Web Guard VPN, CallBlock sync, MediaProjection & FileProvider
│       ├── GuardiaWebGuardVpnService.kt # Local DNS-only VpnService sinkhole (10.111.222.2/32, specialUse FGS, zero remote VPN server)
│       ├── GuardiaLlmEngine.kt       # Native LiteRT-LM (.litertlm) on-device text & vision inference engine
│       ├── GuardiaCallScreeningService.kt # Offline CallBlock v2 (ROLE_CALL_SCREENING, <1 ms, prefix wildcards, scam country codes, zero READ_CALL_LOG)
│       ├── CallGuardService.kt       # Android 14–16 mediaProjection foreground service & floating HUD pill
│       ├── DeepfakeDetector.kt       # LiteRT (litert-ynnpack) + ML Kit face-crop rolling temporal deepfake detector
│       ├── SmsReceiver.kt            # Strict Default SMS (SMS_DELIVER) offline scam evaluator & notifications
│       ├── OfflineScamEvaluator.kt   # Native Kotlin mirror of PH scam rules for background SMS alerts
│       └── MmsAndHeadlessServices.kt # ROLE_SMS MMS receiver and quick-reply service
├── website/                          # Companion static site deployed to Vercel (salag.vercel.app)
├── metadata/android/en-US/           # Audited Google Play Store listing metadata & changelogs
├── docs/                             # Play Store listing, declarations pack, POCO checklist & screenshots
└── test/
    ├── rules_engine_test.dart        # Rules v2.1.0 PH & global scam, DGA burner-domain & false-positive guard tests
    ├── storage_and_card_test.dart    # Local persistence and Warning Card PII isolation tests
    ├── twists_test.dart              # Link X-Ray, Emergency Rescue, and Spotter tests
    └── widget_test.dart              # 5-tab UI, AI Engine, CallBlock, Prominent Disclosure, SMS, Deepfake & 200% font-scale tests
```

## Contributing & Security

- [Contributing Guide](CONTRIBUTING.md) — adding PH & global scam patterns, updating Rules v2.1.0, syncing the Kotlin evaluator, and running checks.
- [Security Policy](SECURITY.md) — reporting vulnerabilities or bypasses, BYOK API key hygiene, and permission allowlist auditing.
- [Play Store Listing & Declarations](docs/PLAY_STORE_DECLARATIONS.md) — Data Safety, Default SMS Handler, Web Guard `VpnService` + `specialUse` FGS, `mediaProjection` FGS, Offline CallBlock v2, and AI-Generated Content compliance documentation.
- [License](LICENSE) — released under the MIT License.

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
