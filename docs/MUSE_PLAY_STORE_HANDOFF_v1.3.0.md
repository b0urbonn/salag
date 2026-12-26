# Guardia v1.3.0 (Build 13) — Google Play Console Handoff for Muse

> **Ready-to-upload folder (local, Play-only):** `release/muse-guardia-v1.3.0/`
> **App Display Name:** `Guardia: Scam, SMS & Call AI` *(formerly Salag)*
> **Package ID:** `ph.pixel6.hinto_muna` *(unchanged — upgrades v1.2.0 / Build 12 seamlessly!)*
> **Version:** `1.3.0` · **Version Code:** `13` · **Flavor:** `play` (`--flavor play`) · **targetSdk / compileSdk:** `36` (Android 16)
> **Live Companion Site & Legal URLs:** `https://salag.vercel.app`
> **IMPORTANT:** Do **NOT** upload the separate `release/github-direct-v1.3.0/` Direct Edition APK to Google Play. Everything inside `release/muse-guardia-v1.3.0/` is strictly audited **Play Edition (`--flavor play`)**.

---

## 1. Release Binary Verification Receipt (Play Edition `v1.3.0+13`)

| Check | Result |
| :--- | :--- |
| **Play Store Bundle (`.aab`)** | `Guardia-v1.3.0-b13-play-release.aab` (`127,993,358` bytes / `122.1 MiB`, signed with `CN=Raphael Dale Ogbac, O=Pixel6, C=PH`, `jarsigner -verify` = **`jar verified.`**) |
| **SHA-256 (`.aab`)** | `cd62f8791745f6f6eb8a175df6d728147db580a89d1fd04ace070ef74347766f` |
| **Play QA APK (`arm64-v8a`)** | `Guardia-v1.3.0-b13-play-arm64-release.apk` (`72,796,739` bytes / `69.4 MiB`, SHA-256 `a4ebdae15d51a0653a99b68eac0cf78ccbb86f23b84bd720ac42b1cb470f29b5`) |
| **R8 Mapping & Native Debug Symbols** | Embedded inside `.aab` (`BUNDLE-METADATA/com.android.tools.build.obfuscation/proguard.map` + `com.android.tools.build.debugsymbols` for all ABIs) |
| **16 KB Page-Size Alignment (Android 15/16)** | **18 / 18** 64-bit `.so` libraries (`arm64-v8a` & `x86_64`) verified `0x4000` (16 KB) or `0x10000` (64 KB) via `llvm-readelf` |
| **Play Policy Zero-Trace Binary Scan** | **0** bytes of `buymeacoffee` anywhere in `.aab` (DEX, `libapp.so`, assets, resources) · **0** `ads_full.txt` in `.aab` · **0** forbidden ad-blocker wording in Play metadata or in-app changelog |
| **Release Permissions (`aapt2`)** | Exact allowlist: `INTERNET` (optional AI downloads & BYOK Gemini only), `ACCESS_NETWORK_STATE`, `READ_SMS`/`RECEIVE_SMS`/`SEND_SMS`/`RECEIVE_MMS` (optional `ROLE_SMS`), `READ_CONTACTS`, `POST_NOTIFICATIONS`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PROJECTION`, `FOREGROUND_SERVICE_SPECIAL_USE`, `SYSTEM_ALERT_WINDOW`; plus service-level `BIND_VPN_SERVICE` & `BIND_SCREENING_SERVICE` and explicit Play-safe `<queries><package>` entries for ~44 known OEM auto-installers & 11 browsers. **ZERO** `QUERY_ALL_PACKAGES`, `REQUEST_DELETE_PACKAGES`, `READ_CALL_LOG`, `CALL_PHONE`, `AD_ID`, `CAMERA`, `RECORD_AUDIO`, `LOCATION`, or `BIND_ACCESSIBILITY_SERVICE`. |
| **Automated Test & Verification Suite** | `build_web_guard_lists.py --verify` = PASS (0 safe-list conflicts) · `flutter analyze` = **0 issues** · `flutter test` = **120 / 120 passed** (incl. conversational AI, Web Guard, and 200% `Aa+` font scale overflow tests) · Kotlin JVM unit tests (`testPlayDebugUnitTest` + `testDirectDebugUnitTest`) = **PASS** (`4.40 µs/query` across 28,432 real rules) |

---

## 2. What Changed in v1.3.0 (Build 13) vs v1.2.0 (Build 12)

- **Upgraded Web Guard DNS Engine:** `O(labels)` HashSet suffix lookup (`4.40 µs/query`), `0.0.0.0`/`::` 60s fail-fast answers, **OEM Auto-Installer & Bloatware DNS Shield** (`141` roots: Digital Turbine, AppCloud, Palm Store, Xiaomi MSA, HeyTap, Vivo), **Pop-Up Adware & Malvertising Shield** (`219` roots, zero Google AdMob interference), Quick Pause (`5m`/`15m` + notification toggle), Live DNS & Android Private DNS Bypass Self-Test, and vendor attribution tags + 1-tap `Allow` inside Blocked Log.
- **NEW Phone Adware & Auto-Install Cleaner:** Play-safe explicit `<queries><package>` OEM bloatware detector (~44 known packages), 3-Step Adware Audit (`Display over other apps`, `Install unknown apps`, `Browser Notifications`), and brand-tailored EN/Taglish Ad-Kill Guides (Xiaomi/Redmi/POCO, Tecno/Infinix/itel, Samsung, Oppo/Realme, Vivo). *(Zero `QUERY_ALL_PACKAGES` / `REQUEST_DELETE_PACKAGES` in Play flavor.)*
- **Upgraded Natural Conversational AI (Cloud + On-Device + Offline):** Intent-aware turns (`smallTalk`, `followUp`, `scamScan`, `generalQuestion`), automatic Taglish/English mirroring, de-templated follow-up history (no forced Verdict/Red Flags template on follow-ups or `"thank you"`), and live SSE streaming on Cloud Gemini 2.5.
- **Redesigned Focused 3-Zone Home & Smart Calls Dialer:** ~40% Matte Carbon canopy with fixed 3-line 1-tap composer (`Paste`, screenshot picker, smart-state Scan button), tappable Live Protection Shields pulse pill, 2×2 Protect & Rescue Bento Grid, single-line `Aa+` safe hero, decluttered info-icon sheets, and an offline Smart Dialer pad on the **Calls** tab (`ACTION_DIAL` — zero `CALL_PHONE` permission).

---

## 3. Step-by-Step Google Play Console Upload Checklist

### Step A — Companion Website Live Status (`DONE ✓`)
**Already deployed and live on `https://salag.vercel.app`** (`salag-jpojgdatp-pixel6-site.vercel.app`) — all 8 routes (`/`, `/privacy`, `/support`, `/changelog`, `/terms`, `/delete-data`, `/testers`, `/accessibility`) verified `HTTP 200` serving **Guardia v1.3.0 (Build 13)**. Muse can go straight to Step B!
> Note: The optional `Buy me a coffee` link lives ONLY on the website, GitHub README, GitHub `.github/FUNDING.yml`, and the separate GitHub Direct APK — **never** inside the Play `.aab`.

