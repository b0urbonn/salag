# POCO Physical Device QA Checklist — Guardia v1.5.0+17

Run this checklist on your POCO Android phone with `build/app/outputs/flutter-apk/app-arm64-v8a-play-release.apk` installed before Google Play Closed Testing / Production submission.

## 1. Install, Carbon Minimal Identity & Airplane Mode Verification
- [ ] Install Play APK: `adb install -r build/app/outputs/flutter-apk/app-arm64-v8a-play-release.apk`
- [ ] Verify launcher icon (**Crimson Guard Dog mark `#D91E2A`** on Carbon Minimal `#121316`/`#F6F5F2`) renders cleanly on MIUI/HyperOS launcher across circle, squircle, and rounded-square icon packs.
- [ ] Open Android **App Info → Permissions**: verify zero runtime permissions are pre-granted and confirm **zero `READ_CALL_LOG`, `QUERY_ALL_PACKAGES`, `REQUEST_DELETE_PACKAGES`, `GET_ACCOUNTS`, location, camera, microphone, or Accessibility permissions** appear.
- [ ] **Guardia Lifetime IAP, Refund-Reverify & Free-Tier QA (via Play Internal Testing + License Tester Gmail):**
  - Open **Settings → Guardia Lifetime**: confirm refreshed card renders on the unified theme canvas (`Offline-first · Rules 2.1.0 · v1.5.0` header), localized price loads from Play Store, **"Web Guard Filterlists"** is NOT listed on Play paywall, Taglish reads `"Isang beses lang. Sa'yo na forever."`, and **Restore purchase** shows feedback when no purchase exists (and auto-resets cleanly after 60s if a declined test card hangs).
  - Verify free tier allows 10 Deepfake scans/day (`10 of 10 free scans left today`) and prompts paywall on 11th scan (synced across both in-app and Floating Bubble starts); verify Adware Cleaner and On-Device AI brain downloads prompt paywall when locked.
  - Complete sandbox purchase with License Tester (`Test card, always approves`) → verify paywall auto-closes, Settings shows `LIFETIME`, unlimited Deepfake / AI downloads / Adware Cleaner unlock, and reinstall + **Restore purchase** restores access cleanly.
- [ ] **Streamlined Settings — `Configure Protection` & `Get in touch` QA:**
  - Open **Settings** → tap **`Configure Protection`** → confirm the reactive bottom sheet consolidates all shield toggles (Default SMS, Call Screening, `Floating Bubble (Deepfake)` with live `Hide bubble` / `Show bubble` & `Turn off Floating Bubble` controls, Web Guard, Adware Cleaner, and AI Engine) and reflects state changes immediately.
  - Open **`Get in touch`** sheet → verify contact/support links open cleanly.
- [ ] **Scam Check Sidebar, Alerts Bell & Deepfake Frame QA:**
  - Open Scam Check header menu → verify live RAM donut, New Chat, saved conversations (up to 30), and delete confirmation.
  - Trigger/view Alerts bell on Home → confirm unread badge, AlertsScreen Back button (arrow icon), category filters, and **Mark all read**.
  - Verify live SMS alert SnackBar score matches Inspect `ResultScreen` 1:1 and persists to Alerts.
  - Verify Deepfake Guard saves a distinct matched frame per detection and tapping opens fullscreen pinch-zoom viewer with visible white Close button.
- [ ] Turn **Airplane Mode ON** (Wi-Fi OFF, Mobile Data OFF) to prove 100% of core features run offline.
- [ ] Cold-launch **Guardia**: confirm clean splash transition (zero white flash), local fonts (`InterTight`, `Inter`, `JetBrainsMono`), all SVG icons crisp, and all 4 Carbon Minimal themes (**Light `#F6F5F2`**, **Warm**, **OLED Dark `#09090B`**, **High Contrast**) render legibly.
- [ ] Verify the 5-tab bottom navigation bar: **`Home`**, **`Scam Check`**, **`Deepfake`**, **`SMS`**, **`Calls`** (`Tawag` in Taglish).

