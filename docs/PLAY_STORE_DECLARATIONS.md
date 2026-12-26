# Guardia — Google Play Console Declarations & Review Playbook (v1.2.0+12)

Copy-paste-ready answers for every Google Play Console form for **Guardia** *(formerly Salag)*, version **`1.2.0`** (`versionCode: 11`), package ID **`ph.pixel6.hinto_muna`**, `targetSdk 36`, 16 KB ELF alignment (`com.google.ai.edge.litertlm:litertlm-android:0.21.0` + `com.google.mlkit:face-detection:16.1.7`), `android:allowBackup="false"`, and `android:dataExtractionRules="@xml/data_extraction_rules"`.

---

## 1. Upload Keystore & Play App Signing Setup (One-Time)

Google Play **rejects** debug-signed bundles. Before uploading `app-release.aab`:

1. Create your private upload keystore outside the git repo (if upgrading from Salag v1.0/v1.1, continue using your existing Play App Signing upload keystore):
   ```bash
   keytool -genkey -v -keystore ~/guardia-upload-keystore.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias guardia-upload
   ```
2. Copy the template and populate your real credentials (gitignored):
   ```bash
   cp android/key.properties.example android/key.properties
   ```
3. Build the signed release App Bundle:
   ```bash
   flutter build appbundle --release
   ```
4. Upload `build/app/outputs/bundle/release/app-release.aab` in Play Console under **Play App Signing**.
5. Back up your `.jks` keystore and passwords in a secure password manager — never commit them to Git.

---

## 2. Store URLs & Developer Contact

| Play Console Field | Verified Live Value (HTTP 200) |
| :--- | :--- |
| **Developer Website** | `https://salag.vercel.app` |
| **Privacy Policy URL** | `https://salag.vercel.app/privacy` |
| **Terms of Service URL** | `https://salag.vercel.app/terms` |
| **Support URL** | `https://salag.vercel.app/support` |
| **Data Deletion URL** | `https://salag.vercel.app/delete-data` |
| **Closed Testing URL** | `https://salag.vercel.app/testers` |
| **Changelog URL** | `https://salag.vercel.app/changelog` |
| **Open-Source Repository** | `https://github.com/b0urbonn/salag` |
| **Support Email** | `infotech.dale03@gmail.com` |

---

## 3. Data Safety Form (100% Verifiable Against Release APK/AAB)

Guardia follows an **Offline-First + Optional User-Initiated AI** architecture:

- **Core features (100% local on-device, zero Guardia servers / zero remote VPN servers):** Text Scam Check (Rules v2.1.0 — 24 weighted rules, 110 official domains, 75 brands, offline DGA gibberish burner-domain detection), **Web Guard** local DNS-only URL blocker (`GuardiaWebGuardVpnService` on `10.111.222.2/32`), Link X-Ray, Protected Default SMS Inbox (`ROLE_SMS`), Offline CallBlock v2 (`ROLE_CALL_SCREENING`), Video Call Deepfake Guard (`CallGuardService`), 10-scenario Emergency Rescue Kit, Learn Hub (20 Playbooks / 7 Golden Rules / 43 Official PH Institutions) & 34-drill Scam Spotter, and Zero-PII Warning Cards.
- **Optional On-Device AI:** Users may optionally download open-weight `.litertlm` model files directly from **Hugging Face (`https://huggingface.co`)** (Qwen 2.5 1.5B, Gemma 3 1B, Gemma 4 E2B/E4B Vision). No user messages or photos are sent to Hugging Face; once downloaded, inference runs 100% offline.
- **Optional BYOK Cloud Gemini AI:** Disabled by default. Only if a user manually enters their own Google Gemini API key **and** enables the explicit Cloud AI consent toggle are prompts (and any user-attached screenshots) transmitted directly via HTTPS to Google's Gemini API (`https://generativelanguage.googleapis.com`) using the `x-goog-api-key` header. Guardia operates **zero backend servers**.

### Play Console Data Safety Answers

