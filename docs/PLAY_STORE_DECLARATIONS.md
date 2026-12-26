# Guardia — Google Play Console Declarations & Review Playbook (v1.5.0+17)

Copy-paste-ready answers for every Google Play Console form for **Guardia** *(formerly Salag)*, version **`1.5.0`** (`versionCode: 17`, Gradle flavor **`play`**), package ID **`ph.pixel6.hinto_muna`**, `targetSdk 36`, `minSdk 24`, 16 KB ELF alignment (`com.google.ai.edge.litertlm:litertlm-android:0.21.0` + `com.google.mlkit:face-detection:16.1.7`), Google Play Billing (`in_app_purchase: ^3.3.2` for optional one-time **Guardia Lifetime** unlock `guardia_lifetime_unlock`), `android:allowBackup="false"`, and `android:dataExtractionRules="@xml/data_extraction_rules"`.

> **v1.5.0 Dual-Flavor Isolation Note:** Always build Google Play bundles with `flutter build appbundle --release --flavor play` (producing `build/app/outputs/bundle/playRelease/app-play-release.aab`). The `play` flavor physically excludes `QUERY_ALL_PACKAGES`, `REQUEST_DELETE_PACKAGES`, `READ_CALL_LOG`, `GET_ACCOUNTS`, the Direct-only `ads_full.txt` general ad-network list, and Direct-only Web Guard online filterlists — keeping `play` strictly scoped to Play-compliant security shields, explicit `<queries><package>` OEM inspection, opt-in Floating Deepfake & Quick-Scan Bubble (`GuardiaBubbleService`), and optional Google Play Billing (`com.android.vending.BILLING`).

---

## 1. Upload Keystore & Play App Signing Setup (One-Time)

Google Play **rejects** debug-signed bundles. Before uploading `app-play-release.aab`:

1. Create your private upload keystore outside the git repo (if upgrading from Salag v1.0/v1.1 or Guardia v1.2, continue using your existing Play App Signing upload keystore):
   ```bash
   keytool -genkey -v -keystore ~/guardia-upload-keystore.jks \
     -keyalg RSA -keysize 2048 -validity 10000 -alias guardia-upload
   ```
2. Copy the template and populate your real credentials (gitignored):
   ```bash
   cp android/key.properties.example android/key.properties
   ```
3. Build the signed Play-flavor release App Bundle (and optional Play-flavor split APK for `aapt2` auditing):
   ```bash
   flutter build appbundle --release --flavor play
   # Output: build/app/outputs/bundle/playRelease/app-play-release.aab

   flutter build apk --release --flavor play --split-per-abi
   # Output: build/app/outputs/flutter-apk/app-arm64-v8a-play-release.apk
   ```
4. Upload `build/app/outputs/bundle/playRelease/app-play-release.aab` in Play Console under **Play App Signing**.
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

## 3. Data Safety Form (100% Verifiable Against `play` Release APK/AAB)

Guardia (`play` flavor) follows an **Offline-First + Optional User-Initiated AI** architecture:

- **Core features (100% local on-device, zero Guardia servers / zero remote VPN servers):** Text Scam Check (Rules v2.1.0 — 24 weighted rules, 110 official domains, 75 brands, offline DGA gibberish burner-domain detection), **Upgraded Web Guard** local DNS-only URL shield (`GuardiaWebGuardVpnService` + `WebGuardRulePacks.kt` on `10.111.222.2/32`, `O(labels)` suffix-walk lookup, `0.0.0.0`/`::` 60s TTL sinkhole, OEM Auto-Installer & Bloatware Shield 141 roots, Pop-Up Adware & Malvertising Shield 219 roots, Gambling/Scam DGA/Focus packs), **Phone Adware & Auto-Install Cleaner** (`OemAdwareScanner.kt` using explicit `<queries><package>` for ~44 known OEM auto-installers/system ad daemons & common browsers — zero `QUERY_ALL_PACKAGES`), Link X-Ray, Protected Default SMS Inbox (`ROLE_SMS`), Offline CallBlock v2 (`ROLE_CALL_SCREENING`), **Video Call Deepfake Guard & opt-in Floating Deepfake & Quick-Scan Bubble** (`CallGuardService` + `GuardiaBubbleService` + `GuardiaProjectionConsentActivity`), 10-scenario Emergency Rescue Kit, Learn Hub (20 Playbooks / 7 Golden Rules / 43 Official PH Institutions) & 34-drill Scam Spotter, and Zero-PII Warning Cards.
- **Optional Guardia Lifetime One-Time In-App Purchase (`com.android.vending.BILLING`):** Core protection stays free forever with zero ads and zero subscriptions. On Google Play, users can optionally purchase **Guardia Lifetime** (`guardia_lifetime_unlock`, one-time non-consumable at `₱499` PH / localized Google Play pricing) via Google Play Billing to unlock unlimited Deepfake Call Guard (10 free scans/day), On-Device AI brain downloads, Phone Adware Cleaner, and extended history (1,000 scans / 500 call records). Payment credentials are handled exclusively by Google Play; Guardia stores only a local unlocked boolean and restores purchases via Play Billing (`Settings → Guardia Lifetime → Restore purchase`).
- **Optional On-Device AI:** Users may optionally download open-weight `.litertlm` model files directly from **Hugging Face (`https://huggingface.co`)** (Qwen 2.5 1.5B, Gemma 3 1B, Gemma 4 E2B/E4B Vision). No user messages or photos are sent to Hugging Face; once downloaded, inference executes 100% offline (`GuardiaLlmEngine.kt`) with per-brain RAM tracking (`llmGetLoadedModelPath`, `In RAM` status, and explicit `Load to RAM` / `Unload from RAM` controls).
- **Optional BYOK Cloud Gemini AI:** Disabled by default. Only if a user manually enters their own Google Gemini API key **and** enables the explicit Cloud AI consent toggle are prompts (and any user-attached screenshots) transmitted directly via HTTPS (live SSE streaming, Gemini 2.5 `thinkingBudget: 0` on chat / `256` on scans) to Google's Gemini API (`https://generativelanguage.googleapis.com`) using the `x-goog-api-key` header. Guardia operates **zero backend servers**.

### Play Console Data Safety Answers