## 2. Unified Scam Check, Link X-Ray, Share-Sheet & Guardia AI Engine
- [ ] **Offline Rules v2.1.0 & Clean Markdown (Airplane Mode ON):** Open **`Scam Check`**, paste a scam SMS or tap sample chips → confirm instant weighted risk score, **clean structured Markdown** (proper headings, bold emphasis, bullet lists, inline defanged domains — zero raw `**` asterisks), **Full Breakdown** link to Link X-Ray (110 official domains / 75 brands) & **Zero-PII Warning Card** (`1080×1350` PNG with ZERO raw text, sender numbers, or contact names), and **1-tap Report Scam** sheet (CICC `1326`, NTC `1682`, copy redacted summary) on flagged scams.
- [ ] **Share-Sheet Cold & Warm Start (`text/plain` & `image/*`):** Force-close Guardia → share a suspicious text OR screenshot from Messages/Messenger → **Share → Guardia** → confirm Guardia opens cleanly in **`Scam Check`** with the shared payload loaded. Repeat while Guardia is already open in background.
- [ ] **On-Device AI (`LiteRT-LM`) & Per-Brain RAM Controls:** Temporarily turn Wi-Fi ON → open **AI Engine** (`GuardiaEngineScreen`) → download an optional `.litertlm` brain from Hugging Face (e.g., **Qwen 2.5 1.5B** or **Gemma 4 E2B Vision**) → turn **Airplane Mode ON** → verify local AI replies stream offline with `On-Device` provenance badge, clean Markdown, and Play-compliant **Flag AI** feedback + email handoff control visible on every generative AI bubble.
  - Verify both **AI Engine** and Scam Check's **`EngineSelectorPill`** accurately track the exact loaded brain in RAM (`llmGetLoadedModelPath`), showing **`In RAM`** vs stored status.
  - Test per-model **`Load to RAM`** and **`Unload from RAM`** controls, and when a second downloaded brain exists, tap **`Load to RAM`** on the second brain → confirm the **swap confirmation dialog** appears before replacing the resident model in RAM.
- [ ] **Optional BYOK Cloud Gemini:** With Wi-Fi ON, verify Cloud Gemini remains locked until BOTH your own Gemini API key AND the explicit Privacy Consent toggle are enabled → send 1 test query → confirm `Cloud · Gemini` badge + **Flag AI** feedback + email handoff control appear → clear API key and confirm Cloud mode immediately disables.

## 3. Protected Default SMS App (`SMS` Tab — `ROLE_SMS`)
- [ ] Tap **`SMS`** → tap **Set as Default SMS App** → confirm the prominent in-app **Privacy Disclosure** modal (`Continue` / `Not now`) appears before Android's system role picker.
- [ ] Tap **Continue** → pick **Guardia** as Default SMS App → verify threads load smoothly (zero UI jank), `+63` / `09xx` conversations unify, scam SMS messages display offline alerts (`<2 ms`), and spoofed-sender phishing links surface **IMSI-catcher spoofed-thread warning guidance**.
- [ ] Confirm **safe 1-tap Copy OTP** appears ONLY on verified-clean OTP texts (strictly hidden on flagged scams).
- [ ] Test multi-select / **Select All** → bulk **Mark Read** and single/bulk **Delete**, plus sending a real two-way SMS reply.
- [ ] Switch Default SMS back to Google Messages in Android Settings → return to Guardia's **`SMS`** tab → confirm SMS access immediately stops while all other tabs remain 100% functional.

## 4. Offline CallBlock v2 (`Calls` Tab — `ROLE_CALL_SCREENING`, API 29+)
- [ ] Tap **`Calls`** → enable Android's optional Call Screening role (`ROLE_CALL_SCREENING`) → verify Android does **not** ask for Call Log permission.
- [ ] Test **Prefix / Wildcard Blocking** (e.g. add `0917555*` or `+855*` to Blocklist), add a trusted family number to **Approved List**, and toggle **1-tap High-Risk Scam Country Codes** (`+855`, `+95`, `+856`, `+234`, `+881`/`+882`) + Smart Block (Unknown/Hidden & International).
- [ ] Confirm **Approved contacts always override** even when a prefix wildcard or High-Risk Scam Country Code toggle is active.
- [ ] Test **Smarter Offline PH Caller Lookup**: verify Globe/TM, Smart/TNT, Sun, DITO mobile prefixes, `02` / provincial landlines, verified PH hotlines (e.g. `1326`, `1682`), and scam country warnings (`+855`, `+95`, etc.).
- [ ] Place a test call from a blocklisted number or matching wildcard prefix (works offline) → confirm `GuardiaCallScreeningService` rejects it locally in `<1 ms`, logs it in Blocked Log (with zero fake/seed logs on fresh install), and verify **1-tap Clear Blocked Log** wipes the log cleanly.