- **Does your app collect or share any of the required user data types?** → **Yes** *(strictly optional, user-initiated BYOK Cloud Gemini AI mode only)*
- **Is all of the user data collected by your app encrypted in transit?** → **Yes** *(HTTPS/TLS exclusively to `generativelanguage.googleapis.com` when Cloud Gemini is opted in)*
- **Do you provide a way for users to request that their data is deleted?** → **No accounts exist** *(Guardia has zero user accounts and zero Guardia servers. Local scan/chat history, CallBlock lists, downloaded models, and optional API keys can be erased anytime in-app via Settings / AI Engine or by uninstalling. Public instructions: `https://salag.vercel.app/delete-data`.)*

### Declared Data Types (Optional BYOK Cloud Gemini Mode Only)

| Category | Data Type | Collected | Shared | Processed Ephemerally | Optional / Required | Encrypted in Transit | Purpose |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Messages** | **Other in-app messages** *(user-entered scam chat prompts sent only when BYOK Cloud Gemini is opted in)* | **Yes** | **No** | **Yes** | **Optional** *(disabled by default; requires user's own API key + consent toggle)* | **Yes** | **App functionality** |
| **Photos and videos** | **Photos** *(user-attached screenshots sent only when BYOK Cloud Gemini is opted in)* | **Yes** | **No** | **Yes** | **Optional** *(offline & on-device Gemma 4 Vision run 100% locally)* | **Yes** | **App functionality** |

### Zero-Collection Data Types (Explicitly NOT Collected or Shared)

- **Web Guard DNS / Browsing activity (`VpnService`):** Not collected / Not shared *(local on-device DNS-only sinkhole `10.111.222.2/32` with zero remote VPN server, zero traffic logging, and zero uploaded browsing history; local Blocked Log stays in app-private storage with 1-tap Clear).*
- **SMS or MMS:** Not collected / Not shared *(100% offline Android Telephony provider only).*
- **Contacts:** Not collected / Not shared *(100% offline local contact name lookup only).*
- **Call logs / Call screening:** Not collected / Not shared *(zero `READ_CALL_LOG` permission; `<1 ms` local `CallScreeningService`).*
- **Video Call Deepfake frames:** Not collected / Not shared *(in-memory on-device ML Kit + LiteRT FP16 only; never recorded or uploaded).*
- **Location, Financial info, App activity, Device IDs, Crash logs, Diagnostics:** Not collected / Not shared *(zero analytics, zero ads, zero Firebase, zero telemetry SDKs).*

### Auditable Binary Hardening

- `android:allowBackup="false"` and `android:dataExtractionRules="@xml/data_extraction_rules"` disable both Google Drive cloud backup and Android 12+ device-to-device (D2D) transfers.
- Native dependencies are limited to `com.google.ai.edge.litertlm:litertlm-android:0.21.0` (transitively shipping `litert-ynnpack:2.5.0` for `DeepfakeDetector.kt`, 16 KB ELF aligned) and `com.google.mlkit:face-detection:16.1.7`.
- Zero ad SDKs, zero analytics SDKs, zero Firebase SDKs, zero crash reporters.

---

## 4. Permissions Declaration Form — Default SMS Handler (`ROLE_SMS`)

**Declared permissions:** `READ_SMS`, `RECEIVE_SMS`, `SEND_SMS`, `RECEIVE_MMS`

- **Core functionality selection:** **Default SMS handler**
- **Justification (copy-paste into Play Console):**
  > Guardia (formerly Salag, package `ph.pixel6.hinto_muna`) is an offline-first Default SMS App (`ROLE_SMS`) built for Filipino families and everyday Android users to send, receive, search, and manage SMS conversations with built-in local phishing and scam detection.
  >
  > Before requesting the Android Default SMS role, Guardia presents a prominent in-app privacy disclosure explaining SMS and optional Contacts access, with explicit Continue and Not now buttons. Declining keeps Guardia's Unified Scam Check, Link X-Ray, Video Call Deepfake Guard, Offline CallBlock, Emergency Rescue Kit, and Learn hub fully usable.
  >
  > When enabled as the Default SMS App, Guardia handles `SMS_DELIVER`, `WAP_PUSH_DELIVER`, `RESPOND_VIA_MESSAGE`, and `sms:`/`smsto:` intents, persists incoming/outgoing messages to Android's Telephony provider, supports full two-way messaging, thread search, unread/scam filters, multi-select and Select All bulk Mark Read and deletion, safe 1-tap Copy OTP on verified-clean texts, unified `+63`/`09xx` threads, IMSI-catcher spoofed-thread warning guidance, and scores incoming SMS messages strictly offline (`<2 ms`) using bundled Rules v2.1.0 (24 weighted rules, 110 official allowlisted domains, and 75 brands covering illegal online gambling/scatter/JILI/e-sabong spam, offline DGA gibberish burner domains like `h92hk2hek.com` on any TLD, Easytrip/Autosweep RFID & fake eTravel/DFA smishing, predatory OLA cash-loan & debt-shaming blasts, wrong-send/money-mule traps under AFASA RA 12010, unverified promo links, and malicious `.apk` sideloading lures). If the user revokes Default SMS status, Guardia immediately stops accessing SMS permissions (verified in `SmsReceiver.kt` and `MainActivity.kt`).
  >
  > SMS content is processed 100% offline and never leaves the device. `android.permission.INTERNET` is declared solely for optional user-initiated on-device `.litertlm` model downloads from Hugging Face or explicit opt-in BYOK Cloud Gemini chat prompts.

### Required Demo Video #1 (Default SMS Handler — 45–60s Unlisted YouTube Video)

1. Launch Guardia → tap the **`SMS`** tab in the 5-tab bottom bar (`Home`, `Scam Check`, `Deepfake`, `SMS`, `Calls`).
2. Tap **Set as Default SMS App** → show the **Privacy Disclosure** modal clearly on screen.
3. Tap **Continue** → select **Guardia** in Android's system Default SMS picker.
4. Show the SMS inbox loading conversations, flagging scam texts offline, opening a thread, and sending a real SMS reply.
5. Switch back to Google Messages in Android Settings → return to Guardia's **`SMS`** tab showing SMS access immediately stops.

---

## 5. Foreground Service Declarations — `mediaProjection` & `specialUse`

Guardia declares two strictly user-initiated foreground service types — **`mediaProjection`** (Video Call Deepfake Guard) and **`specialUse`** (Web Guard local DNS-only `VpnService` URL blocker). Submit **both** justifications in **Play Console → Policy and programs → App content → Foreground service permissions**.

### 5A. `mediaProjection` — Video Call Deepfake Guard (`CallGuardService`)

**Declared service:** `ph.pixel6.hinto_muna.CallGuardService` (`android:foregroundServiceType="mediaProjection"`)
**Declared permissions:** `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PROJECTION`

- **Selected use case:** Real-time on-device visual inspection initiated explicitly by the user during live video calls.
- **Functionality description (copy-paste into Play Console):**
  > Video Call Deepfake Guard lets users run real-time on-device deepfake inspection while participating in live video calls (e.g., Messenger, WhatsApp, Viber, Zoom). The foreground service starts strictly after the user opens the Deepfake tab, taps "Start Call Guard", and explicitly approves Android's system `MediaProjection` single-app or screen consent dialog.
  >
  > Every ~950 ms, a downscaled frame is inspected in memory using bundled Google ML Kit Face Detection (`16.1.7`) and a local LiteRT FP16 model powered by `litertlm-android:0.21.0` (`litert-ynnpack:2.5.0`, 16 KB aligned). An ongoing notification titled "Guardia Call Guard active" and an optional draggable floating HUD pill show live status and include a one-tap Stop action. Stopping the service immediately releases the `VirtualDisplay` and `MediaProjection`. No audio or video is ever recorded, saved, or transmitted over the network.
- **Why this task cannot be deferred (WorkManager / background job):**
  > Deepfake alerts must appear in real time while the caller is live on screen so the user can challenge the caller (such as a hand-wave or side-profile check) before sending money or sharing OTPs. Deferring analysis until after the call ends defeats the safety purpose.

### Required Demo Video #2 (Foreground Service `mediaProjection` — 30–45s Unlisted YouTube Video)

1. Open Guardia → tap the **`Deepfake`** tab in the 5-tab bottom bar.
2. Tap **Start Call Guard** → show Android's system **MediaProjection** dialog ("Start recording or casting with Guardia?") and choose *A single app* or *Entire screen*.
3. Show the ongoing foreground notification (`"Guardia Call Guard active"`) AND optional floating HUD pill displaying live status over a video/call screen.
4. Tap **×** on the floating pill (or **Stop** in the notification) to demonstrate immediate cessation.

---

### 5B. `specialUse` — Web Guard Local DNS-Only Blocker (`GuardiaWebGuardVpnService`)

**Declared service:** `ph.pixel6.hinto_muna.GuardiaWebGuardVpnService` (`android:foregroundServiceType="specialUse"`, `android:permission="android.permission.BIND_VPN_SERVICE"`)
**Declared permissions:** `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE`

- **Selected foreground service type:** **`specialUse`** *(declared with `android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE` in `AndroidManifest.xml`)*
- **Functionality description & justification (copy-paste into Play Console → App content → Foreground service permissions → `specialUse`):**
  > Guardia's Web Guard feature is a user-initiated, local on-device website & URL blocker that protects users from illegal online gambling/scatter sites, phishing & gibberish DGA burner domains, custom blocked domains (`*.domain`), and self-selected distraction sites (Facebook, TikTok, Instagram, X/Twitter, Reddit, YouTube).
  >
  > Web Guard runs a local DNS-only `VpnService` loopback sinkhole (`10.111.222.2/32`) strictly on-device with zero remote VPN servers. Only DNS queries enter the local TUN interface; regular internet traffic never passes through the TUN. The foreground service starts strictly after the user opens Web Guard from the Home Screen shortcut, reads the prominent in-app privacy disclosure, and approves Android's system VPN consent prompt.
  >
  > While active, `GuardiaWebGuardVpnService` displays an ongoing user-visible foreground notification showing Web Guard status with a 1-tap Stop action. Stopping via the notification, inside Web Guard, or in Android VPN Settings immediately closes the TUN interface and terminates the foreground service.
- **Why no other standard FGS type applies & why this task cannot be deferred (`WorkManager`):**
  > Android does not provide a dedicated standard foreground service type for a local on-device DNS-sinkhole `VpnService` (it is neither `connectedDevice`, `dataSync`, `location`, `mediaPlayback`, nor `remoteMessaging`). DNS filtering must intercept live domain lookups synchronously in real time whenever the user taps a link or opens a browser; deferring execution to `WorkManager` or a periodic job cannot block phishing, illegal gambling, or focus-blocked websites before they load.

---

## 6. Google Play VPN Service (`VpnService`) Policy Declaration — Web Guard

**Declared service:** `ph.pixel6.hinto_muna.GuardiaWebGuardVpnService` (`android.permission.BIND_VPN_SERVICE`, `android.net.VpnService`)

Google Play's **VPN Service Policy** permits apps whose core user-facing purpose includes local on-device anti-phishing / website blocking / parental or self-control filtering via `VpnService`, provided they document it in the Play Store listing, display a prominent disclosure before consent, do not redirect/manipulate ads or monetize user traffic, and collect zero undisclosed data.

- **Copy-Paste Play Console `VpnService` Declaration & Reviewer Justification:**
  > **Core User-Facing Purpose:** Guardia includes **Web Guard**, a core user-facing, on-device website & URL blocker accessible directly from a Home Screen shortcut. Users turn on Web Guard to block custom domains & subdomains (`*.domain`), the **Illegal Gambling & Scatter Pack**, the **Scam & Burner DGA/TLD Domain Shield** (with all 110 official Philippine bank/e-wallet/government domains always exempt), and the **Focus / Distraction Pack** (Facebook, TikTok, Instagram, X/Twitter, Reddit, YouTube), alongside an optional 30-second Anti-Impulse Focus Lock cooldown and Allowlist (Exceptions).
  >
  > **Architecture — Local DNS-Only Sinkhole (ZERO Remote VPN Server):** `GuardiaWebGuardVpnService` creates an on-device TUN interface configured exclusively for local DNS interception (`10.111.222.2/32` route & DNS server). **Non-DNS internet traffic (HTTP/HTTPS/video/app payloads) never enters the TUN interface** and flows directly through the user's normal Wi-Fi or mobile data connection. Blocked domain lookups receive an immediate local `NXDOMAIN` / `0.0.0.0` response on-device; allowed domains resolve normally via upstream DNS without ever passing through a Guardia server. **No remote VPN server exists.**
  >
  > **Prominent Disclosure & User Control:** Before the first VPN start, Guardia displays a prominent in-app privacy disclosure clearly stating how Web Guard works (local DNS-only `10.111.222.2/32`, zero remote VPN server, zero browsing history uploaded) prior to Android's native `VpnService.prepare()` system dialog. While active, Guardia displays a persistent foreground notification (`FOREGROUND_SERVICE_SPECIAL_USE`) with a 1-tap **Stop** button. Guardia also provides an honest in-app **Chrome Secure DNS (DoH) Tip** if Chrome's built-in DoH bypasses local DNS.
  >
  > **Strict Policy Compliance (Zero Data Collection, Zero Ad Manipulation, Zero AccessibilityService):**
  > - **Zero data collection / zero traffic logging:** No browsing history, DNS queries, IP addresses, or network traffic ever leave the device. Only a compact local Blocked Log is kept in app-private storage for the user's own visibility, with a 1-tap Clear button.
  > - **Zero ad monetization or manipulation:** Guardia is free, MIT open source, contains zero ads, and never redirects, injects, strips, or manipulates traffic or ads belonging to other apps.
  > - **Zero `AccessibilityService`:** Web Guard uses Android's official `VpnService` local DNS sinkhole only and never declares or uses `AccessibilityService`.
  > - **Listing & Privacy Transparency:** Web Guard's `VpnService` functionality is clearly documented in the Play Store Full Description (`metadata/android/en-US/full_description.txt`) and the live Privacy Policy (`https://salag.vercel.app/privacy#web-guard-disclosure`).

### Optional Demo Video #3 (Web Guard `VpnService` + `specialUse` FGS — 30–45s Unlisted YouTube Video)

1. Open Guardia → tap the **Web Guard** shortcut on the **Home** screen.
2. Tap to enable Web Guard → show the **Prominent Privacy Disclosure** clearly on screen, then approve Android's native system **VPN Connection request** dialog.
3. Show the persistent foreground notification (`FOREGROUND_SERVICE_SPECIAL_USE`) with the **1-tap Stop** button and toggle a pack (e.g., Illegal Gambling & Scatter Pack or custom domain), then demonstrate the local Blocked Log & 1-tap Clear.
4. Tap **Stop** in the ongoing notification to show immediate VPN teardown.

---

## 7. Offline CallBlock v2 (`ROLE_CALL_SCREENING`, API 29+) — Zero `READ_CALL_LOG`

**Declared service:** `ph.pixel6.hinto_muna.GuardiaCallScreeningService` (`android.permission.BIND_SCREENING_SERVICE`, `android.telecom.CallScreeningService`)

- **No Call Log Permissions Requested:** Guardia requests **zero `READ_CALL_LOG`**, **zero `WRITE_CALL_LOG`**, and **zero `PROCESS_OUTGOING_CALLS`** permissions. Therefore, Google Play's Call Log Permissions Declaration Form is **not triggered**.
- **How it works:** Users may optionally open the **`Calls`** (`CallBlock`) tab and grant Android's `ROLE_CALL_SCREENING` role (Android 10+ / API 29+). Incoming calls are screened locally on-device in `<1 ms` against the user's local Blocklist, **Prefix/Wildcard rules** (e.g. `0917555*`, `+855*`), Approved List (which always overrides), **1-tap High-Risk Scam Country Codes** toggle (`+855`, `+95`, `+856`, `+234`, `+881`/`+882` Wangiri & overseas scam hubs), and Smart Block rules (hidden/unknown callers and non-`+63` international numbers). Also provides smarter offline PH caller lookup (Globe/TM, Smart/TNT, Sun, DITO carrier identification, `02`/provincial landlines, verified PH hotlines & scam country warnings) and 1-tap Clear Blocked Log (zero fake logs). Caller numbers are never uploaded to any server or remote lookup API.

---

## 8. AI-Generated Content Policy Compliance

Guardia v1.2.0 includes an optional AI assistant inside the **`Scam Check`** tab supporting downloadable On-Device LiteRT-LM models (Gemma 3 1B, Qwen 2.5 1.5B, Gemma 4 E2B/E4B Vision) and optional opt-in BYOK Cloud Gemini AI. To satisfy Google Play's **AI-Generated Content Policy**:

- **In-App Flag AI Feedback & Email Handoff Control:** Every generative On-Device or Cloud AI reply bubble includes a Play-compliant in-app **Flag AI** action allowing users to immediately flag inaccurate, misleading, or inappropriate AI output locally with optional user-initiated email handoff.
- **Clean Structured Markdown & Context-Smart Actions:** Replies render cleanly with proper headings, bold emphasis, bullet lists, and inline defanged domains (zero raw asterisks), paired with a **Full Breakdown** link to Link X-Ray/Warning Cards and a 1-tap **Report Scam** sheet (CICC `1326`, NTC `1682`, copy redacted summary) on flagged scams.
- **Clear Provenance Labels:** Every assistant bubble tags its exact source (`Offline`, `On-Device · <Model>`, or `Cloud · Gemini`) so users always distinguish deterministic rule verdicts from generative AI explanations.
- **Scoped Defensive System Instructions:** AI prompts are strictly scoped to scam education and red-flag analysis with honest second-opinion disclaimers — never claiming 100% certainty and always advising direct verification via official bank/e-wallet/agency apps.
- **Explicit Consent Gate for Cloud AI:** Cloud Gemini is off by default and requires both a user-supplied Gemini API key (sent solely via `x-goog-api-key` header) and an explicit privacy consent toggle.
- **Text-Only Defensive Output:** No generative image/audio/video creation and no unmoderated open-ended social feed.

---

## 9. App Access & Reviewer Notes (Play Console → App content → App access)

- **App Access:** *All functionality is available without special access.* (Zero login, zero accounts, zero paywalls, zero geo-locks.)
- **Copy-Paste Reviewer Notes:**

```text
1. SCREEN RECORDINGS
- Default SMS Handler (ROLE_SMS) demo video: <paste unlisted YouTube link>
- Video Call Deepfake Guard (mediaProjection FGS) demo video: <paste unlisted YouTube link>
- Web Guard local DNS-only VpnService + specialUse FGS demo video (if requested): <paste unlisted YouTube link>

2. APP PURPOSE
Guardia (formerly Salag; package: ph.pixel6.hinto_muna; v1.2.0 build 12) is an open-source, offline-first Android Default SMS shield, Web Guard on-device URL blocker, unified AI scam checker with Link X-Ray (Rules v2.1.0), Offline CallBlock v2 (ROLE_CALL_SCREENING), and live on-device video-call deepfake guard built to protect Filipino families and everyday users from phishing texts, scam/gambling sites, scam calls, and AI deepfake scams.

3. ACCESS INSTRUCTIONS (NO LOGIN REQUIRED)
- No account or demo credentials are required; all core features work locally on-device out of the box.
- 5-Tab Navigation Bar: Home | Scam Check | Deepfake | SMS | Calls (plus Home Screen shortcut to Web Guard).
- Home tab: Protection status overview, Web Guard shortcut, quick scam check, 10-scenario Emergency Rescue Kit (clicked link, OTP, sent money, APK, AnyDesk remote access, valid ID/KYC leak, FB/Messenger hacked, OLA/sextortion, AFASA RA 12010 wrong-send, crypto drainer + quick-dial CICC 1326, NTC 1682, PNP-ACG, NBI, GCash 2882, Maya), Learn Hub (20 PH Scam Playbooks with 1-tap sample scans, 7 Golden Rules, 43 Verified Official PH Institutions), Scam Spotter (34 realistic 2026 drills with 10/15/All round picker & Missed Questions Review), and Unified History.
- Web Guard (Home shortcut): Optional on-device website & URL blocker using local DNS-only VpnService (GuardiaWebGuardVpnService, 10.111.222.2/32) + FOREGROUND_SERVICE_SPECIAL_USE. Displays prominent privacy disclosure before Android VPN consent and an ongoing notification with 1-tap Stop. Supports custom domains (*.domain), Illegal Gambling & Scatter Pack, Scam & Burner DGA/TLD Shield (110 official PH domains always exempt), Focus Pack (Facebook, TikTok, Instagram, X, Reddit, YouTube), optional 30s Anti-Impulse Focus Lock, Allowlist, local Blocked Log (1-tap Clear), and Chrome Secure DNS (DoH) tip. ZERO remote VPN server, ZERO traffic logging, ZERO browsing data uploaded, ZERO AccessibilityService.
- Scam Check tab: Paste any text/link or tap sample chips to test deterministic Offline Rules v2.1.0 (24 weighted rules, 110 official allowlisted domains, 75 brands — detecting gambling/scatter SMS spam, offline DGA gibberish burner domains like h92hk2hek.com on any TLD, Easytrip/Autosweep RFID & fake eTravel/DFA smishing, OLA debt-shaming blasts, wrong-send/money-mule traps under AFASA RA 12010, and unverified promo links), clean structured Markdown verdicts, Full Breakdown (Link X-Ray & Zero-PII Warning Cards), and 1-tap Report Scam sheet (CICC 1326, NTC 1682, copy redacted summary). Tap the AI Engine selector to inspect Offline Rules (default), optional downloadable On-Device LiteRT-LM brains (Hugging Face), or optional BYOK Cloud Gemini (explicit consent toggle + user API key). Every generative AI reply includes Play-compliant in-app Flag AI feedback + email handoff.
- Deepfake tab: Tap "Scan a Screenshot or Photo" for one-shot on-device face-region inspection, or "Start Call Guard" to test live MediaProjection foreground scanning ("Guardia Call Guard active" notification + optional draggable floating HUD pill).
- SMS tab: Optional Default SMS App (ROLE_SMS). Tap "Set as Default SMS App" to view the prominent in-app privacy disclosure, then grant ROLE_SMS to inspect threads, offline scam alerts, IMSI-catcher spoofed-thread warning guidance, 1-tap Copy OTP on clean texts, bulk delete/Mark Read, and two-way SMS replies.
- Calls tab (CallBlock v2): Optional Android 10+ ROLE_CALL_SCREENING. Screens calls locally in <1 ms via Blocklist, Prefix/Wildcard blocking (0917555*, +855*), Approved List (always overrides), 1-tap High-Risk Scam Country Codes (+855, +95, +856, +234, +881/+882), Smart Block, offline PH carrier/landline/hotline lookup, and 1-tap Clear Blocked Log with zero READ_CALL_LOG permission and zero fake logs.
- Settings: Switch themes (Carbon Minimal Light, Warm, OLED Dark, High Contrast), EN/Taglish, Large Text (Aa+, 200% font scale), view offline Changelog, or open offline Privacy Policy & Terms.

4. EXTERNAL SERVICES, PERMISSIONS & PRIVACY
- Guardia operates ZERO backend servers, ZERO remote VPN servers, ZERO accounts, ZERO ads, and ZERO analytics/telemetry SDKs.
- Core SMS, Web Guard local DNS sinkhole, Scam Check, Link X-Ray, CallBlock, and Deepfake Guard run locally on-device.
- BIND_VPN_SERVICE + FOREGROUND_SERVICE_SPECIAL_USE are used strictly for Web Guard local DNS-only filtering (10.111.222.2/32); non-DNS traffic never enters the TUN; zero browsing data leaves the device.
- android.permission.INTERNET is declared strictly for optional user-initiated .litertlm model downloads from huggingface.co and optional opt-in BYOK Cloud Gemini requests to generativelanguage.googleapis.com (API key passed exclusively in x-goog-api-key header).
- ZERO READ_CALL_LOG permission (CallBlock uses ROLE_CALL_SCREENING only).
- SYSTEM_ALERT_WINDOW is strictly optional (Video Call Guard floating pill; AccessibilityService is NOT used).
- android:allowBackup="false" and android:dataExtractionRules="@xml/data_extraction_rules" disable both cloud backup and Android 12+ D2D transfers.
- Native SDKs: com.google.ai.edge.litertlm:litertlm-android:0.21.0 (shipping litert-ynnpack:2.5.0, 16 KB ELF aligned) and com.google.mlkit:face-detection:16.1.7.

5. WEBSITE & PRIVACY LINKS
- Homepage: https://salag.vercel.app
- Privacy Policy: https://salag.vercel.app/privacy
- Terms: https://salag.vercel.app/terms
- Support: https://salag.vercel.app/support
- Data Deletion: https://salag.vercel.app/delete-data
- Source Code (MIT): https://github.com/b0urbonn/salag
```

---

## 10. Content Rating (IARC), Ads, Financial/Health & Target Audience

- **Ads Declaration:** *No, my app does not contain ads.*
- **IARC Content Rating Questionnaire:**
  - Violence / Sexual / Language / Controlled Substances / Gambling: **No**
  - User-to-user communication: **Yes** *(Standard SMS messaging when optionally enabled as Default SMS App — no public chat rooms, stranger matching, or social feeds)*
  - Shares user location / Digital purchases: **No**
  - Expected rating: **Everyone / PEGI 3**
- **Target Audience & Content:** Select **13–15, 16–17, and 18+** (or **18+ / General audience** — do not check under-13; Guardia is a general-audience security/SMS utility).
- **Government Apps Declaration:** **No** *(Lists public Philippine agency hotlines for user safety, but Guardia is an independent MIT open-source app with zero government affiliation — clearly disclosed in-app and on `https://salag.vercel.app`).*
- **Financial Features / Health Apps / News / COVID-19 Declarations:** **No**.

---

## 11. 2026–2027 Google Play Account & Release Gates Checklist

- [ ] **Data Safety Form Updated:** Declare optional ephemeral BYOK Cloud Gemini (`Messages → Other in-app messages` & `Photos → Photos`, Collected=Yes, Shared=No, Optional=Yes, Encrypted in transit=Yes) while keeping Web Guard DNS, SMS, Contacts, CallBlock, Deepfake, and Offline mode at zero collection.
- [ ] **VPN Service (`VpnService`) Policy Compliance Verified:** Web Guard's local DNS-only (`10.111.222.2/32`) usage is declared in Play Store Full Description, live Privacy Policy (`https://salag.vercel.app/privacy#web-guard-disclosure`), Prominent In-App Disclosure before VPN prompt, and Reviewer Notes (zero remote VPN server, zero traffic logging, zero ad manipulation).
- [ ] **Foreground Service Permissions (`mediaProjection` + `specialUse`) Submitted:** Paste both Section 5A (`CallGuardService` `mediaProjection`) and Section 5B (`GuardiaWebGuardVpnService` `specialUse`) justifications in Play Console → App content → Foreground service permissions.
- [ ] **AI-Generated Content Policy Check:** Confirm Play-compliant in-app **Flag AI** feedback + email handoff button is visible on every generative AI reply bubble (and 1-tap **Report Scam** CICC 1326/NTC 1682 sheet on flagged scams) before production rollout.
- [ ] **Unlisted Demo Videos Attached:** Upload Default SMS (`SMS` tab), Video Call Guard (`Deepfake` tab, `"Guardia Call Guard active"`), and (if requested) Web Guard (`VpnService` + `specialUse` FGS) POCO recordings and paste URLs into Play Console forms + Reviewer Notes.
- [ ] **Android Developer Verification:** Confirm developer identity and `ph.pixel6.hinto_muna` package registration in Play Console.
- [ ] **12-Tester / 14-Day Closed Test (New Personal Accounts):** Maintain at least 12 opted-in testers (15–20 recommended buffer) via `https://groups.google.com/g/salag-testers` and `https://play.google.com/apps/testing/ph.pixel6.hinto_muna` for 14 consecutive days before applying for Production access.
- [ ] **EEA / UK Trader Status & OFAC Territories:** Complete EEA/UK trader declaration if distributing in EEA/UK, and keep OFAC-embargoed territories excluded.
- [ ] **DEX, Backup & 16 KB ELF Quality:** Verified — R8 minification & resource shrinking enabled, `SYMBOL_TABLE` native debug symbols configured, `targetSdk 36`, `allowBackup="false"`, `data_extraction_rules.xml`, and 100% of 64-bit `.so` binaries (`litertlm-android:0.21.0` / `litert-ynnpack:2.5.0` / ML Kit `16.1.7`) at `>= 16 KB` ELF alignment.
- [ ] **Foldable Adaptive Tier 3 (April 2027):** Manifest omits orientation locks and `resizeableActivity="false"`; plan 3 foldable screenshots (1:1, 4:3, 10:16) ahead of April 2027.

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
