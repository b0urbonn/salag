# Guardia

> **Deflect scams before they land.** *(Formerly Salag)*
> *Salagin ang scam bago mag-click, bago magbayad.*

![Guardia — Offline-First Android Scam Shield, Conversational AI, Web Guard, Phone Adware Cleaner, Default SMS, CallBlock & Deepfake Guard](docs/screenshots/guardia_showcase_banner.png)

Open-source, offline-first Android security suite built in Flutter and Kotlin (**v1.5.0 / build 17**, `targetSdk 36`, `minSdk 24`): **Upgraded Web Guard Local DNS Engine (`VpnService`)**, **Phone Adware & Auto-Install Cleaner**, **Conversational AI & Scam Check Sidebar (Rules v2.1.0 + Per-Brain RAM Controls)**, **Protected Default SMS Shield (`ROLE_SMS`)**, **Offline CallBlock v2 (`ROLE_CALL_SCREENING`)**, **Alerts Hub**, **Redesigned Video Call Deepfake Guard & Opt-In Floating Deepfake & Quick-Scan Bubble**, and optional one-time **Guardia Lifetime** unlock. Designed with a Carbon Minimal Black & White visual system (`#F6F5F2` warm stone, `#121316` matte carbon, `#09090B` OLED dark) and Crimson Guard Dog mark (`#D91E2A`).

Core protection runs **100% locally on-device** with **zero Guardia servers, zero remote VPN servers, zero user accounts, zero ads, and zero telemetry**.