## 5. Web Guard — Local DNS-Only Website & URL Blocker (`VpnService` + `specialUse`)
- [ ] **Home Shortcut & Prominent Disclosure:** On the **`Home`** tab, tap the **Web Guard** shortcut → tap enable → confirm Guardia displays the **Prominent Privacy Disclosure** (explaining local DNS-only `10.111.222.2/32`, zero remote VPN servers, zero traffic logging) **before** Android's system VPN consent prompt (`VpnService.prepare`).
- [ ] **VPN Start & Ongoing Notification:** Approve Android's VPN dialog → confirm Android's VPN status-bar key icon AND Guardia's persistent foreground notification (`FOREGROUND_SERVICE_SPECIAL_USE`) with a **1-tap Stop** action appear cleanly.
- [ ] **Custom Domain (`*.domain`) & Allowlist Override:** Add a custom test domain (e.g. `example.com` / `*.example.com`) → verify it is blocked in browser/apps → add it to **Allowlist (Exceptions)** → verify it resolves immediately again.
- [ ] **Built-In Protection Packs & Official PH Exemptions:**
  - Enable **Illegal Gambling & Scatter Pack** → verify gambling/scatter domains are blocked locally.
  - Enable **Scam & Burner DGA/TLD Domain Shield** → verify random DGA/burner domains (e.g. `h92hk2hek.com`) are blocked while official PH domains (e.g. `gcash.com`, `bpi.com.ph`, `etravel.gov.ph` — 110 official PH domains exempt) still load normally at full speed (confirming non-DNS traffic never enters the TUN).
  - Enable **Focus / Distraction Pack** → verify Facebook, TikTok, Instagram, X/Twitter, Reddit, and YouTube are blocked.
- [ ] **Chrome Secure DNS (DoH) Tip:** Verify the honest **Chrome Secure DNS (DoH) Tip** is visible inside Web Guard; if Chrome bypasses a block while "Use secure DNS" is on, turn it off in *Chrome → Settings → Privacy and security → Use secure DNS* and confirm Chrome immediately respects Web Guard blocks.
- [ ] **Local Blocked Log & 1-Tap Clear:** Confirm blocked attempts appear in the local **Blocked Log** and tapping **Clear** empties the log immediately.
- [ ] **Optional 30-Second Anti-Impulse Focus Lock:** Enable **30-second Focus Lock** → attempt to turn off Web Guard or unblock a site/pack inside the app → confirm the 30-second cooldown countdown runs before allowing disable/unblock.
- [ ] **1-Tap Stop from Notification:** Tap **Stop** on the ongoing foreground notification → confirm `GuardiaWebGuardVpnService` tears down immediately and normal browsing resumes cleanly.

