# Guardia v1.2.0 (Build 12) — Google Play Console Handoff for Muse

> **Ready-to-upload folder (local):** `release/muse-guardia-v1.2.0/`
> **App Display Name:** `Guardia: Scam, SMS & Call AI` *(rebranded from Salag)*
> **Package ID:** `ph.pixel6.hinto_muna` *(unchanged — upgrades existing Salag testers seamlessly!)*
> **Version:** `1.2.0` · **Version Code:** `12` · **targetSdk / compileSdk:** `36` (Android 16)
> **Live Companion Site & Legal URLs:** `https://salag.vercel.app` *(keep live until a verified custom Guardia domain is configured — never substitute an unverified `*.vercel.app` subdomain, as other subdomains may belong to unrelated third parties!)*

---

## 1. Release Binary Verification Receipt

| Check | Result |
| :--- | :--- |
| **Play Store Bundle (`.aab`)** | `Guardia-v1.2.0-b12-release.aab` (`127.4 MB`, signed with `CN=Raphael Dale Ogbac, O=Pixel6, C=PH`, `jarsigner -verify` = **`jar verified.`**) |
| **SHA-256 (`.aab`)** | `0ab118c7c20dbcc60dc2f1bd0a2578a7e3d6ad0646e771a0f3445ded15970d19` |
| **SHA-256 (`arm64-v8a` `.apk`)** | `6bcd9b8922eefa53eb48a28b2e2e196a95e411f2ad0fb40398ff13f58d1180eb` (`72.6 MB`, synced in `release/muse-guardia-v1.2.0/SHA256SUMS.txt`) |
| **R8 Mapping & Native Debug Symbols** | Embedded inside `.aab` (`proguard.map` + `SYMBOL_TABLE`) |
| **16 KB Page-Size Alignment (Android 15/16)** | **18 / 18** 64-bit `.so` libraries (`arm64-v8a` & `x86_64`) verified `>= 16 KB` via `llvm-readelf` |
| **Release Permissions (`aapt2`)** | Exact allowlist (`INTERNET` for optional AI only, `ROLE_SMS`, `READ_CONTACTS`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PROJECTION`, `FOREGROUND_SERVICE_SPECIAL_USE`, `SYSTEM_ALERT_WINDOW`, `POST_NOTIFICATIONS`, `ACCESS_NETWORK_STATE`; plus service-level `BIND_VPN_SERVICE` for local DNS-only Web Guard `10.111.222.2/32` and `BIND_SCREENING_SERVICE` for CallBlock v2). **Zero** `READ_CALL_LOG`, `AD_ID`, `CAMERA`, `RECORD_AUDIO`, `LOCATION`, or `BIND_ACCESSIBILITY_SERVICE`. |
| **Test Suite & Live R8 Runtime Proof** | `flutter analyze` = 0 issues · `flutter test` = **114 / 114 passed** · Kotlin Web Guard bytecode harness = **100 / 100 passed** · R8 `arm64-v8a` release APK verified live on Android emulator (0 runtime errors; live `GuardiaWebGuardVpnService` foreground `specialUse` sinkhole blocked `tiktok.com`, `scatter88.xyz`, and `h92hk2hek.com` locally while resolving official `gcash.com`) |

---

## 2. Step-by-Step Google Play Console Upload Checklist

### Step A — Deploy Updated Companion Website FIRST (Required Before Play Review!)
Play reviewers inspect `https://salag.vercel.app/privacy` live during review. Redeploy `website/` to Vercel so the live Privacy Policy (including Section 6 Web Guard `VpnService` + `FOREGROUND_SERVICE_SPECIAL_USE`), Terms, Support (including Chrome Secure DNS tip), Changelog, Data Deletion (including stopping Web Guard & clearing Blocked Log), and Homepage match **Guardia v1.2.0 (Web Guard + Rules v2.1.0 + 10 Rescue + 20 Playbooks/34 Spotter + CallBlock v2 + Optional AI)** before submitting the release for review!

### Step B — Upload Release Bundle & Release Notes
1. Go to **Google Play Console → Guardia (`ph.pixel6.hinto_muna`) → Testing → Closed testing** *(or Production track once 12-tester / 14-day gate completes)* → **Create new release**.
2. Upload **`release/muse-guardia-v1.2.0/Guardia-v1.2.0-b12-release.aab`**.
   - Confirm Play Console detects **Version `12 (1.2.0)`** with **native debug symbols** and **ProGuard/R8 mapping** attached.
3. Paste **Release notes (`en-US`)** from `metadata/android/en-US/changelogs/12.txt` *(440 chars LF / 444 chars CRLF, <= 500 limit)*:

```text
Guardia v1.2.0 (formerly Salag):
- NEW Web Guard: local DNS-only URL blocker (custom domains, Gambling, Scam DGA & Focus packs, 30s Focus Lock — zero VPN server)
- Rules v2.1.0 (24 rules, 110 official domains, 75 brands), Markdown Scam Check, Report Scam & Flag AI
- CallBlock v2 (zero READ_CALL_LOG): wildcards, scam country codes & PH lookup
- Expanded: 10 Emergency Rescue kits, 20 PH Playbooks, 43 Official Directory & 34 Spotter drills
```

### Step C — Update Main Store Listing (Rebrand Salag -> Guardia)
Go to **Grow → Store presence → Main store listing**:

1. **App name** *(28 / 30 chars)* — copy from `02-play-console-copy/title.txt`:
   ```text
   Guardia: Scam, SMS & Call AI
   ```
2. **Short description** *(74 / 80 chars)* — copy from `metadata/android/en-US/short_description.txt`:
   ```text
   Offline SMS shield, Web Guard URL blocker, CallBlock, AI & deepfake guard.
   ```
3. **Full description** *(3,927 chars LF / 3,968 chars CRLF, <= 4,000 limit)* — copy verbatim from `metadata/android/en-US/full_description.txt` *(includes the mandatory Google Play `VpnService` local DNS-only Web Guard disclosure)*.
4. **Replace Store Graphics** using `01-store-graphics/`:
   - **App icon (`512×512`)**: `play_store_512.png` (Crimson Guard Dog squircle)
   - **Feature graphic (`1024×500`, RGB no-alpha)**: `play_store_feature_graphic_1024x500.png`
   - **Phone screenshots (`1080×1920`, upload in exact order 1 → 8)**:
     1. `listing_01_home.png` — Guardia Home (Carbon Minimal canopy + live Web Guard shortcut + Recent Checks)
     2. `listing_02_scam_check_ai.png` — Unified Scam Check & AI Chat (zero-asterisk Markdown + Link X-Ray + 1-tap Report Scam)
     3. `listing_03_link_xray.png` — Link X-Ray & Rules v2.1.0 (`gcash-verify[.]xyz` vs `gcash.com`)
     4. `listing_04_deepfake_guard.png` — Video Call Deepfake Guard (live face bounding box)
     5. `listing_05_messages.png` — Protected Default SMS Inbox (`Copy OTP` + `SCAM` badges)
     6. `listing_06_call_block.png` — Offline CallBlock v2 (`ROLE_CALL_SCREENING`, wildcards & scam country codes)
     7. `listing_07_ai_engine_settings.png` — Guardia AI Engine (On-Device LiteRT-LM brains)
     8. `listing_08_web_guard.png` — Web Guard (local on-device DNS URL blocker, custom domains, Gambling & Scam DGA shield packs)

### Step D — Update App Content Forms (CRITICAL for v1.2.0!)
Because v1.2.0 adds **Web Guard** (`VpnService` local DNS-only sinkhole + `FOREGROUND_SERVICE_SPECIAL_USE`), optional user-initiated on-device AI brain downloads (`huggingface.co`), and opt-in BYOK Cloud Gemini AI (`generativelanguage.googleapis.com`), update these Play Console forms under **Policy and programs → App content**:

1. **Data safety** *(UPDATED for v1.2.0 — do NOT leave on v1.1.0's "No data collected")*:
   - **Does your app collect or share any of the required user data types?** → **Yes** *(strictly for optional opt-in BYOK Cloud Gemini; core/Web Guard local DNS/SMS/CallBlock v2/Deepfake/Offline collect zero data)*.
   - **Is all user data encrypted in transit?** → **Yes** (HTTPS/TLS only).
   - **Account creation:** No · **Data deletion URL:** `https://salag.vercel.app/delete-data`.
   - **Data types to declare (ONLY these two; leave Web Browsing, SMS, Contacts, Call Logs, Location, Device IDs, Financial, Audio, Crash Logs unchecked):**
     - **Messages → Other in-app messages**: `Collected = Yes`, `Shared = No`, `Processed ephemerally = Yes`, `Optional = Yes`, `Purpose = App functionality`.
     - **Photos and videos → Photos**: `Collected = Yes`, `Shared = No`, `Processed ephemerally = Yes`, `Optional = Yes`, `Purpose = App functionality`.
2. **VPN Service (`VpnService`) Policy Compliance & Justification (NEW for Web Guard!)**:
   - Play Console checks `BIND_VPN_SERVICE` (`GuardiaWebGuardVpnService`). Confirm the Store Full Description (`metadata/android/en-US/full_description.txt`) and live Privacy Policy (`https://salag.vercel.app/privacy#web-guard-disclosure`) explicitly disclose Web Guard, and paste the **Google Play VPN Service (`VpnService`) Policy Declaration** from `docs/PLAY_STORE_DECLARATIONS.md` (Section 6) if prompted or inside App Access / Reviewer Notes:
     - **Core purpose:** Local on-device website & URL blocker (Home Screen shortcut) blocking custom domains (`*.domain`), Illegal Gambling & Scatter Pack, Scam & Burner DGA/TLD Domain Shield (110 official PH domains always exempt), and Focus/Distraction Pack (Facebook, TikTok, Instagram, X, Reddit, YouTube) + optional 30s Anti-Impulse Focus Lock.
     - **No remote VPN server:** Routes ONLY local DNS queries (`10.111.222.2/32`) to an on-device TUN loop; non-DNS traffic never enters the TUN.
     - **Prominent disclosure & controls:** Shows prominent in-app privacy disclosure before Android VPN consent + persistent foreground notification with 1-tap Stop.
     - **Zero data collection / zero ad manipulation / zero `AccessibilityService`:** Zero traffic logging, zero uploaded browsing history, zero ad monetization or interference with other apps' ads.
3. **Foreground Service Permissions (`mediaProjection` AND `specialUse` — BOTH REQUIRED!)**:
   - **`mediaProjection` (`CallGuardService`):** Paste Section 5A from `docs/PLAY_STORE_DECLARATIONS.md` (`Deepfake` tab, `"Guardia Call Guard active"` notification, `litertlm-android:0.21.0`). *(Recommended: attach refreshed 30–45s unlisted YouTube demo if Play asks to re-verify.)*
   - **`specialUse` (`FOREGROUND_SERVICE_SPECIAL_USE` — `GuardiaWebGuardVpnService`, NEW!):** Paste Section 5B from `docs/PLAY_STORE_DECLARATIONS.md` explaining that `specialUse` keeps the user-initiated local DNS-only `VpnService` loopback TUN (`10.111.222.2/32`) alive in real time with a persistent notification + 1-tap Stop button (cannot be deferred to `WorkManager` because DNS lookups occur synchronously on demand when sites load, and Android has no dedicated standard FGS type for local DNS-sinkhole `VpnService` blockers).
4. **Permissions Declaration — Default SMS Handler (`ROLE_SMS`)**:
   - Keep **Default SMS handler** selected; update justification text from `docs/PLAY_STORE_DECLARATIONS.md` (Section 4) so it accurately states SMS runs 100% offline with Rules v2.1.0 (24 weighted rules, 110 official domains, 75 brands, IMSI-catcher spoofed-thread guidance) while `INTERNET` is scoped only to optional AI downloads / opt-in BYOK Gemini.
   - *(Recommended)* Attach a refreshed 45–60s unlisted YouTube demo showing the new **Guardia** 5-tab `SMS` tab if Play Console asks to re-verify after rebranding.
5. **Call Screening (`ROLE_CALL_SCREENING` — CallBlock v2)**:
   - **No Call Log Permissions Declaration needed** — `GuardiaCallScreeningService` uses `BIND_SCREENING_SERVICE` with **zero `READ_CALL_LOG` permission** and zero fake logs (prefix/wildcard blocking, 1-tap High-Risk Scam Country Codes with Approved override, offline PH carrier/landline/hotline lookup, and 1-tap Clear Blocked Log).
6. **AI-Generated Content Policy**:
   - Fully satisfied — every generative On-Device or Cloud AI reply bubble in `Scam Check` renders clean structured Markdown and includes a Play-compliant in-app **Flag AI** feedback + optional email handoff control, alongside context-smart **Full Breakdown** and 1-tap **Report Scam** (CICC `1326`, NTC `1682`, copy redacted summary) on flagged scams.
7. **App Access / Reviewer Notes**:
   - Select **All functionality is available without special access** and paste the updated Reviewer Notes block from `docs/PLAY_STORE_DECLARATIONS.md` (Section 9) — covering Web Guard (`VpnService` + `specialUse`), Rules v2.1.0, 10 Emergency Rescue scenarios, 20 Playbooks / 43 Official Directory / 34 Spotter drills, Default SMS, Deepfake Guard, and CallBlock v2.

### Step E — Keep Store Settings & URLs Exact
- **Privacy Policy URL:** `https://salag.vercel.app/privacy`
- **Developer Website:** `https://salag.vercel.app`
- **Support Email:** `infotech.dale03@gmail.com`
- **Terms URL:** `https://salag.vercel.app/terms`
- **Ads:** No · **Pricing:** Free (No IAP) · **Category:** Tools · **Target Audience:** 13+ / General Audience

---

## 3. Folder Contents (`release/muse-guardia-v1.2.0/`)

```text
release/muse-guardia-v1.2.0/
├── Guardia-v1.2.0-b12-release.aab          # Signed Google Play Console upload bundle (127.4 MB)
├── Guardia-v1.2.0-b12-arm64-release.apk    # Signed arm64 APK for physical phone QA test (72.6 MB)
├── SHA256SUMS.txt                          # Cryptographic checksums for .aab & .apk
├── 01-store-graphics/
│   ├── play_store_512.png
│   ├── play_store_feature_graphic_1024x500.png
│   ├── listing_01_home.png
│   ├── listing_02_scam_check_ai.png
│   ├── listing_03_link_xray.png
│   ├── listing_04_deepfake_guard.png
│   ├── listing_05_messages.png
│   ├── listing_06_call_block.png
│   ├── listing_07_ai_engine_settings.png
│   └── guardia_v1.2.0_changelog_poster_1080x1350.png
└── 02-play-console-copy/
    ├── title.txt
    ├── short_description.txt
    ├── full_description.txt
    ├── whats-new-v1.2.0.txt
    ├── PLAY_STORE_DECLARATIONS.md
    └── MUSE_PLAY_STORE_HANDOFF_v1.2.0.md
```

---

Prepared for **Muse** by **Raphael Dale Ogbac** · `infotech.dale03@gmail.com` · `https://b0urbonn.github.io`