- **Official Website:** [salag.vercel.app](https://salag.vercel.app)
- **Privacy Policy:** [salag.vercel.app/privacy](https://salag.vercel.app/privacy)
- **Changelog:** [salag.vercel.app/changelog](https://salag.vercel.app/changelog)
- **Closed Testing (Philippines):** [salag.vercel.app/testers](https://salag.vercel.app/testers)
- **Source Code (MIT):** [github.com/b0urbonn/salag](https://github.com/b0urbonn/salag)

Guardia is **MIT-licensed open source** and monetized only through an optional one-time **Guardia Lifetime** in-app purchase on Google Play — the source code, offline engine, and Direct APK remain free to inspect, build, and fork.

*(Guardia v1.5.0+17 preserves its legacy Android `applicationId` `ph.pixel6.hinto_muna` so existing Salag and v1.2–v1.4 installs upgrade seamlessly without uninstall conflicts.)*

## Dual-Flavor Editions (`play` vs `direct`) & Guardia Lifetime

Guardia uses a compile-time Gradle `distribution` flavor dimension (`flavorDimensions += "distribution"`) so Google Play builds stay 100% policy-compliant while Direct APK users get optional full-strength ad/tracker blocking, online filterlists, unified call history, and deep ghost-APK scanning:

| Capability | `play` Flavor (Google Play Store) | `direct` Flavor (GitHub / Website APK) |
| :--- | :--- | :--- |
| **Distribution Artifact** | `app-play-release.aab` / `app-arm64-v8a-play-release.apk` | `app-arm64-v8a-direct-release.apk` |
| **Pricing & Unlock** | **Core shields free forever** (incl. 10 free Deepfake scans/day) + optional one-time **Guardia Lifetime** IAP (`guardia_lifetime_unlock`, `₱499` PH / localized Google Play price, zero subscriptions) unlocking unlimited Deepfake Guard, On-Device AI brain downloads, Adware Cleaner & extended history (1,000 scans / 500 calls) | **All features unlocked locally** (no Play Billing dependency on sideloaded APKs) |
| **Web Guard Security Packs** | OEM Auto-Installer & Bloatware Shield (**141** roots) + Pop-Up Adware & Malvertising Shield (**219** roots) + Gambling/Scatter + Scam DGA/TLD + Focus + Custom (`*.domain`) | Everything in `play` **+ 28,134-root balanced Website & In-App Ad/Tracker Blocker** (`ads_full.txt`, MIT StevenBlack/hosts + anudeepND/blacklist) **+ zero-server HTTPS Online Filterlists** (HaGeZi, AdGuard DNS, custom URLs) |
| **Official PH Exemptions** | All **110 official PH domains & PH payment gateways** always exempt | All **110 official PH domains & PH payment gateways** always exempt |
| **Phone Adware & Auto-Install Cleaner** | Play-safe explicit `<queries><package>` inspection of **~44 known OEM auto-installers & system ad daemons**, 1-tap App Info, 3-step audit & brand EN/Taglish guides + optional no-root ADB commands | Everything in `play` **+ Deep Ghost/Blank-Icon Adware APK Scanner** (detects hidden-icon/blank-label overlay adware APKs with 1-tap system uninstall prompts) |
| **CallBlock & Call History** | Offline CallBlock v2 (`ROLE_CALL_SCREENING`) with **zero `READ_CALL_LOG`** | Everything in `play` **+ opt-in Unified Full Call History** (merges device incoming/outgoing/missed calls with screened blocked calls, 15s dedup, via optional `READ_CALL_LOG`) |
| **Package & Call-Log Permissions** | **Zero** `QUERY_ALL_PACKAGES`, **zero** `REQUEST_DELETE_PACKAGES`, **zero** `READ_CALL_LOG`, **zero** `GET_ACCOUNTS`, **zero** `ads_full.txt`, **zero** general ad-network blocking; includes `com.android.vending.BILLING` | Declares `QUERY_ALL_PACKAGES`, `REQUEST_DELETE_PACKAGES` & `READ_CALL_LOG` strictly in `android/app/src/direct/AndroidManifest.xml` (100% local on-device) |

## Closed Testing on Google Play (Philippines)

Guardia (`play` flavor) is in **Closed Testing on Google Play (Philippines)**. Google Play requires at least 12 opted-in testers keeping the app installed for 14 days before public release.

1. **Join the Google Group first** (using the Gmail signed in to Google Play on your Android phone): [groups.google.com/g/salag-testers](https://groups.google.com/g/salag-testers)
2. **Opt in and install Guardia:** [play.google.com/apps/testing/ph.pixel6.hinto_muna](https://play.google.com/apps/testing/ph.pixel6.hinto_muna)
3. Try Web Guard, Phone Adware Cleaner, the conversational AI scam scanner, Link X-Ray, CallBlock, Deepfake Guard, and optional Default SMS shield — and keep Guardia installed for at least 14 days.
4. Send feedback or bug reports to `infotech.dale03@gmail.com` or open an issue on [github.com/b0urbonn/salag](https://github.com/b0urbonn/salag/issues).

*(If the opt-in link says "app not available", join the Google Group first with the same Play Store Gmail, wait a few minutes, and retry. Philippines only.)*

## Features (v1.5.0)

Built around a crisp 5-tab navigation bar: **`Home`** · **`Scam Check`** · **`Deepfake`** · **`SMS`** · **`Calls`**, plus 1-tap **Web Guard** and **Phone Adware Cleaner** shortcuts right on the Home screen.

- **Home Hub**: Central protection status for **Web Guard**, **Phone Adware Cleaner**, Default SMS Shield, Offline CallBlock v2, Video Call Deepfake Guard & Floating Bubble, and AI Engine, with quick jump-ins to Scam Check, 10-scenario Emergency Rescue, Learn/Spotter, and Unified History.
- **NEW — Floating Deepfake & Quick-Scan Bubble (`GuardiaBubbleService` + `GuardiaProjectionConsentActivity`)**:
  - **Opt-In Overlay (`SYSTEM_ALERT_WINDOW` + `FOREGROUND_SERVICE_SPECIAL_USE`, `START_NOT_STICKY`):** Strictly **OFF by default**, gated behind a prominent in-app privacy disclosure (`BubbleDisclosureDialog`) before opening Android's "Appear on top" settings, with a persistent **`"Guardia Floating Bubble"`** notification offering **`Hide bubble` / `Show bubble`** and **`Stop`**.
  - **Draggable Edge-Snapping Toolbar:** **`Start detection` / `Stop detection`** (launches transparent `GuardiaProjectionConsentActivity` without `noHistory` so Android 14–16 partial screen sharing succeeds while STILL presenting Android's native per-session `MediaProjection` consent dialog over the call and enforcing the synced 10/day free Deepfake quota via `refreshDeepfakeQuota`), **`Scan check`** (floating pasted-text scam check reading clipboard **ONLY** on an explicit `Paste` tap, capped at 8,000 chars, scored 100% offline via `ScamAnalyzer`), **`Show alert result`**, **`Open app`**, and **`Hide this button`**.
  - **Play-Policy Hardened:** Non-intercepting menu (`FLAG_NOT_FOCUSABLE | FLAG_NOT_TOUCH_MODAL | FLAG_WATCH_OUTSIDE_TOUCH` — no full-screen touch blocker, zero tapjacking/focus hijack, API 24–25 compatible, zero window leaks), temporarily hides during clean-capture frames so it never obstructs inference crops, reads zero content from other apps, shows zero ads, and performs zero background capture.
- **Redesigned Video Call Deepfake Guard (`CallGuardScreen` + `FaceRegionOverlay`)**: Unified single-tone theme canvas across all 4 Carbon Minimal themes (Light, Warm, OLED Dark, High Contrast), animated sonar-pulse **`Start Call Guard`** orb, ambient portrait framing in the viewfinder, single bold `%` score header, non-truncating **`Face Swap` / `AI Video` / `Latency`** metrics, clean **`Floating Bubble`** card, bundled ML Kit Face Detection (`16.1.7`), local LiteRT FP16 model (`litertlm-android:0.21.0` / `litert-ynnpack:2.5.0`), ongoing `"Guardia Call Guard active"` notification, distinct matched-frame viewer, and one-shot screenshot/photo scanner.
- **Upgraded — Web Guard Local DNS Engine (`GuardiaWebGuardVpnService` + `WebGuardRulePacks.kt`)**: Local Android `VpnService` DNS-only sinkhole routing **only** local DNS queries (`10.111.222.2/32`) on-device — zero remote VPN server:
  - **`O(labels)` suffix-walk HashSet engine**: Matches domains in **`~4.4 µs/query`** across up to **28,432** roots, replies fail-fast with **`0.0.0.0` / `::` (60s TTL)** sinkhole answers, and uses debounced counter flushes for minimal battery overhead.
  - **OEM Auto-Installer & Bloatware Shield (`141` roots, `play` + `direct`)**: Blocks silent auto-installer and OEM ad telemetry endpoints from Digital Turbine, ironSource AppCloud/Aura, Transsion Palm Store/Aha Games/HiOS/XOS, Xiaomi MSA/Analytics, Oppo/Realme HeyTap, and Vivo ad push.
  - **Pop-Up Adware & Malvertising Shield (`219` roots, `play` + `direct`)**: Stops malicious pop-unders, scam redirectors, fake-virus push spam, and browser cryptojackers.
  - **Direct-Only Website & In-App Ad/Tracker Blocker (`28,134` roots, `direct` flavor only)**: Balanced system-wide ad & tracker blocking sourced from MIT-licensed StevenBlack/hosts + anudeepND/blacklist (`src/direct/assets/web_guard/ads_full.txt`, physically excluded from `play` builds).
  - **110 Official PH Domains & PH Payment Gateways Always Exempt**: Guaranteed exemptions across shields so banking, GCash, Maya, telco, courier, and government portals never break.
  - **Gambling, Scam DGA & Focus Packs + Custom Lists**: Illegal Gambling & Scatter Pack, Scam & Burner DGA/TLD Domain Shield, Focus / Distraction Pack (Facebook, TikTok, Instagram, X/Twitter, Reddit, YouTube), custom domains (`*.domain`), Allowlist (Exceptions), and optional **30-second Anti-Impulse Focus Lock**.
  - **Controls & Diagnostics**: **Quick Pause (`5m` / `15m`)** plus persistent notification **`Pause 10m` / `Resume`** & **`Stop`** actions, **Live DNS & Android Private DNS bypass Self-Test**, **vendor attribution tags**, and **1-tap `Allow`** directly inside the local Blocked Log.
  - **Zero remote VPN server**, zero traffic logging, zero browsing data uploaded, zero `AccessibilityService`, prominent in-app privacy disclosure before first VPN start, and ongoing foreground notification (`FOREGROUND_SERVICE_SPECIAL_USE`).
- **Phone Adware & Auto-Install Cleaner (`OemAdwareScanner.kt` + `PhoneAdwareGuardScreen`)**:
  - **Play-Safe OEM Inspector (`play` + `direct`)**: Uses explicit `<queries><package>` entries (zero `QUERY_ALL_PACKAGES`) to detect **~44 known OEM auto-installers & system ad daemons** with **1-tap App Info shortcuts** so users can disable or revoke bloatware safely.
  - **3-Step Adware Hardening Audit**: Guided checks for **Pop-up (`Display over other apps`)**, **`Install unknown apps`**, and **Browser Notification Spam** across installed Android browsers.
  - **Brand-Tailored EN/Taglish Ad-Kill Playbooks**: Step-by-step walkthroughs for **Xiaomi/Redmi/POCO**, **Tecno/Infinix/itel**, **Samsung**, **Oppo/Realme**, **Vivo**, and **Generic Android**, plus optional copy-paste **no-root ADB commands**.
  - **Deep Ghost / Blank-Icon Adware APK Scanner (`direct` flavor only)**: Scans user-installed APKs for hidden-icon / blank-label overlay pop-up adware and launches user-confirmed Android uninstall dialogs (`QUERY_ALL_PACKAGES` & `REQUEST_DELETE_PACKAGES` in `src/direct/AndroidManifest.xml`).
- **Conversational AI, Per-Brain RAM Controls & Rules v2.1.0 (`GuardiaChatEngine` + `GeminiCloudClient` + `GuardiaLlmEngine.kt`)**:
  - **Natural Intent-Aware Conversation**: Classifies turns into `smallTalk`, `followUp`, `scamScan`, and `generalQuestion` — eliminating forced `Verdict / Key Red Flags / What To Do Next` templates on casual follow-ups or "thank you" replies.
  - **Automatic Taglish / English Mirroring & History Hygiene**: Mirrors the user's natural language automatically with de-templated alternating conversation history.
  - **Live Streaming & Fast Gemini 2.5 Config**: Real-time SSE token streaming and tuned latency (`thinkingBudget: 0` on chat turns / `256` on deep scam scans) alongside clean structured Markdown, **Full Breakdown** (Link X-Ray/Warning Card), **1-tap Report Scam** sheet (CICC `1326`, NTC `1682`, copy redacted summary), and Play-compliant in-app **Flag AI** feedback + email handoff.
  - **Three Transparent AI Modes & Per-Brain RAM Controls**:
    1. **Offline Rules (default, zero network):** Deterministic Rules v2.1.0 engine with **24 weighted rules**, **110 official allowlisted domains**, and **75 brand entries** (illegal gambling/scatter/JILI/e-sabong spam, offline DGA gibberish burner domains like `h92hk2hek.com` on any TLD, Easytrip/Autosweep RFID & fake eTravel/DFA smishing, predatory OLA cash-loan & debt-shaming blasts, wrong-send/money-mule traps under AFASA RA 12010, and unverified promo/action links).
    2. **On-Device AI (LiteRT-LM) with Per-Brain RAM Controls:** Optionally download open-weight `.litertlm` brains from Hugging Face (**Gemma 3 1B**, **Qwen 2.5 1.5B**, **Gemma 4 E2B Vision**, **Gemma 4 E4B Vision**) and run private chat + screenshot analysis completely offline. `GuardiaLlmEngine` (`llmGetLoadedModelPath`), `GuardiaEngineScreen`, and Scam Check's `EngineSelectorPill` track the exact resident brain in RAM, displaying **`In RAM`** vs stored status with per-model **`Load to RAM` / `Unload from RAM`** controls and a swap confirmation dialog before replacing a loaded brain.
    3. **Cloud Gemini (optional BYOK):** Bring your own Google Gemini API key (`x-goog-api-key` header only) gated behind an explicit privacy consent toggle.
- **Protected Default SMS (`SMS` tab)**: Optional full Android Default SMS App (`ROLE_SMS`) with prominent in-app privacy disclosure and immediate cessation when revoked. Includes `<2 ms` offline `SMS_DELIVER` scam warnings (including `.apk` sideloading lures, gambling/scatter blasts, DGA burner domains, and **IMSI-catcher spoofed-thread warning guidance**), two-way texting, multi-select & Select All bulk Delete and Mark Read, safe 1-tap Copy OTP on verified-clean texts, unified `+63`/`09xx` threads, optional local contact name lookup, and unread/scam filters.
- **Offline CallBlock v2 (`Calls` tab)**: Optional Android 10+ Call Screening (`ROLE_CALL_SCREENING`) powered by `GuardiaCallScreeningService`. Screens incoming calls locally in `<1 ms` with Blocklist, **Prefix/Wildcard blocking** (`0917555*`, `+855*`), Approved List (always overrides), **1-tap High-Risk Scam Country Codes** Smart Block toggle (`+855`, `+95`, `+856`, `+234`, `+881`/`+882`), Smart Block (unknown/hidden & international callers), offline PH caller lookup (Globe/TM, Smart/TNT, Sun, DITO, `02`/provincial landlines, verified PH hotlines & scam country warnings), and **1-tap Clear Blocked Log** — with **zero `READ_CALL_LOG` permission** and zero fake logs.
- **Streamlined Settings (`SettingsScreen`)**: Unified single-tone theme canvas header displaying **`Offline-first · Rules 2.1.0 · v1.5.0`**, refreshed **`Guardia Lifetime`** card, reactive **`Configure Protection`** bottom sheet consolidating all shield toggles (Default SMS, Call Screening, **`Floating Bubble (Deepfake)`** with Hide/Show & Turn off controls, Web Guard, Adware Cleaner, and AI Engine), and a **`Get in touch`** sheet.
- **Expanded Emergency Rescue Kit (10 PH Panic Scenarios)**: Calm step-by-step checklists covering 10 real emergencies — Clicked Link, Shared OTP, Sent Money, Installed APK, Gave Remote Access (AnyDesk/TeamViewer/Screen-Share), Shared Valid ID/Selfie/KYC, Facebook/Messenger Hacked, OLA Debt-Shaming / Sextortion, Received "Wrong Send" GCash/Bank Money (AFASA RA 12010), and Crypto Wallet Drained / Seed Phrase Compromised — paired with quick-dial verified PH hotlines (**CICC `1326`**, **NTC `1682`**, **PNP-ACG**, **NBI Cybercrime**, **GCash `2882`**, **Maya**) and copyable incident report templates.
- **Expanded Learn Hub & Scam Spotter**: **20 PH Scam Playbooks** (with 1-tap sample scans), **7 Golden Rules**, **43 Verified Official PH Institutions**, and **34 realistic 2026 Real-vs-Scam Spotter drills** with a **Round Length Picker (`10 / 15 / All`)** and **Missed Questions Review**.
- **Zero-PII Warning Cards & Senior Accessibility**: Locally rendered `1080×1350` PNG cards stripping raw message text, sender numbers, and contact names before sharing via scoped `FileProvider`. Includes Big-Text Mode (`Aa+`), 200% font scaling, English/Taglish switching, and 4 Carbon Minimal themes (Light, Warm, OLED Dark, High Contrast).

## Bundled Rules v2.1.0 & Web Guard Rule Packs

`assets/rules/scam_rules_ph.json` and `android/app/src/*/assets/web_guard/` ship offline inside builds:

| Ruleset / Pack | Count | Flavor | Coverage |
| :--- | :---: | :---: | :--- |
| `official_domains` | **110** | `play` + `direct` | Verified PH banks, e-wallets, telcos, couriers, utilities, government, tollways, and payment gateways (always exempt in Web Guard) |
| `brand_domains` | **75** | `play` + `direct` | Brand aliases, domain tokens, and official domain mappings (Easytrip, Autosweep, MMDA, eTravel, DFA, PhilSys, PAGCOR, banks, wallets) |
| `rules` (Rules v2.1.0) | **24** | `play` + `direct` | Weighted scam rules (`online_gambling_spam`, `dga_gibberish_domain`, RFID/eTravel/DFA smishing, OLA debt-shaming, AFASA RA 12010 wrong-send/money-mule, IMSI-catcher guidance, `.apk` lures, AnyDesk, crypto drainers, shorteners/abused hosts/TLDs) |
| `web_guard/autoinstall.txt` | **141** | `play` + `direct` | OEM Auto-Installer & Bloatware Shield (Digital Turbine, ironSource AppCloud/Aura, Transsion Palm Store/Aha Games/HiOS/XOS, Xiaomi MSA/Analytics, HeyTap, Vivo push) |
| `web_guard/malvertising.txt` | **219** | `play` + `direct` | Pop-Up Adware & Malvertising Shield (pop-unders, scam redirectors, fake-virus push spam, cryptojackers) |
| `web_guard/ads_full.txt` | **28,134** | `direct` only | Balanced Website & In-App Ad/Tracker Blocker (MIT StevenBlack/hosts + anudeepND/blacklist; physically excluded from `play` builds) |

## Offline-First Privacy & Permissions

Core protection runs 100% offline with zero Guardia servers, zero accounts, zero ads, and zero telemetry.

| Permission / Role | Flavor | Scope | Purpose |
| :--- | :---: | :--- | :--- |
| `android.permission.INTERNET` | `play` + `direct` | Optional AI, Play Billing & Direct filterlists | Used **strictly** for Google Play Billing (`guardia_lifetime_unlock`), optional user-initiated `.litertlm` brain downloads from Hugging Face (`huggingface.co`), opt-in BYOK Cloud Gemini (`generativelanguage.googleapis.com`), and Direct-only HTTPS online filterlists. Never used by SMS, CallBlock, Deepfake Guard, Link X-Ray, or Offline Rules. |
| `com.android.vending.BILLING` | `play` + `direct` | Optional Guardia Lifetime IAP | Enables the optional one-time **Guardia Lifetime** Google Play Billing unlock and Restore purchase on Google Play builds (zero subscriptions, zero ads). |
| `READ_SMS`, `RECEIVE_SMS`, `SEND_SMS`, `RECEIVE_MMS` | `play` + `direct` | Default SMS only (`ROLE_SMS`) | Powers the optional Protected Default SMS inbox strictly while Guardia is your active Default SMS App. SMS content never leaves your device. |
| `ROLE_CALL_SCREENING` (`BIND_SCREENING_SERVICE`) | `play` + `direct` | Optional (Android 10+) | Runs `GuardiaCallScreeningService` locally in `<1 ms` for Offline CallBlock v2 with **zero `READ_CALL_LOG` permission** on `play`. |
| `BIND_VPN_SERVICE` & `FOREGROUND_SERVICE_SPECIAL_USE` | `play` + `direct` | Optional (Web Guard & Floating Bubble) | Runs `GuardiaWebGuardVpnService` as a local DNS-only sinkhole (`10.111.222.2/32`) with ongoing `Pause 10m`/`Resume`/`Stop` notification (zero remote VPN server, zero traffic logging) AND runs `GuardiaBubbleService` (`START_NOT_STICKY`) when the opt-in Floating Deepfake & Quick-Scan Bubble is enabled (persistent `"Guardia Floating Bubble"` `Hide bubble`/`Show bubble`/`Stop` notification). Zero `AccessibilityService`. |
| `<queries><package>` (manifest visibility) | `play` + `direct` | Local Phone Adware Cleaner | Play-safe explicit package visibility for ~44 known OEM auto-installers/system ad daemons & common browsers — requires **zero `QUERY_ALL_PACKAGES`**. |
| `QUERY_ALL_PACKAGES`, `REQUEST_DELETE_PACKAGES`, `READ_CALL_LOG` | **`direct` ONLY** | Deep Ghost APK Scanner & Full Call History | Declared strictly in `android/app/src/direct/AndroidManifest.xml` (physically stripped from `play` builds via `src/play/AndroidManifest.xml`) for on-device hidden-icon adware APK detection, user-confirmed uninstalls, and optional local call-history merge. |
| `android.permission.POST_NOTIFICATIONS` | `play` + `direct` | Android 13+ alerts | Displays incoming SMS alerts and ongoing Web Guard, `"Guardia Call Guard active"`, and `"Guardia Floating Bubble"` notifications. |
| `android.permission.READ_CONTACTS` | `play` + `direct` | Optional | Resolves local contact names in SMS conversations strictly on-device. |
| `FOREGROUND_SERVICE` & `FOREGROUND_SERVICE_MEDIA_PROJECTION` | `play` + `direct` | Video Call Guard | Runs `CallGuardService` only while actively enabled after native per-session `MediaProjection` consent (in-app or via translucent `GuardiaProjectionConsentActivity` from the Floating Bubble). Frames stay in-memory and are never recorded or uploaded. |
| `android.permission.SYSTEM_ALERT_WINDOW` | `play` + `direct` | Optional (Floating Bubble) | Opt-in Floating Deepfake & Quick-Scan Bubble (`GuardiaBubbleService`, OFF by default, prominent `BubbleDisclosureDialog` before grant). Non-intercepting `FLAG_NOT_FOCUSABLE \| FLAG_WATCH_OUTSIDE_TOUCH` menu, Paste-only offline `Scan check`, zero content reading, zero ads, and zero `AccessibilityService`. |

### Binary Hardening & 16 KB ELF Page-Size Guarantee

- `android:allowBackup="false"` and `android:dataExtractionRules="@xml/data_extraction_rules"` disable both Google Drive cloud backup and Android 12+ device-to-device (D2D) transfers.
- `com.google.ai.edge.litertlm:litertlm-android:0.21.0` (transitively shipping `litert-ynnpack:2.5.0` for `DeepfakeDetector.kt`) and `com.google.mlkit:face-detection:16.1.7` ship 16 KB ELF page-aligned 64-bit native libraries (`arm64-v8a` / `x86_64`) compatible with Android 15/16 and Google Play requirements.
- Audit compiled release APKs directly with Android SDK `aapt2` (see [SECURITY.md](SECURITY.md) for the automated `play` & `direct` permission allowlist scripts):

```bash
aapt2 dump permissions build/app/outputs/flutter-apk/app-arm64-v8a-play-release.apk
```

## Build & Test

### Prerequisites

- Flutter stable channel (Dart SDK `^3.11.0`)
- JDK 17 (Temurin or equivalent)
- Android SDK (`compileSdk 36`, `targetSdk 36`, `minSdk 24`)

### Quality Checks

```bash
flutter pub get
flutter analyze
flutter test
```

### Build `play` Flavor (Google Play Store — 100% Play-Compliant)

```bash
# 1. Configure your local upload keystore (gitignored; never commit key.properties or *.jks)
cp android/key.properties.example android/key.properties

# 2. Signed Google Play App Bundle (.aab)
flutter build appbundle --release --flavor play
# Output: build/app/outputs/bundle/playRelease/app-play-release.aab

# 3. Play-compliant split release APKs (for local testing & aapt2 verification)
flutter build apk --release --flavor play --split-per-abi
# Output: build/app/outputs/flutter-apk/app-arm64-v8a-play-release.apk
```

### Build `direct` Flavor (GitHub / Website Direct APK — Full Ad/Tracker Blocker + Ghost APK Scanner)

```bash
flutter build apk --release --flavor direct --target-platform android-arm64 --split-per-abi
# Output: build/app/outputs/flutter-apk/app-arm64-v8a-direct-release.apk
```

## Architecture

```text
salag/ (Guardia v1.5.0+17 — Dual-Flavor play + direct)
├── assets/
│   ├── brand/                        # Crimson Guard Dog mark, squircle, Play 512 icon & adaptive vectors
│   ├── icons/                        # Local SVG icon set
│   └── rules/
│       └── scam_rules_ph.json        # Bundled Rules v2.1.0 (110 official domains, 75 brands, 24 weighted rules)
├── lib/
│   ├── app.dart                      # App shell, Carbon Minimal 5-tab bar, Share (text/image) & sms: routing
│   ├── core/
│   │   ├── ai/                       # guardia_ai_models, guardia_chat_engine (intent-aware turns), local_model_manager, gemini_cloud_client (SSE streaming, thinkingBudget 0/256)
│   │   ├── bubble/                   # deepfake_bubble_controller (opt-in Floating Deepfake & Quick-Scan Bubble state & native bridge)
│   │   ├── card/                     # Zero-PII PNG Warning Card renderer
│   │   ├── data/                     # 43 PH official directory, 20 scam playbooks, 7 Golden Rules, 10 rescue kits, 34 Spotter drills, oem_ad_kill_guides, app_changelog
│   │   ├── l10n/                     # English and Taglish localization strings
│   │   ├── models/                   # Immutable scam, alert, rule, web-guard, adware, call-block, call-guard & settings models
│   │   ├── platform/                 # Android MethodChannel & EventChannel bridge (SMS, Web Guard VPN, Floating Bubble, OEM Adware Scanner, CallBlock, Call Guard, LiteRT-LM)
│   │   ├── pro/                      # pro_entitlement.dart (Guardia Lifetime Google Play Billing, Direct auto-unlock & synced 10/day Deepfake quota)
│   │   ├── rules/                    # Dart rule engine (scam_analyzer, url_inspector, link_xray, rule_config)
│   │   └── storage/                  # Local SharedPreferences history, saved chats, alerts, Web Guard, CallBlock & settings persistence
│   ├── screens/                      # Home, Alerts, Pro Paywall, Web Guard, Phone Adware Guard, Scam Check/AI Chat + Sidebar, AI Engine (per-brain RAM controls), Deepfake Call Guard, SMS, CallBlock, Result, History, Learn, Spotter, Emergency Rescue, Settings (Configure Protection sheet)
│   ├── theme/                        # Carbon Minimal design tokens & 4-theme live palette engine
│   └── widgets/                      # 5-tab floating nav, EngineSelector, ProminentDisclosureDialog, BubbleDisclosureDialog, FaceRegionOverlay, Link X-Ray card, risk meter
├── android/app/src/
│   ├── main/                         # Shared manifest & Kotlin engines (MainActivity, GuardiaWebGuardVpnService, WebGuardRulePacks, WebGuardFilterListManager/Parser, OemAdwareScanner, GuardiaLlmEngine, GuardiaCallScreeningService, CallGuardService, GuardiaBubbleService, GuardiaProjectionConsentActivity, FaceTrackerOverlayView, DeepfakeDetector, SmsReceiver, OfflineScamEvaluator)
│   ├── play/                         # Google Play flavor ONLY: strips READ_CALL_LOG, QUERY_ALL_PACKAGES, REQUEST_DELETE_PACKAGES & GET_ACCOUNTS
│   └── direct/                       # Direct APK flavor ONLY: adds QUERY_ALL_PACKAGES, REQUEST_DELETE_PACKAGES, READ_CALL_LOG & ads_full.txt (28,134 roots)
├── website/                          # Companion static site deployed to Vercel (salag.vercel.app)
├── metadata/android/en-US/           # Audited Google Play Store listing metadata & changelogs (`play` flavor)
├── docs/                             # Play Store listing, declarations pack, POCO checklist & screenshots
└── test/
    ├── alerts_and_sidebar_test.dart  # Alerts hub & Scam Check saved-chats sidebar tests
    ├── conversational_ai_test.dart   # Intent classification, Taglish/EN mirroring, de-templated history & Gemini 2.5 config tests
    ├── deepfake_bubble_test.dart     # Floating Deepfake & Quick-Scan Bubble controller, disclosure & quota sync tests
    ├── pro_entitlement_and_paywall_test.dart # Guardia Lifetime entitlement, refund-reverify & quota tests
    ├── rules_engine_test.dart        # Rules v2.1.0 PH & global scam, DGA burner-domain & false-positive guard tests
    ├── storage_and_card_test.dart    # Local persistence and Warning Card PII isolation tests
    ├── twists_test.dart              # Link X-Ray, Emergency Rescue, and Spotter tests
    ├── web_guard_and_expansions_test.dart # Web Guard packs, Quick Pause, Private DNS Self-Test & Phone Adware Cleaner tests
    └── widget_test.dart              # 5-tab UI, AI Engine RAM controls, CallBlock, Prominent Disclosure, SMS, Deepfake & 200% font-scale tests
```

## Contributing & Security

- [Contributing Guide](CONTRIBUTING.md) — adding PH & global scam patterns, updating Rules v2.1.0, syncing the Kotlin evaluator, and running checks.
- [Security Policy](SECURITY.md) — reporting vulnerabilities or bypasses, dual-flavor isolation, BYOK API key hygiene, and `play`/`direct` permission allowlist auditing.
- [Play Store Listing & Declarations](docs/PLAY_STORE_DECLARATIONS.md) — Data Safety, Default SMS Handler, Web Guard `VpnService` + `specialUse` FGS, Floating Deepfake & Quick-Scan Bubble `specialUse` FGS, Phone Adware Cleaner `<queries>`, `mediaProjection` FGS, Offline CallBlock v2, and AI-Generated Content compliance documentation.
- [License](LICENSE) — released under the MIT License.

## Support & Guardia Lifetime

Guardia's core scam shields are free forever with zero ads and zero subscriptions.

- **Guardia Lifetime (Google Play):** Optional one-time in-app purchase (`₱499` PH / localized Google Play pricing via `Settings → Guardia Lifetime`) unlocking unlimited Deepfake Call Guard (10 free/day), On-Device AI brain downloads, Phone Adware Cleaner, and extended history (1,000 scans / 500 call records).
- **Direct Open-Source Tip (Optional):** [☕ Buy me a coffee](https://buymeacoffee.com/b0urbon) — separate optional tip for open-source maintenance (does not unlock Google Play IAP features).

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