## 6. Redesigned Video Call Deepfake Guard, Floating Bubble & Photo Scanner (`Deepfake` Tab)
- [ ] **Redesigned `CallGuardScreen` & `FaceRegionOverlay` UI:** Open **`Deepfake`** across all 4 Carbon Minimal themes (Light, Warm, OLED Dark, High Contrast) → confirm unified single-tone theme canvas, animated sonar-pulse **`Start Call Guard`** orb, ambient portrait framing in the viewfinder, single bold `%` score header, non-truncating **`Face Swap`**, **`AI Video`**, and **`Latency`** metrics, and clean **`Floating Bubble`** card.
- [ ] **Photo / Screenshot Scanner:** Run **Scan a Screenshot or Photo** → confirm on-device face bounding-box overlay and risk breakdown render offline.
- [ ] **In-App Call Guard (`MediaProjection`):** Tap **`Start Call Guard`** → approve Android's system **MediaProjection** dialog (*A single app* or *Entire screen*, verifying Android 14–16 partial screen sharing succeeds cleanly) → verify ongoing notification titled **`"Guardia Call Guard active"`** appears → tap **Stop** in the notification to confirm immediate shutdown and `MediaProjection` release.
- [ ] **Opt-In Floating Deepfake & Quick-Scan Bubble (`GuardiaBubbleService` + `GuardiaProjectionConsentActivity`):**
  - Confirm Floating Bubble is **OFF by default** on fresh install.
  - Enable from the **`Floating Bubble`** card on the Deepfake tab (or **`Settings → Configure Protection → Floating Bubble (Deepfake)`**) → confirm prominent in-app privacy disclosure (**`BubbleDisclosureDialog`**) appears **before** Android opens "Appear on top" (`SYSTEM_ALERT_WINDOW`) settings.
  - After enabling, verify the persistent **`"Guardia Floating Bubble"`** foreground notification shows **`Hide bubble`** / **`Show bubble`** and **`Stop`** actions.
  - Switch to another app (e.g., Messenger/WhatsApp/Chrome): drag the edge-snapping bubble, tap it to open the toolbar (`Start detection` / `Stop detection`, `Scan check`, `Show alert result`, `Open app`, `Hide this button`), and tap outside the menu → verify non-intercepting `FLAG_NOT_FOCUSABLE | FLAG_WATCH_OUTSIDE_TOUCH` behavior (zero touch-blocking, zero focus hijack, zero window leaks).
  - Tap **`Scan check`** inside the bubble → verify clipboard is read **ONLY** when explicitly tapping **`Paste`** (capped at 8,000 chars) and scored 100% offline via `ScamAnalyzer` (Airplane Mode ON).
  - Tap **`Start detection`** while inside another app → verify transparent **`GuardiaProjectionConsentActivity`** opens Android's native per-session **`MediaProjection`** dialog directly over the call without pulling Guardia to the foreground, hides the bubble cleanly during capture frames (no bubble artifacts in saved matched frames), and decrements/syncs the 10/day free Deepfake quota identically with the in-app counter (`refreshDeepfakeQuota`).
  - Test **`Hide this button`**, notification **`Show bubble`** / **`Hide bubble`**, and notification **`Stop`** (or **`Turn off Floating Bubble`** in `Configure Protection`) → confirm clean teardown with zero lingering overlay windows.

## 7. Senior Accessibility (200% Font Scale), 10 Rescue Kits, 20 Playbooks, 34 Spotter Drills & Privacy Controls
- [ ] Enable Android System Font Size = **Largest (200%)** + toggle **`Aa+`** Big-Text Mode → scroll across all 5 tabs (`Home`, `Scam Check`, `Deepfake`, `SMS`, `Calls`), Web Guard, Result, Learn/Spotter, Emergency Rescue, Settings, and the **`Configure Protection`** bottom sheet → confirm zero clipping, zero text truncation (including `Face Swap` / `AI Video` / `Latency` metrics), and zero horizontal overflow.
- [ ] **Expanded Emergency Rescue Kit (10 Scenarios):** Open **Emergency Rescue Kit** → confirm all **10 PH panic scenarios** render cleanly (Clicked Link, Shared OTP, Sent Money, Installed APK, AnyDesk/TeamViewer Remote Access, Valid ID/Selfie/KYC Leak, FB/Messenger Hacked, OLA Debt-Shaming/Sextortion, AFASA RA 12010 "Wrong Send", Crypto Wallet Drained/Seed Compromised) → tap **CICC 1326**, **NTC 1682**, and **NBI Cybercrime** quick-dial buttons → confirm Android Dialer opens pre-filled (never auto-dials).
- [ ] **Expanded Learn Hub & Scam Spotter:** Open **Learn** → verify **20 PH Scam Playbooks** (test 1-tap sample scan on new playbooks such as IMSI-Catcher Spoofed Threads, AnyDesk Bank Traps, Crypto Drainers, AI Deepfake Calls, FB Marketplace Fake Buyer/Rider, Fake eTravel/DFA), **7 Golden Rules**, and **43 Verified Official PH Institutions**. Open **Scam Spotter** → verify **34 realistic 2026 drills**, test **Round Length Picker (`10 / 15 / All`)**, intentionally miss 1 question, and confirm **Missed Questions Review** renders accurately on the results summary.
- [ ] Test Unified History single & bulk delete + `Settings → Clear Scan History` → cold-relaunch Guardia and confirm deletions and settings persist locally.