### Step B — Upload Release Bundle & What's New Notes
1. Open **Google Play Console → Guardia (`ph.pixel6.hinto_muna`) → Testing → Closed testing** *(or Production track once the 12-tester / 14-day gate is approved)* → **Create new release**.
2. Upload **`release/muse-guardia-v1.3.0/Guardia-v1.3.0-b13-play-release.aab`**.
   - Verify Play Console detects **Version `13 (1.3.0)`** with **R8 mapping** and **native debug symbols** automatically attached.
3. Paste **Release notes (`en-US`)** from `02-play-console-copy/whats-new-v1.3.0.txt` *(487 chars LF / 490 chars CRLF, <= 500 limit)*:

```text
Guardia v1.3.0:
- NEW OEM Auto-Installer (141 roots: Digital Turbine, AppCloud, Palm Store, Xiaomi MSA) & Pop-Up Malvertising (219 roots) DNS Shields; 110 PH domains exempt
- NEW Phone Adware & Auto-Install Cleaner: ~44 OEM inspector, 3-step pop-up/unknown-app/browser audit & brand guides
- Upgraded Web Guard: O(labels) DNS, Quick Pause (5m/15m), Private DNS Self-Test & 1-tap Allow in Log
- Upgraded Conversational AI: natural intent-aware chat, Taglish/EN mirroring & live streaming
```

### Step C — Update Main Store Listing (`Grow → Store presence → Main store listing`)
1. **App name** *(28 / 30 chars)* — `02-play-console-copy/title.txt`:
   ```text
   Guardia: Scam, SMS & Call AI
   ```
2. **Short description** *(74 / 80 chars)* — `02-play-console-copy/short_description.txt`:
   ```text
   Offline SMS shield, Web Guard URL blocker, CallBlock, AI & deepfake guard.
   ```