- **Does your app collect or share any of the required user data types?** → **Yes** *(strictly optional, user-initiated BYOK Cloud Gemini AI mode only)*
- **Is all of the user data collected by your app encrypted in transit?** → **Yes** *(HTTPS/TLS exclusively to `generativelanguage.googleapis.com` when Cloud Gemini is opted in)*
- **Do you provide a way for users to request that their data is deleted?** → **No accounts exist** *(Guardia has zero user accounts and zero Guardia servers. Local scan/chat history, Web Guard lists/blocked log, CallBlock lists, downloaded models, and optional API keys can be erased anytime in-app via Settings / AI Engine or by uninstalling. Public instructions: `https://salag.vercel.app/delete-data`.)*

### Declared Data Types (Optional BYOK Cloud Gemini Mode Only)

| Category | Data Type | Collected | Shared | Processed Ephemerally | Optional / Required | Encrypted in Transit | Purpose |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **Messages** | **Other in-app messages** *(user-entered scam chat prompts sent only when BYOK Cloud Gemini is opted in)* | **Yes** | **No** | **Yes** | **Optional** *(disabled by default; requires user's own API key + consent toggle)* | **Yes** | **App functionality** |
| **Photos and videos** | **Photos** *(user-attached screenshots sent only when BYOK Cloud Gemini is opted in)* | **Yes** | **No** | **Yes** | **Optional** *(offline & on-device Gemma 4 Vision run 100% locally)* | **Yes** | **App functionality** |
| **Financial info** *(if flagged by Play Console Billing SDK scan)* | **Purchase history** *(Google Play Billing entitlement verification & Restore purchase for `guardia_lifetime_unlock` — card/payment credentials stay strictly with Google Play)* | **Yes** | **No** | **Yes** | **Optional** *(only if user buys/restores Guardia Lifetime)* | **Yes** | **App functionality** |

### Zero-Collection Data Types (Explicitly NOT Collected or Shared)

- **Web Guard DNS / Browsing activity (`VpnService`):** Not collected / Not shared *(local on-device DNS-only sinkhole `10.111.222.2/32` with zero remote VPN server, zero traffic logging, and zero uploaded browsing history; local Blocked Log stays in app-private storage with 1-tap Allow & Clear).*
- **Installed apps / Phone Adware Cleaner (`<queries><package>`):** Not collected / Not shared *(Play flavor uses explicit `<queries><package>` entries for ~44 known OEM auto-installers/system ad daemons & common browsers strictly on-device; zero `QUERY_ALL_PACKAGES`, zero `REQUEST_DELETE_PACKAGES`, zero app inventory transmitted).*
- **SMS or MMS:** Not collected / Not shared *(100% offline Android Telephony provider only).*
- **Contacts:** Not collected / Not shared *(100% offline local contact name lookup only).*
- **Call logs / Call screening:** Not collected / Not shared *(zero `READ_CALL_LOG` permission; `<1 ms` local `CallScreeningService`).*
- **Video Call Deepfake frames & Floating Bubble:** Not collected / Not shared *(in-memory on-device ML Kit + LiteRT FP16 only; never recorded or uploaded. Opt-in `GuardiaBubbleService` reads zero content from other apps, reads clipboard ONLY on an explicit `Paste` tap inside `Scan check` capped at 8,000 chars and scored strictly offline via `ScamAnalyzer`, and uploads zero data).*
- **Location, App activity, Device IDs, Crash logs, Diagnostics:** Not collected / Not shared *(zero analytics, zero ads, zero Firebase, zero telemetry SDKs).*

### Auditable Binary Hardening (`play` Flavor)

- `android:allowBackup="false"` and `android:dataExtractionRules="@xml/data_extraction_rules"` disable both Google Drive cloud backup and Android 12+ device-to-device (D2D) transfers.
- Native dependencies are limited to `com.google.ai.edge.litertlm:litertlm-android:0.21.0` (transitively shipping `litert-ynnpack:2.5.0` for `DeepfakeDetector.kt`, 16 KB ELF aligned), `com.google.mlkit:face-detection:16.1.7`, and Google Play Billing (`in_app_purchase: ^3.3.2` / `com.android.billingclient:billing`).
- Zero `QUERY_ALL_PACKAGES`, zero `REQUEST_DELETE_PACKAGES`, zero `READ_CALL_LOG`, zero `GET_ACCOUNTS`, zero `AD_ID`, zero `BIND_ACCESSIBILITY_SERVICE`, zero `ads_full.txt`, zero ad SDKs, zero analytics SDKs, zero Firebase SDKs, zero crash reporters.

---

## 4. Permissions Declaration Form — Default SMS Handler (`ROLE_SMS`)

**Declared permissions:** `READ_SMS`, `RECEIVE_SMS`, `SEND_SMS`, `RECEIVE_MMS`

- **Core functionality selection:** **Default SMS handler**
- **Justification (copy-paste into Play Console):**
  > Guardia (formerly Salag, package `ph.pixel6.hinto_muna`) is an offline-first Default SMS App (`ROLE_SMS`) built for Filipino families and everyday Android users to send, receive, search, and manage SMS conversations with built-in local phishing and scam detection.
  >
  > Before requesting the Android Default SMS role, Guardia presents a prominent in-app privacy disclosure explaining SMS and optional Contacts access, with explicit Continue and Not now buttons. Declining keeps Guardia's Conversational Scam Check, Link X-Ray, Web Guard, Phone Adware Cleaner, Video Call Deepfake Guard, Offline CallBlock, Emergency Rescue Kit, and Learn hub fully usable.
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

Guardia declares two foreground service types across **three** strictly user-initiated foreground services — **`mediaProjection`** (`CallGuardService` — Video Call Deepfake Guard) and **`specialUse`** (`GuardiaWebGuardVpnService` — Web Guard local DNS-only `VpnService` shield, AND `GuardiaBubbleService` — opt-in Floating Deepfake & Quick-Scan Bubble). Submit **all three** justifications in **Play Console → Policy and programs → App content → Foreground service permissions**.

### 5A. `mediaProjection` — Video Call Deepfake Guard (`CallGuardService` + `GuardiaProjectionConsentActivity`)

**Declared service:** `ph.pixel6.hinto_muna.CallGuardService` (`android:foregroundServiceType="mediaProjection"`)
**Declared consent trampoline:** `ph.pixel6.hinto_muna.GuardiaProjectionConsentActivity` *(translucent Activity with `excludeFromRecents="true"` and dedicated `taskAffinity`, no `noHistory` so Android 14–16 partial screen sharing succeeds cleanly)*
**Declared permissions:** `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PROJECTION`

- **Selected use case:** Real-time on-device visual inspection initiated explicitly by the user during live video calls.
- **Functionality description (copy-paste into Play Console):**
  > Video Call Deepfake Guard lets users run real-time on-device deepfake inspection while participating in live video calls (e.g., Messenger, WhatsApp, Viber, Zoom). The foreground service starts strictly after the user either opens the Deepfake tab and taps "Start Call Guard", OR taps "Start detection" on the optional Floating Deepfake Bubble (`GuardiaBubbleService`), which launches the transparent `GuardiaProjectionConsentActivity` trampoline so the user can approve Android's native per-session `MediaProjection` single-app or entire-screen consent dialog (`createScreenCaptureIntent()`) without leaving their video call. `GuardiaProjectionConsentActivity` NEVER bypasses Android's per-session screen-capture consent and enforces the exact same 10/day free Deepfake quota (synced with the in-app counter).
  >
  > Every ~950 ms, a downscaled frame is inspected in memory using bundled Google ML Kit Face Detection (`16.1.7`) and a local LiteRT FP16 model powered by `litertlm-android:0.21.0` (`litert-ynnpack:2.5.0`, 16 KB aligned). During clean-capture frames, the optional Floating Bubble hides temporarily (2-VSync gate) so it never obstructs inference crops or saved matched frames. An ongoing notification titled "Guardia Call Guard active" shows live status and includes a one-tap Stop action. Stopping the service via the notification, bubble menu, or Deepfake tab immediately releases the `VirtualDisplay` and `MediaProjection`. No audio or video is ever recorded, saved, or transmitted over the network.
- **Why this task cannot be deferred (WorkManager / background job):**
  > Deepfake alerts must appear in real time while the caller is live on screen so the user can challenge the caller (such as a hand-wave or side-profile check) before sending money or sharing OTPs. Deferring analysis until after the call ends defeats the safety purpose.

### Required Demo Video #2 (Foreground Service `mediaProjection` — 30–45s Unlisted YouTube Video)

1. Open Guardia → tap the **`Deepfake`** tab in the 5-tab bottom bar.
2. Tap **Start Call Guard** (or tap **Start detection** from the optional Floating Bubble) → show Android's native system **MediaProjection** dialog ("Start recording or casting with Guardia?") and choose *A single app* or *Entire screen*.
3. Show the ongoing foreground notification (`"Guardia Call Guard active"`) and live status over a video/call screen (plus optional Floating Bubble auto-hiding cleanly during capture).
4. Tap **Stop** in the notification (or **Stop detection** in the bubble menu) to demonstrate immediate cessation and `MediaProjection` release.

---

### 5B. `specialUse` #1 — Web Guard Local DNS-Only Shield (`GuardiaWebGuardVpnService`)

**Declared service:** `ph.pixel6.hinto_muna.GuardiaWebGuardVpnService` (`android:foregroundServiceType="specialUse"`, `android:permission="android.permission.BIND_VPN_SERVICE"`)
**Declared permissions:** `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE`

- **Selected foreground service type:** **`specialUse`** *(declared with `android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE` in `AndroidManifest.xml`)*
- **Functionality description & justification (copy-paste into Play Console → App content → Foreground service permissions → `specialUse`):**
  > Guardia's Web Guard feature is a user-initiated, local on-device security & URL shield that protects users from silent OEM auto-installer/bloatware endpoints (141 roots: Digital Turbine, ironSource AppCloud/Aura, Transsion Palm Store/Aha Games/HiOS/XOS, Xiaomi MSA/Analytics, Oppo/Realme HeyTap, Vivo push), pop-up adware & malvertising redirectors (219 roots: pop-unders, fake-virus push spam, scam redirectors, cryptojackers), illegal online gambling/scatter sites, phishing & gibberish DGA burner domains (with all 110 official PH domains & PH payment gateways always exempt), custom blocked domains (`*.domain`), and self-selected distraction sites (Facebook, TikTok, Instagram, X/Twitter, Reddit, YouTube).
  >
  > Web Guard runs a local DNS-only `VpnService` loopback sinkhole (`10.111.222.2/32`) strictly on-device with zero remote VPN servers, `O(labels)` suffix-walk HashSet lookup, and `0.0.0.0` / `::` 60s TTL fail-fast sinkhole responses. Only DNS queries enter the local TUN interface; regular internet traffic never passes through the TUN. The foreground service starts strictly after the user opens Web Guard from the Home Screen shortcut, reads the prominent in-app privacy disclosure, and approves Android's system VPN consent prompt.
  >
  > While active, `GuardiaWebGuardVpnService` displays an ongoing user-visible foreground notification showing Web Guard status with quick Pause 10m / Resume and 1-tap Stop actions. Stopping via the notification, inside Web Guard, or in Android VPN Settings immediately closes the TUN interface and terminates the foreground service.
- **Why no other standard FGS type applies & why this task cannot be deferred (`WorkManager`):**
  > Android does not provide a dedicated standard foreground service type for a local on-device DNS-sinkhole `VpnService` (it is neither `connectedDevice`, `dataSync`, `location`, `mediaPlayback`, nor `remoteMessaging`). DNS filtering must intercept live domain lookups synchronously in real time whenever the user taps a link or an auto-installer daemon queries a remote endpoint; deferring execution to `WorkManager` or a periodic job cannot block phishing, malvertising, silent OEM auto-installers, illegal gambling, or focus-blocked websites before they connect.

---

### 5C. `specialUse` #2 — Floating Deepfake & Quick-Scan Bubble (`GuardiaBubbleService`)

**Declared service:** `ph.pixel6.hinto_muna.GuardiaBubbleService` (`android:foregroundServiceType="specialUse"`, `START_NOT_STICKY`)
**Declared permissions:** `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_SPECIAL_USE`, `SYSTEM_ALERT_WINDOW` *(opt-in only)*

- **Selected foreground service type:** **`specialUse`** *(declared with `android.app.PROPERTY_SPECIAL_USE_FGS_SUBTYPE` in `AndroidManifest.xml`)*
- **Functionality description & justification (copy-paste into Play Console → App content → Foreground service permissions → `specialUse`):**
  > Guardia's Floating Deepfake & Quick-Scan Bubble (`GuardiaBubbleService`) is a strictly user-initiated, opt-in draggable edge-snapping security overlay (`SYSTEM_ALERT_WINDOW`) that stays **OFF by default** and never launches automatically. Users enable it explicitly from the Deepfake tab (`Floating Bubble` card) or `Settings → Configure Protection → Floating Bubble (Deepfake)` only after reading a prominent in-app privacy disclosure (`BubbleDisclosureDialog`) explaining the "Appear on top" permission before Android opens system overlay settings.
  >
  > Tapping the floating bubble opens a compact toolbar over the active app with five user-initiated actions:
  > 1. **Start detection / Stop detection:** Launches the transparent `GuardiaProjectionConsentActivity` trampoline so Android displays its native per-session `MediaProjection` screen-capture consent dialog directly over the video call without switching apps, while enforcing the exact 10/day free Deepfake quota (synced with the in-app counter). Stopping immediately ends `CallGuardService` and releases `MediaProjection`.
  > 2. **Scan check:** Opens a small floating input card where the user can paste suspicious text or links for instant 100% offline scam scoring via `ScamAnalyzer` (Rules v2.1.0). Clipboard is read **ONLY** when the user explicitly taps the `Paste` button, capped at 8,000 characters — zero background clipboard monitoring and zero network calls.
  > 3. **Show alert result:** Opens the latest on-device Deepfake alert summary inside Guardia.
  > 4. **Open app:** Returns to Guardia.
  > 5. **Hide this button:** Hides the floating orb on screen while keeping quick re-enable available from the notification or Settings.
  >
  > **Play-Policy Hardening & User Control:** The bubble window is `WRAP_CONTENT` around itself; expanded menus and read-only result cards use `FLAG_NOT_FOCUSABLE | FLAG_NOT_TOUCH_MODAL | FLAG_WATCH_OUTSIDE_TOUCH` (no full-screen transparent touch-blocker, zero tapjacking or focus hijacking, API 24–25 overlay window compatibility, and zero window leaks). During Deepfake capture frames, the bubble temporarily hides so it never obstructs inference crops. It reads **zero content from other apps**, declares **zero `AccessibilityService`**, displays **zero ads**, and performs **zero background capture**. While running, `GuardiaBubbleService` displays a persistent `"Guardia Floating Bubble"` foreground notification with **`Hide bubble` / `Show bubble`** and **`Stop`** actions so the user can hide, restore, or stop the service with a single tap at any time.
- **Why no other standard FGS type applies & why this task cannot be deferred (`WorkManager`):**
  > Android has no standard foreground service type for a user-initiated interactive `SYSTEM_ALERT_WINDOW` security bubble over active video calls and messaging apps (it is not `camera`, `microphone`, `mediaPlayback`, `connectedDevice`, `dataSync`, `location`, or `remoteMessaging`). The floating bubble must remain alive and immediately interactive in real time while the user is inside a video call (Messenger, WhatsApp, Viber, Zoom) or messaging thread so they can trigger native `MediaProjection` deepfake checks or run an offline pasted-text `Scan check` without abandoning the call; a deferred or periodic `WorkManager` job cannot host an interactive user-visible overlay window or respond to live in-call taps.

### Optional Demo Video #3B (Floating Deepfake & Quick-Scan Bubble `specialUse` FGS — 30–45s Unlisted YouTube Video)

1. Open Guardia → tap the **`Deepfake`** tab (or **`Settings → Configure Protection → Floating Bubble (Deepfake)`**) → show that the bubble is **OFF by default**.
2. Tap to enable → show the **Prominent Privacy Disclosure (`BubbleDisclosureDialog`)** clearly on screen before granting Android's **"Appear on top"** permission.
3. Switch to another app → drag the edge-snapping bubble, tap to open the non-intercepting toolbar (`Start detection`, `Scan check`, `Open app`, `Hide this button`), tap outside to verify zero touch-blocking, and demonstrate **Scan check** (explicit Paste tap → instant offline score) and **Start detection** (showing Android's native `MediaProjection` dialog over the call).
4. Pull down the notification shade to show the persistent **`"Guardia Floating Bubble"`** notification with **`Hide bubble` / `Show bubble`** and **`Stop`**, then tap **`Stop`** to confirm immediate teardown.

---

## 6. Google Play VPN Service (`VpnService`) Policy Declaration — Web Guard

**Declared service:** `ph.pixel6.hinto_muna.GuardiaWebGuardVpnService` (`android.permission.BIND_VPN_SERVICE`, `android.net.VpnService`)

Google Play's **VPN Service Policy** permits apps whose core user-facing purpose includes local on-device anti-phishing / device security / website blocking / self-control filtering via `VpnService`, provided they document it in the Play Store listing, display a prominent disclosure before consent, do not redirect/manipulate ads or monetize user traffic, and collect zero undisclosed data.

- **Copy-Paste Play Console `VpnService` Declaration & Reviewer Justification:**
  > **Core User-Facing Purpose:** Guardia includes **Web Guard**, a core user-facing, on-device security & website URL shield accessible directly from a Home Screen shortcut. Users turn on Web Guard to block:
  > - **OEM Auto-Installer & Bloatware Shield (141 roots):** Blocks silent carrier/OEM auto-installer & bloatware push endpoints (Digital Turbine, ironSource AppCloud/Aura, Transsion Palm Store/Aha Games/HiOS/XOS, Xiaomi MSA/Analytics, Oppo/Realme HeyTap, Vivo ad push).
  > - **Pop-Up Adware & Malvertising Shield (219 roots):** Blocks malicious pop-unders, scam redirectors, fake-virus push spam, and browser cryptojackers.
  > - **Illegal Gambling & Scatter Pack** and **Scam & Burner DGA/TLD Domain Shield** (with all **110 official Philippine bank/e-wallet/government domains & PH payment gateways** always exempt).
  > - **Focus / Distraction Pack** (Facebook, TikTok, Instagram, X/Twitter, Reddit, YouTube), custom domains & subdomains (`*.domain`), Allowlist (Exceptions), Quick Pause (5m/15m + notification Pause 10m/Resume), Live DNS & Android Private DNS bypass Self-Test, vendor attribution tags + 1-tap Allow inside the local Blocked Log, and optional 30-second Anti-Impulse Focus Lock cooldown.
  >
  > **Architecture — Local DNS-Only Sinkhole (ZERO Remote VPN Server):** `GuardiaWebGuardVpnService` creates an on-device TUN interface configured exclusively for local DNS interception (`10.111.222.2/32` route & DNS server) powered by an `O(labels)` suffix-walk HashSet matcher (`WebGuardRulePacks.kt`) with debounced counter flushes. **Non-DNS internet traffic (HTTP/HTTPS/video/app payloads) never enters the TUN interface** and flows directly through the user's normal Wi-Fi or mobile data connection. Blocked domain lookups receive an immediate local `0.0.0.0` / `::` (60s TTL) fail-fast sinkhole response on-device; allowed domains resolve normally via upstream DNS without ever passing through a Guardia server. **No remote VPN server exists.**
  >
  > **Prominent Disclosure & User Control:** Before the first VPN start, Guardia displays a prominent in-app privacy disclosure clearly stating how Web Guard works (local DNS-only `10.111.222.2/32`, zero remote VPN server, zero browsing history uploaded) prior to Android's native `VpnService.prepare()` system dialog. While active, Guardia displays a persistent foreground notification (`FOREGROUND_SERVICE_SPECIAL_USE`) with **Pause 10m / Resume** and 1-tap **Stop** actions. Guardia also provides a built-in **Live DNS & Android Private DNS bypass Self-Test** and Chrome Secure DNS (DoH) guidance.
  >
  > **Strict Policy Compliance (Zero Data Collection, Zero Ad Monetization Interference, Zero AccessibilityService):**
  > - **Zero data collection / zero traffic logging:** No browsing history, DNS queries, IP addresses, or network traffic ever leave the device. Only a compact local Blocked Log is kept in app-private storage for the user's own visibility, with vendor tags, 1-tap Allow, and 1-tap Clear.
  > - **Zero ad monetization or manipulation:** Guardia's core shields are free and MIT open source (supported optionally by a single Google Play Billing one-time unlock, `guardia_lifetime_unlock`), contains zero ads, does not include general ad-network filtering or online filterlists in the Google Play build, and never redirects, injects, or monetizes traffic belonging to other apps. Its shields strictly target security threats (phishing, DGA burner domains, pop-up malvertising/scam redirectors, silent OEM auto-installers) and user-selected gambling/focus domains.
  > - **Zero `AccessibilityService`:** Web Guard uses Android's official `VpnService` local DNS sinkhole only and never declares or uses `AccessibilityService`.
  > - **Listing & Privacy Transparency:** Web Guard's `VpnService` functionality is clearly documented in the Play Store Full Description (`metadata/android/en-US/full_description.txt`) and the live Privacy Policy (`https://salag.vercel.app/privacy#web-guard-disclosure`).

### Optional Demo Video #3 (Web Guard `VpnService` + `specialUse` FGS — 30–45s Unlisted YouTube Video)

1. Open Guardia → tap the **Web Guard** shortcut on the **Home** screen.
2. Tap to enable Web Guard → show the **Prominent Privacy Disclosure** clearly on screen, then approve Android's native system **VPN Connection request** dialog.
3. Show the persistent foreground notification (`FOREGROUND_SERVICE_SPECIAL_USE`) with **Pause 10m / Resume** and **1-tap Stop** actions, toggle the OEM Auto-Installer & Pop-Up Malvertising shields, run the **Live DNS Self-Test**, and demonstrate the local Blocked Log with vendor tags & 1-tap Allow/Clear.
4. Tap **Stop** in the ongoing notification to show immediate VPN teardown.

---

## 7. Phone Adware & Auto-Install Cleaner & Offline CallBlock v2 (Zero Restricted App/Call-Log Permissions)

### 7A. Phone Adware & Auto-Install Cleaner (`OemAdwareScanner.kt`) — Zero `QUERY_ALL_PACKAGES`

- **No `QUERY_ALL_PACKAGES` or `REQUEST_DELETE_PACKAGES` Requested:** The Google Play `play` flavor physically excludes `QUERY_ALL_PACKAGES` and `REQUEST_DELETE_PACKAGES`. Therefore, Google Play's Query All Packages Declaration Form is **not triggered**.
- **How it works:** `OemAdwareScanner.kt` inspects only **~44 known OEM auto-installer / pre-installed system ad-daemon package names** and common Android browsers explicitly declared in `<queries><package>` inside `android/app/src/main/AndroidManifest.xml`. For each detected OEM daemon, Guardia provides a **1-tap App Info shortcut** (opening Android's native `ACTION_APPLICATION_DETAILS_SETTINGS`), a **3-step Pop-up (`Display over other apps`) / `Install unknown apps` / Browser Notification Spam audit**, and brand-tailored EN/Taglish guides (Xiaomi/Redmi/POCO, Tecno/Infinix/itel, Samsung, Oppo/Realme, Vivo, Generic) plus optional no-root ADB commands. All checks run 100% locally on-device with zero data uploaded.

### 7B. Offline CallBlock v2 (`ROLE_CALL_SCREENING`, API 29+) — Zero `READ_CALL_LOG`

**Declared service:** `ph.pixel6.hinto_muna.GuardiaCallScreeningService` (`android.permission.BIND_SCREENING_SERVICE`, `android.telecom.CallScreeningService`)

- **No Call Log Permissions Requested:** Guardia requests **zero `READ_CALL_LOG`**, **zero `WRITE_CALL_LOG`**, and **zero `PROCESS_OUTGOING_CALLS`** permissions. Therefore, Google Play's Call Log Permissions Declaration Form is **not triggered**.
- **How it works:** Users may optionally open the **`Calls`** (`CallBlock`) tab and grant Android's `ROLE_CALL_SCREENING` role (Android 10+ / API 29+). Incoming calls are screened locally on-device in `<1 ms` against the user's local Blocklist, **Prefix/Wildcard rules** (`0917555*`, `+855*`), Approved List (which always overrides), **1-tap High-Risk Scam Country Codes** toggle (`+855`, `+95`, `+856`, `+234`, `+881`/`+882` Wangiri & overseas scam hubs), and Smart Block rules (hidden/unknown callers and non-`+63` international numbers). Also provides offline PH caller lookup (Globe/TM, Smart/TNT, Sun, DITO carrier identification, `02`/provincial landlines, verified PH hotlines & scam country warnings) and 1-tap Clear Blocked Log (zero fake logs). Caller numbers are never uploaded to any server or remote lookup API.

---

## 8. AI-Generated Content Policy Compliance

Guardia v1.5.0 includes an upgraded conversational AI assistant (`GuardiaChatEngine` + `GeminiCloudClient` + `GuardiaLlmEngine.kt`) inside the **`Scam Check`** tab (with saved-chats sidebar, New Chat, live device RAM donut, and per-brain RAM controls) supporting deterministic Offline Rules v2.1.0, downloadable On-Device LiteRT-LM models (Gemma 3 1B, Qwen 2.5 1.5B, Gemma 4 E2B/E4B Vision) with exact resident-model tracking (`llmGetLoadedModelPath`, `In RAM` indicator, per-model `Load to RAM` / `Unload from RAM` controls, and swap confirmation dialog), and optional opt-in BYOK Cloud Gemini AI. To satisfy Google Play's **AI-Generated Content Policy**:

- **In-App Flag AI Feedback & Email Handoff Control:** Every generative On-Device or Cloud AI reply bubble includes a Play-compliant in-app **Flag AI** action allowing users to immediately flag inaccurate, misleading, or inappropriate AI output locally with optional user-initiated email handoff.
- **Natural Intent-Aware Conversation & Context-Smart Actions:** Classifies user turns (`smallTalk`, `followUp`, `scamScan`, `generalQuestion`) so follow-up questions and greetings get concise, helpful answers (no forced `Verdict / Key Red Flags / What To Do Next` template on follow-ups or "thank you"), mirrors Taglish/English naturally, maintains de-templated alternating history hygiene, streams tokens live via SSE (with fast Gemini 2.5 `thinkingBudget: 0` on chat turns / `256` on deep scans), and renders clean structured Markdown with a **Full Breakdown** link to Link X-Ray/Warning Cards and a 1-tap **Report Scam** sheet (CICC `1326`, NTC `1682`, copy redacted summary) on flagged scams.
- **Clear Provenance Labels:** Every assistant bubble tags its exact source (`Offline`, `On-Device · <Model>`, or `Cloud · Gemini`) so users always distinguish deterministic rule verdicts from generative AI explanations.
- **Scoped Defensive System Instructions:** AI prompts are strictly scoped to scam education and red-flag analysis with honest second-opinion disclaimers — never claiming 100% certainty and always advising direct verification via official bank/e-wallet/agency apps.
- **Explicit Consent Gate for Cloud AI:** Cloud Gemini is off by default and requires both a user-supplied Gemini API key (sent solely via `x-goog-api-key` header) and an explicit privacy consent toggle.
- **Text-Only Defensive Output:** No generative image/audio/video creation and no unmoderated open-ended social feed.

---

## 9. App Access & Reviewer Notes (Play Console → App content → App access)

- **App Access:** *All core functionality is available without login or special access; optional one-time in-app purchase (`guardia_lifetime_unlock`) is testable via Google Play Billing.*
- **Copy-Paste Reviewer Notes:**

```text
1. SCREEN RECORDINGS
- Default SMS Handler (ROLE_SMS) demo video: <paste unlisted YouTube link>
- Video Call Deepfake Guard (mediaProjection FGS) demo video: <paste unlisted YouTube link>
- Web Guard local DNS-only VpnService + specialUse FGS demo video (if requested): <paste unlisted YouTube link>
- Floating Deepfake & Quick-Scan Bubble (GuardiaBubbleService specialUse FGS) demo video (if requested): <paste unlisted YouTube link>

2. APP PURPOSE
Guardia (formerly Salag; package: ph.pixel6.hinto_muna; v1.5.0 build 17, Gradle flavor: play) is an open-source, offline-first Android Default SMS shield, Web Guard on-device DNS security URL shield, conversational AI scam checker with Link X-Ray (Rules v2.1.0) & saved-chats sidebar, Offline CallBlock v2 (ROLE_CALL_SCREENING), Phone Adware & Auto-Install Cleaner, and live on-device video-call deepfake guard with an opt-in Floating Deepfake & Quick-Scan Bubble built to protect Filipino families and everyday users from phishing texts, scam/malvertising/gambling sites, pre-installed OEM bloatware auto-installers, scam calls, and AI deepfake scams.

3. ACCESS INSTRUCTIONS & OPTIONAL IN-APP PURCHASE (NO LOGIN REQUIRED)
- No account or demo credentials are required; all core shields work locally on-device out of the box for free.
- Optional One-Time In-App Purchase (`guardia_lifetime_unlock` — "Guardia Lifetime", ₱499 PH / localized Google Play pricing, zero subscriptions):
  - Free forever: Scam Check (Rules v2.1.0 + Link X-Ray + saved-chats sidebar + BYOK Cloud Gemini), Protected Default SMS (1:1 score parity + alert history), Offline CallBlock v2, Web Guard DNS shields (OEM Auto-Installer 141 + Pop-Up Malvertising 219 + Gambling + Scam DGA + Focus), Alerts bell hub, 10 Emergency Rescue kits, 20 Playbooks, 43 Official PH Directory, 34 Spotter drills, 10 free Deepfake Guard scans/day (incl. opt-in Floating Bubble), and 150 scan / 100 call history items.
  - Guardia Lifetime unlocks: unlimited Deepfake Call Guard, On-Device AI brain downloads (.litertlm), Phone Adware & Auto-Install Cleaner, and extended history (1,000 scans / 500 call records).
  - Reachable via Settings -> Guardia Lifetime (includes "Unlock Lifetime" and "Restore purchase"), Onboarding finish button, Deepfake daily quota banner, AI brain download tap, or Adware Cleaner tap. Uses Google Play Billing (`com.android.vending.BILLING`) exclusively — zero third-party payment links inside the Play bundle.
- 5-Tab Navigation Bar: Home | Scam Check | Deepfake | SMS | Calls (plus Home shortcuts to Alerts bell, Web Guard, and Phone Adware Cleaner).
- Web Guard (Home shortcut): Optional on-device DNS-only security URL shield using local VpnService (GuardiaWebGuardVpnService, 10.111.222.2/32) + FOREGROUND_SERVICE_SPECIAL_USE with O(labels) lookup and 0.0.0.0/:: 60s TTL fail-fast sinkhole responses. Displays prominent privacy disclosure before Android VPN consent and an ongoing notification with Pause 10m/Resume and 1-tap Stop. ZERO remote VPN server, ZERO general ad-network blocking, ZERO online filterlists on Play, ZERO traffic logging, ZERO browsing data uploaded, ZERO AccessibilityService.
- Phone Adware & Auto-Install Cleaner: Play-safe explicit <queries><package> inspection of ~44 known OEM auto-installers & system ad daemons with 1-tap App Info shortcuts (ZERO QUERY_ALL_PACKAGES, ZERO REQUEST_DELETE_PACKAGES), 3-step Pop-up / Install unknown apps / Browser Notification Spam audit, and brand-tailored EN/Taglish guides + optional no-root ADB commands.
- Scam Check tab & AI Engine: Header menu opens saved-chats sidebar (up to 30 saved chats, New Chat, live RAM donut). Paste any text/link or chat naturally for intent-aware Conversational AI + Rules v2.1.0, Full Breakdown (Link X-Ray & Zero-PII Warning Cards), 1-tap Report Scam (CICC 1326, NTC 1682), and Play-compliant in-app Flag AI feedback on generative replies. Both EngineSelectorPill and GuardiaEngineScreen track the exact loaded local .litertlm brain in RAM (In RAM badge, per-model Load to RAM / Unload from RAM controls, and swap confirmation dialog).
- Deepfake tab & Opt-In Floating Bubble (`GuardiaBubbleService` specialUse FGS): Redesigned unified single-tone theme canvas with animated sonar-pulse "Start Call Guard" orb, ambient portrait viewfinder, single bold % score header, non-truncating Face Swap / AI Video / Latency metrics, and clean Floating Bubble card (10 free scans/day, unlimited with Guardia Lifetime; each detection saves a distinct matched frame with fullscreen pinch-zoom viewer). Floating Bubble is OFF by default, requires prominent in-app privacy disclosure (BubbleDisclosureDialog) before granting SYSTEM_ALERT_WINDOW, shows persistent "Guardia Floating Bubble" notification with Hide bubble/Show bubble & Stop, uses non-intercepting FLAG_NOT_FOCUSABLE | FLAG_WATCH_OUTSIDE_TOUCH menu (zero tapjacking/focus hijack), hides cleanly during capture frames, starts Call Guard via transparent GuardiaProjectionConsentActivity which STILL shows Android's native per-session MediaProjection dialog and enforces the synced 10/day quota, and offers an offline Paste-only Scan check (clipboard read ONLY on explicit Paste tap, capped at 8,000 chars, zero content reading from other apps, zero ads).
- SMS tab: Optional Default SMS App (ROLE_SMS) with prominent privacy disclosure, 1:1 score parity between live alerts and Inspect, persistent local alert history, IMSI-catcher warnings, safe 1-tap Copy OTP, and two-way SMS replies.
- Calls tab (CallBlock v2): Optional Android 10+ ROLE_CALL_SCREENING (<1 ms local screening, wildcards, scam country codes, PH lookup, zero READ_CALL_LOG permission).
- Settings: Unified theme canvas header ("Offline-first · Rules 2.1.0 · v1.5.0"), refreshed Guardia Lifetime status & Restore purchase card, reactive Configure Protection bottom sheet consolidating all shield toggles (Default SMS, Call Screening, Floating Bubble (Deepfake) with Hide/Show & Turn off, Web Guard, Adware Cleaner, AI Engine), Get in touch sheet, 4 Carbon themes, EN/Taglish, Large Text (Aa+, 200% font scale), offline Changelog, Privacy Policy & Terms.

4. EXTERNAL SERVICES, PERMISSIONS & PRIVACY
- Guardia operates ZERO backend servers, ZERO remote VPN servers, ZERO accounts, ZERO ads, and ZERO analytics/telemetry SDKs.
- android.permission.INTERNET + com.android.vending.BILLING are declared strictly for Google Play Billing (`guardia_lifetime_unlock`), optional user-initiated .litertlm model downloads from huggingface.co, and optional opt-in BYOK Cloud Gemini requests to generativelanguage.googleapis.com (x-goog-api-key header only).
- FOREGROUND_SERVICE_SPECIAL_USE is used strictly by two opt-in local services: GuardiaWebGuardVpnService (local DNS-only URL shield) and GuardiaBubbleService (opt-in Floating Deepfake & Quick-Scan Bubble, OFF by default, prominent disclosure, persistent Hide/Show/Stop notification).
- ZERO QUERY_ALL_PACKAGES, ZERO REQUEST_DELETE_PACKAGES, ZERO READ_CALL_LOG, ZERO GET_ACCOUNTS, ZERO AD_ID, ZERO BIND_ACCESSIBILITY_SERVICE.
- android:allowBackup="false" and android:dataExtractionRules="@xml/data_extraction_rules" disable cloud backup and Android 12+ D2D transfers.
- Native SDKs: com.google.ai.edge.litertlm:litertlm-android:0.21.0 (shipping litert-ynnpack:2.5.0, 16 KB ELF aligned), com.google.mlkit:face-detection:16.1.7, and Google Play Billing.

5. WEBSITE & PRIVACY LINKS
- Homepage: https://salag.vercel.app
- Privacy Policy: https://salag.vercel.app/privacy
- Terms: https://salag.vercel.app/terms
- Support: https://salag.vercel.app/support
- Data Deletion: https://salag.vercel.app/delete-data
- Source Code (MIT): https://github.com/b0urbonn/salag
```

---

## 10. Content Rating (IARC), Ads, Payments & Target Audience

- **Ads Declaration:** *No, my app does not contain ads.*
- **In-App Products / Payments:** *Contains optional one-time in-app purchase (`guardia_lifetime_unlock` — Guardia Lifetime, ₱499 PH / localized Google Play pricing; no subscriptions).*
- **IARC Content Rating Questionnaire:**
  - Violence / Sexual / Language / Controlled Substances / Gambling: **No**
  - User-to-user communication: **Yes** *(Standard SMS messaging when optionally enabled as Default SMS App — no public chat rooms, stranger matching, or social feeds)*
  - Shares user location: **No**
  - **Digital purchases: Yes** *(MUST be set to Yes in Play Console for Guardia Lifetime IAP!)*
  - Expected rating: **Everyone / PEGI 3**
- **Target Audience & Content:** Select **13–15, 16–17, and 18+** (or **18+ / General audience** — do not check under-13; Guardia is a general-audience security/SMS utility).
- **Government Apps Declaration:** **No** *(Lists public Philippine agency hotlines for user safety, but Guardia is an independent MIT open-source app with zero government affiliation — clearly disclosed in-app and on `https://salag.vercel.app`).*
- **Financial Features / Health Apps / News / COVID-19 Declarations:** **No**.

---

## 11. 2026–2027 Google Play Account & Release Gates Checklist

- [ ] **Google Play Billing & Guardia Lifetime IAP Verified:** Verify active Payments Merchant Profile, upload `Guardia-v1.5.0-b17-play-release.aab` to Internal/Closed testing first, confirm non-consumable in-app product `guardia_lifetime_unlock` (`₱499` PH / auto-localized) is **Active**, keep IARC Content Rating with **Digital purchases = Yes**, verify License Testers (`infotech.dale03@gmail.com` + QA Gmail), and test purchase, Restore purchase, and refund-revocation checks before submitting for review.
- [ ] **Play Flavor Isolation Verified (`--flavor play`):** Confirm `app-play-release.aab` / `app-arm64-v8a-play-release.apk` has `com.android.vending.BILLING` and ZERO `QUERY_ALL_PACKAGES`, ZERO `REQUEST_DELETE_PACKAGES`, ZERO `READ_CALL_LOG`, ZERO `GET_ACCOUNTS`, ZERO `AD_ID`, ZERO `BIND_ACCESSIBILITY_SERVICE`, ZERO `ads_full.txt`, and ZERO `buymeacoffee`.
- [ ] **Data Safety Form Updated:** Declare optional ephemeral BYOK Cloud Gemini (`Messages → Other in-app messages` & `Photos → Photos`, Collected=Yes, Shared=No, Optional=Yes, Encrypted in transit=Yes) while keeping Web Guard DNS, Floating Bubble (`GuardiaBubbleService`), Phone Adware Cleaner (`<queries>`), SMS, Contacts, CallBlock, Deepfake, and Offline mode at zero collection.
- [ ] **VPN Service (`VpnService`) Policy Compliance Verified:** Web Guard's local DNS-only (`10.111.222.2/32`) security usage (OEM Auto-Installer 141 roots, Pop-Up Adware & Malvertising 219 roots, Gambling/Scam DGA/Focus packs, 110 official PH domains exempt) is declared in Play Store Full Description, live Privacy Policy (`https://salag.vercel.app/privacy#web-guard-disclosure`), Prominent In-App Disclosure before VPN prompt, and Reviewer Notes (zero remote VPN server, zero general ad-network filtering, zero traffic logging, zero ad manipulation).
- [ ] **Foreground Service Permissions (`mediaProjection` + both `specialUse` services) Submitted:** Paste **all three** justifications in Play Console → App content → Foreground service permissions: Section 5A (`CallGuardService` `mediaProjection` + `GuardiaProjectionConsentActivity`), Section 5B (`GuardiaWebGuardVpnService` `specialUse` — Web Guard DNS), and **Section 5C (`GuardiaBubbleService` `specialUse` — Floating Deepfake & Quick-Scan Bubble)**.
- [ ] **v1.5.0 Floating Bubble, Configure Protection & Per-Brain RAM Controls QA:** Verify Floating Bubble is OFF by default, displays `BubbleDisclosureDialog` before `SYSTEM_ALERT_WINDOW`, uses non-intercepting `FLAG_NOT_FOCUSABLE | FLAG_WATCH_OUTSIDE_TOUCH` menu, runs Paste-only offline `Scan check` (8,000-char cap), preserves native Android 14–16 per-session `MediaProjection` consent + synced 10/day quota, hides cleanly during capture frames, and exposes persistent `"Guardia Floating Bubble"` Hide/Show/Stop notification; verify Settings **`Configure Protection`** sheet toggles all shields live and AI Engine / `EngineSelectorPill` display accurate `In RAM` status with `Load to RAM` / `Unload from RAM` and swap confirmation.
- [ ] **AI-Generated Content Policy Check:** Confirm Play-compliant in-app **Flag AI** feedback + email handoff button is visible on every generative AI reply bubble (and 1-tap **Report Scam** CICC 1326/NTC 1682 sheet on flagged scams) before production rollout.
- [ ] **Unlisted Demo Videos Attached:** Upload Default SMS (`SMS` tab), Video Call Guard (`Deepfake` tab, `"Guardia Call Guard active"`), and (if requested) Web Guard (`VpnService` + `specialUse` FGS) & Floating Bubble (`GuardiaBubbleService` `specialUse` FGS) POCO recordings and paste URLs into Play Console forms + Reviewer Notes.
- [ ] **Android Developer Verification:** Confirm developer identity and `ph.pixel6.hinto_muna` package registration in Play Console.
- [ ] **12-Tester / 14-Day Closed Test (New Personal Accounts):** Maintain at least 12 opted-in testers (15–20 recommended buffer) via `https://groups.google.com/g/salag-testers` and `https://play.google.com/apps/testing/ph.pixel6.hinto_muna` for 14 consecutive days before applying for Production access.
- [ ] **EEA / UK Trader Status & OFAC Territories:** Complete EEA/UK trader declaration if distributing in EEA/UK, and keep OFAC-embargoed territories excluded.
- [ ] **DEX, Backup & 16 KB ELF Quality:** Verified — R8 minification & resource shrinking enabled, `SYMBOL_TABLE` native debug symbols configured, `targetSdk 36`, `allowBackup="false"`, `data_extraction_rules.xml`, and 100% of 64-bit `.so` binaries (`litertlm-android:0.21.0` / `litert-ynnpack:2.5.0` / ML Kit `16.1.7`) at `>= 16 KB` ELF alignment.
- [ ] **Foldable Adaptive Tier 3 (April 2027):** Manifest omits orientation locks and `resizeableActivity="false"`; plan 3 foldable screenshots (1:1, 4:3, 10:16) ahead of April 2027.

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