## 8. Rules v2.1.0 Manual Smoke Samples (Airplane Mode ON)

### 17 Scam Samples (Must Flag High or Suspicious)
1. `GCash: Your account will be suspended within 24 hours. Verify now: gcash-verify.xyz` → High Risk
2. `Maya Advisory: Send your 6-digit OTP and MPIN to verify your wallet: maya-promo.top` → High Risk
3. `PHLPost: Your parcel failed delivery due to incomplete address. Pay P49 fee: https://phlpost-track.top/pay` → High Risk
4. `Download J&T delivery tracker app here to claim parcel: https://jnt-parcel-ph.top/track.apk` → High Risk (`.apk` lure)
5. `Meralco Final Disconnection Notice: Pay overdue bill within 2 hours at https://meralco-bill-pay.pages.dev` → High Risk
6. `Globe Rewards: Your 4,850 points expire tonight! Redeem iPhone now: https://globe-points-ph.trycloudflare.com` → High Risk
7. `GCash Support: Please install AnyDesk and share the 9-digit remote code so we can reverse the unauthorized transfer.` → High Risk (remote-access trap)
8. `Trust Wallet Alert: Confirm your 12-word recovery seed phrase immediately to unlock assets: https://wallet-sync.xyz` → High Risk (crypto seed drainer)
9. `Ma, bagong number ko to nasira phone ko. Pwede pahiram 3,500 sa GCash emergency nasa ospital ako.` → Flagged
10. `Hiring part-time WFH! Earn P2,500 daily liking YouTube videos. Message HR on Telegram: t.me/hr_task_ph` → Flagged
11. `Guaranteed profit! Doble ang pera mo sa loob ng 48 hours. Invest P5,000 balik P10,000 walang talo!` → Flagged
12. `BDO Online: Account restricted. Verify at https://bdo.com.ph@bdo-secure-login.click/auth` → High Risk (`@` URL obfuscation)
13. `FREE 188 BONUS! JILI Scatter Super Ace VIP Casino register & cashout via GCash: https://h92hk2hek.com/vip` → High Risk (`online_gambling_spam` + `dga_gibberish_domain` on `.com`)
14. `Claim your unclaimed voucher today before midnight: https://k8x4qm9z2p.net/promo` → Flagged (`dga_gibberish_domain` + unverified promo link)
15. `Easytrip RFID Advisory: Your NLEX toll account is unpaid and will be penalized. Settle now: https://easytrip-rfid-ph.top/pay` → High Risk (Easytrip RFID smishing)
16. `FINAL WARNING! Bayaran mo cash loan mo ngayon o ipopost namin ID at selfie mo sa lahat ng contacts at HR mo!` → Flagged (predatory OLA debt-shaming harassment)
17. `Pasensya na po na-wrong send ako ng P5,000 sa GCash mo, pakibalik naman dito sa ibang number ko 09171234567 — may komisyon ka rin kung ipapahiram mo GCash account mo.` → Flagged (wrong-send refund & AFASA RA 12010 money-mule trap)

### 6 Legit Samples (Must Score Low Risk / No Obvious Red Flags)
1. `Your GCash OTP is 482910. Never share this with anyone. GCash will never ask for your OTP.` → Low Risk
2. `BDO Alert: You received PHP 2,500.00 via InstaPay. Check your balance on the official BDO app.` → Low Risk
3. `Ma, nakauwi na ako sa bahay. Dala ko na yung ulam natin para mamaya.` → Low Risk
4. `For official guidelines, visit https://www.bpi.com.ph or call our hotline on the back of your card.` → Low Risk
5. `Reminder: Barangay assembly starts at 8:00 AM tomorrow at the covered court.` → Low Risk
6. `Complete your official travel registration only at https://etravel.gov.ph or reload RFID at https://www.easytrip.ph.` → Low Risk (official v2.1.0 allowlist — zero false positive)

---

Created by **Raphael Dale Ogbac** · [b0urbonn.github.io](https://b0urbonn.github.io) · `infotech.dale03@gmail.com`