3. **Full description** *(3,966 chars LF / 3,996 chars CRLF, <= 4,000 limit)* — copy verbatim from `02-play-console-copy/full_description.txt` *(Play-policy audited: zero "ad blocker" / "ad-block" terms; explicit `VpnService` local DNS-only disclosure included)*.
4. **Store Graphics (`01-store-graphics/`):** Already synced to Guardia brand (`play_store_512.png`, `play_store_feature_graphic_1024x500.png`, `listing_01_home.png` .. `listing_08_web_guard.png`). *(Optional: you can refresh `listing_01_home.png` later with the new 2×2 Bento Home screenshot whenever convenient.)*

### Step D — Confirm App Content & Policy Declarations (`Policy and programs → App content`)
No new sensitive permissions were added in v1.3.0 (`play` flavor stays on the exact v1.2.0 permission allowlist):
1. **Data safety:** Keep v1.2.0 declarations (`Messages → Other in-app messages` and `Photos and videos → Photos` declared as **Collected = Yes, Shared = No, Processed ephemerally = Yes, Optional = Yes, Purpose = App functionality** strictly for optional opt-in BYOK Cloud Gemini; **Encrypted in transit = Yes**; **Data deletion URL** = `https://salag.vercel.app/delete-data`).
2. **VPN Service (`VpnService`) Policy & `FOREGROUND_SERVICE_SPECIAL_USE`:** Updated wording in `02-play-console-copy/PLAY_STORE_DECLARATIONS.md` (Sections 5B & 6) covers the new OEM Auto-Installer (`141` roots) & Pop-Up Malvertising (`219` roots) local DNS shields, zero remote VPN server, and zero interference with legitimate Play/AdMob app monetization.
3. **Package Visibility (`<queries>`):** Play Edition uses ONLY explicit `<queries><package>` entries (~44 known OEM auto-installer/ad daemons & 11 common browsers) — **no `QUERY_ALL_PACKAGES` declaration needed**.
4. **Default SMS Handler (`ROLE_SMS`) & `mediaProjection` FGS (`CallGuardService`):** Unchanged from v1.2.0; updated copy in `02-play-console-copy/PLAY_STORE_DECLARATIONS.md` (Sections 4 & 5A).
5. **Call Screening (`ROLE_CALL_SCREENING` — CallBlock v2 + Smart Dialer):** Zero `READ_CALL_LOG` and zero `CALL_PHONE` permissions (Smart Dialer launches Android's `ACTION_DIAL` intent only).
6. **Payments / Donations Policy:** **100% compliant** — zero in-app purchases, zero external tip/donation links inside the Play `.aab` (verified **0 bytes** of `buymeacoffee` in compiled bundle).
7. **App Access / Reviewer Notes:** Paste Section 9 of `02-play-console-copy/PLAY_STORE_DECLARATIONS.md` (covers Web Guard DNS shields, Phone Adware Cleaner, natural conversational AI, Default SMS, Deepfake Guard, and CallBlock v2).

### Step E — Store Settings & URLs (Verify Unchanged)
- **Privacy Policy URL:** `https://salag.vercel.app/privacy`
- **Developer Website:** `https://salag.vercel.app`
- **Support Email:** `infotech.dale03@gmail.com`
- **Terms URL:** `https://salag.vercel.app/terms`
- **Ads:** No · **Pricing:** Free (No IAP) · **Category:** Tools · **Target Audience:** 13+ / General Audience

---

## 4. Folder Contents (`release/muse-guardia-v1.3.0/`)

```text
release/muse-guardia-v1.3.0/
├── Guardia-v1.3.0-b13-play-release.aab          # Signed Google Play Console upload bundle (122.1 MiB)
├── Guardia-v1.3.0-b13-play-arm64-release.apk    # Signed Play arm64 APK for physical phone QA (69.4 MiB)
├── SHA256SUMS.txt                               # Verified SHA-256 checksums
├── 01-store-graphics/
│   ├── play_store_512.png
│   ├── play_store_feature_graphic_1024x500.png
│   └── listing_01_home.png .. listing_08_web_guard.png
└── 02-play-console-copy/
    ├── title.txt
    ├── short_description.txt
    ├── full_description.txt
    ├── whats-new-v1.3.0.txt
    ├── PLAY_STORE_DECLARATIONS.md
    └── MUSE_PLAY_STORE_HANDOFF_v1.3.0.md
```

*(Separate GitHub Direct Edition APK for sideloading — NOT for Play Console — is staged in `release/github-direct-v1.3.0/Guardia-v1.3.0-b13-direct-arm64-release.apk`, SHA-256 `2e8264e0bfbb621d892afa2c03eaaced3b792480f6c57a0aba1f446322fd843d`.)*

---

Prepared for **Muse** by **Raphael Dale Ogbac** · `infotech.dale03@gmail.com` · `https://b0urbonn.github.io`
